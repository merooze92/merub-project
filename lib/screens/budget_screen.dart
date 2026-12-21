import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/life_sync_models.dart';
import '../state/app_controller.dart';
import '../services/finance_service.dart';
import '../theme/lifesync_theme.dart';
import 'finance_settings.dart';
import '../utils/currency.dart';
import '../utils/local_id.dart';
import '../widgets/auth_required_prompt.dart';
import '../widgets/dispose_text_controllers.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({
    this.accountId,
    required this.controller,
    required this.authAccess,
    super.key,
  });

  final String? accountId;
  final AppController controller;
  final AuthRequiredPrompt authAccess;

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  FinanceService? get finance => widget.controller.finance;
  Wallet? get wallet => finance?.account(widget.accountId ?? '');
  List<BudgetEntry> get history => widget.controller.budgetEntries
      .where((e) =>
          widget.accountId == null ||
          e.account == widget.accountId ||
          e.target == widget.accountId)
      .toList();
  String? insight;
  int? insightRevision;
  bool thinking = false;
  String _selectedType = 'All';
  String _searchQuery = '';

  Future<void> _showEntryDialog(
      {BudgetEntry? existing, bool review = false}) async {
    final canEdit = await widget.authAccess.requireAuthentication(
      context,
      feature: existing == null ? 'add budget entries' : 'edit budget entries',
    );
    if (!mounted || !canEdit) return;

    final book = finance;
    if (book != null && !book.ready) {
      _showMessage('Waiting for your accounts.');
      return;
    }
    if (book != null && book.active.isEmpty) {
      await editWallet(context, book);
      if (!mounted || book.active.isEmpty) return;
    }
    final available = book?.active ?? <Wallet>[];
    final id = existing?.id ?? createLocalId();
    String? account = existing?.account ??
        widget.accountId ??
        (available.length == 1 ? available.first.id : null);
    if (!available.any((a) => a.id == account)) account = null;
    String? target = existing?.target;
    if (!available.any((a) => a.id == target)) target = null;
    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController(text: existing?.title ?? '');
    final amountController = TextEditingController(
      text: existing == null ? '' : existing.amount.toStringAsFixed(2),
    );
    final notesController = TextEditingController(text: existing?.notes ?? '');
    var type = existing?.type ?? 'Expense';
    var category = existing?.category ?? 'Other';
    String? errorText;
    var date = existing?.date ?? DateTime.now();
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => DisposeTextControllers(
          controllers: [titleController, amountController, notesController],
          child: AlertDialog(
            title: Text(review
                ? 'Review transaction'
                : existing == null
                    ? 'Add transaction'
                    : 'Edit transaction'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: titleController,
                        autofocus: !review,
                        maxLength: 80,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          prefixIcon: Icon(Icons.receipt_long),
                        ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Enter a description.'
                                : null,
                      ),
                      TextFormField(
                        controller: amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Amount',
                          prefixText: 'Rs ',
                        ),
                        validator: (value) {
                          final amount = parseMinor(value ?? '');
                          if (amount == null ||
                              !amount.isFinite ||
                              amount <= 0) {
                            return 'Enter an amount greater than zero.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      if (book != null) ...[
                        if (review)
                          const Text(
                              'Check the amount, date and direction. For a transfer, select both your accounts. If already recorded, discard this alert.'),
                        if (existing?.reference.isNotEmpty == true)
                          Text('Reference · ${existing!.reference}'),
                        DropdownButtonFormField<String>(
                            initialValue: account,
                            isExpanded: true,
                            decoration: InputDecoration(
                                labelText: type == 'Transfer'
                                    ? 'From account'
                                    : 'Account'),
                            items: [
                              for (final a in available)
                                DropdownMenuItem(
                                    value: a.id, child: Text(a.name))
                            ],
                            validator: (v) => v == null
                                ? 'Select the correct account.'
                                : null,
                            onChanged: (v) =>
                                setDialogState(() => account = v)),
                        const SizedBox(height: 10),
                      ],
                      Wrap(spacing: 6, children: [
                        for (final choice in [
                          'Expense',
                          'Income',
                          if (book != null) 'Transfer'
                        ])
                          ChoiceChip(
                              label: Text(choice),
                              selected: type == choice,
                              onSelected: (_) => setDialogState(() {
                                    type = choice;
                                    if (type == 'Transfer') {
                                      category = 'Transfers';
                                    } else if (['Transfers', 'Cash Withdrawals']
                                        .contains(category)) {
                                      category = 'Other';
                                    }
                                  }))
                      ]),
                      if (type == 'Transfer')
                        DropdownButtonFormField<String>(
                            initialValue: target,
                            isExpanded: true,
                            decoration:
                                const InputDecoration(labelText: 'To account'),
                            items: [
                              for (final a in available)
                                DropdownMenuItem(
                                    value: a.id, child: Text(a.name))
                            ],
                            validator: (v) => v == null || v == account
                                ? 'Select a different destination.'
                                : null,
                            onChanged: (v) => setDialogState(() => target = v)),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        key: ValueKey(type),
                        isExpanded: true,
                        initialValue: category,
                        decoration:
                            const InputDecoration(labelText: 'Category'),
                        items: (type == 'Transfer'
                                ? ['Transfers', 'Cash Withdrawals']
                                : {
                                    ...financeCategories.where((c) => ![
                                          'Transfers',
                                          'Cash Withdrawals'
                                        ].contains(c)),
                                    category
                                  }.toList())
                            .map((value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(value),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => category = value);
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today),
                          label: Text(DateFormat('MMM d, yyyy').format(date)),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: dialogContext,
                              initialDate: date,
                              firstDate: DateTime(2000),
                              lastDate: DateTime.now()
                                  .add(const Duration(days: 3650)),
                            );
                            if (picked != null) {
                              setDialogState(() {
                                date = DateTime(
                                    picked.year, picked.month, picked.day);
                              });
                            }
                          },
                        ),
                      ),
                      TextFormField(
                        controller: notesController,
                        maxLength: 300,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Notes (optional)',
                          prefixIcon: Icon(Icons.notes),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              if (errorText != null)
                Text(errorText!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        final canSave =
                            await widget.authAccess.requireAuthentication(
                          dialogContext,
                          feature: 'save budget entries',
                        );
                        if (!dialogContext.mounted || !canSave) return;
                        setDialogState(() => saving = true);
                        final entry = BudgetEntry(
                          id: id,
                          account: account ?? '',
                          target: type == 'Transfer' ? target ?? '' : '',
                          version: existing?.version ?? 0,
                          source: existing?.source ?? 'Manual',
                          reference: existing?.reference ?? '',
                          title: titleController.text.trim(),
                          amount: parseMinor(amountController.text)! / 100,
                          type: type,
                          category: category,
                          date: date,
                          notes: notesController.text.trim(),
                        );
                        try {
                          if (book != null) {
                            final result =
                                await book.save(entry, review: review);
                            if (result == 'duplicate') {
                              throw const FormatException(
                                  'This record already exists.');
                            }
                          } else if (existing == null) {
                            await widget.controller.addBudgetEntry(entry);
                          } else {
                            await widget.controller.updateBudgetEntry(entry);
                          }
                          if (dialogContext.mounted) {
                            Navigator.pop(dialogContext);
                          }
                          _showMessage(
                            existing == null
                                ? 'Transaction saved.'
                                : 'Transaction updated.',
                          );
                        } catch (error) {
                          if (dialogContext.mounted) {
                            setDialogState(() {
                              saving = false;
                              errorText = financeError(error);
                            });
                          }
                        }
                      },
                child: Text(saving ? 'Saving…' : 'Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteEntry(BudgetEntry entry) async {
    final canDelete = await widget.authAccess.requireAuthentication(
      context,
      feature: 'delete budget entries',
    );
    if (!mounted || !canDelete) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: Text(
            '${entry.title} (${formatRupees(entry.amount)})\nThis reverses any posted balance change. The audit record is retained.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.controller
          .deleteBudgetEntry(entry.id, version: entry.version);
      _showMessage('Transaction deleted.');
    } catch (error) {
      _showMessage(financeError(error));
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _showBudgetSettings() async {
    final canEdit = await widget.authAccess.requireAuthentication(
      context,
      feature: 'set a monthly budget',
    );
    if (!mounted || !canEdit) return;

    final controller = TextEditingController(
      text: widget.controller.budgetSettings.monthlyBudget == 0
          ? ''
          : widget.controller.budgetSettings.monthlyBudget.toStringAsFixed(2),
    );
    final formKey = GlobalKey<FormState>();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => DisposeTextControllers(
          controllers: [controller],
          child: AlertDialog(
            title: const Text('Monthly budget'),
            content: Form(
              key: formKey,
              child: TextFormField(
                controller: controller,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Monthly spending limit',
                  prefixText: 'Rs ',
                ),
                validator: (value) {
                  final amount = parseMinor(value ?? '');
                  if (amount == null || !amount.isFinite || amount < 0) {
                    return 'Enter a valid budget.';
                  }
                  return null;
                },
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  try {
                    await widget.controller.saveBudgetSettings(
                      BudgetSettings(
                        monthlyBudget: parseMinor(controller.text)! / 100,
                      ),
                    );
                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                  } catch (e) {
                    _showMessage(financeError(e));
                  }
                },
                child: const Text('Save'),
              ),
            ],
          )),
    );
  }

  void settings() => Navigator.push(
      context, MaterialPageRoute(builder: (_) => FinanceSettings(finance!)));

  Future<void> _insights() async {
    final book = finance;
    if (book == null || thinking) return;
    final requestedRevision = book.revision;
    setState(() => thinking = true);
    try {
      final result = await book.insights();
      if (mounted && finance == book) {
        setState(() {
          insight = result;
          insightRevision = requestedRevision;
        });
      }
    } catch (e) {
      _showMessage(financeError(e));
    } finally {
      if (mounted) setState(() => thinking = false);
    }
  }

  void _alerts() {
    showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
            child: FractionallySizedBox(
                heightFactor: .75,
                child: AnimatedBuilder(
                    animation: widget.controller,
                    builder: (context, _) {
                      final alerts = finance?.alerts ?? [];
                      return ListView(
                          padding: const EdgeInsets.all(18),
                          children: [
                            Text('Finance alerts',
                                style:
                                    Theme.of(context).textTheme.headlineSmall),
                            if (alerts.isEmpty)
                              const Padding(
                                  padding: EdgeInsets.all(18),
                                  child: Text(
                                      'Your activity and balance alerts will appear here.')),
                            for (final a in alerts)
                              ListTile(
                                  leading: Icon(
                                      a.isRead
                                          ? Icons.notifications_none
                                          : Icons.notifications_active_outlined,
                                      color: LifeSyncPalette.forest),
                                  title: Text(a.title),
                                  subtitle: Text(
                                      '${a.message}\n${DateFormat.yMMMd().add_jm().format(a.createdAt)}'),
                                  trailing: a.isRead
                                      ? null
                                      : IconButton(
                                          tooltip: 'Mark read',
                                          onPressed: () async {
                                            try {
                                              await widget.controller
                                                  .markNotificationRead(a.id);
                                            } catch (e) {
                                              _showMessage(financeError(e));
                                            }
                                          },
                                          icon: const Icon(Icons.done)))
                          ]);
                    }))));
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final book = finance, a = wallet;
        final currentInsight =
            book?.revision == insightRevision ? insight : null;
        final all = history;
        final query = _searchQuery.toLowerCase().trim();
        final entries = all
            .where((e) =>
                (_selectedType == 'All' || e.type == _selectedType) &&
                '${e.title} ${e.notes} ${e.category} ${e.reference} ${book?.account(e.account)?.name ?? ''}'
                    .toLowerCase()
                    .contains(query))
            .toList()
          ..sort((x, y) => y.date.compareTo(x.date));
        final now = DateTime.now();
        final income = _sum(all, 'Income', now),
            expense = _sum(all, 'Expense', now);
        final details = widget.accountId != null;
        final waiting = book != null && !book.ready;
        return Scaffold(
            appBar:
                AppBar(title: Text(a?.name ?? 'Budget & Expenses'), actions: [
              if (book != null && !details) ...[
                IconButton(
                    tooltip: 'Finance alerts',
                    onPressed: _alerts,
                    icon: Badge(
                        isLabelVisible: book.alerts.any((n) => !n.isRead),
                        child: const Icon(Icons.notifications_none))),
                IconButton(
                    tooltip: 'Financial integrations',
                    onPressed: settings,
                    icon: const Icon(Icons.hub_outlined))
              ],
              IconButton(
                  tooltip:
                      details ? 'Manage account' : 'Monthly budget settings',
                  onPressed: details
                      ? () => editWallet(context, book!, wallet: a)
                      : _showBudgetSettings,
                  icon: const Icon(Icons.tune)),
            ]),
            body: Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 980),
                    child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
                        children: [
                          if (book?.error != null)
                            Card(
                                child: ListTile(
                                    title: Text(book!.error!),
                                    trailing: TextButton(
                                        onPressed: book.start,
                                        child: const Text('Retry')))),
                          if (waiting && book.error == null)
                            const LinearProgressIndicator(),
                          if (!waiting) ...[
                            _hero(
                                a?.balance ??
                                    widget.controller.financialBalance,
                                income,
                                expense,
                                a),
                            if (book != null && !details) ...[
                              _heading(
                                  'Accounts',
                                  TextButton.icon(
                                      onPressed: () =>
                                          editWallet(context, book),
                                      icon: const Icon(Icons.add),
                                      label: const Text('Add account'))),
                              if (book.active.isEmpty)
                                Card(
                                    child: ListTile(
                                        leading: const Icon(Icons.add_card),
                                        title: const Text(
                                            'Create your first account'),
                                        subtitle: const Text(
                                            'Set the opening balance for a wallet, bank or cash.'),
                                        onTap: () => editWallet(context, book)))
                              else
                                SizedBox(
                                    height: 178,
                                    child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: book.active.length,
                                        separatorBuilder: (_, __) =>
                                            const SizedBox(width: 12),
                                        itemBuilder: (_, i) =>
                                            _walletCard(book.active[i], i))),
                              if (book.reviews.isNotEmpty) ...[
                                _heading(
                                    'Needs review · ${book.reviews.length}'),
                                for (final row in book.reviews)
                                  Card(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      child: ListTile(
                                          leading: const Icon(
                                              Icons.fact_check_outlined),
                                          title: Text(row.title),
                                          subtitle: Text(
                                              '${row.source} · ${financeDay(row.date)}\n${row.type} · ${formatRupees(row.amount)}'),
                                          onTap: () => _showEntryDialog(
                                              existing: row, review: true),
                                          trailing: IconButton(
                                              tooltip: 'Discard',
                                              onPressed: () =>
                                                  _deleteEntry(row),
                                              icon: const Icon(Icons.close))))
                              ],
                            ],
                            if (all.isNotEmpty) ...[
                              _heading('Cash flow',
                                  Text(DateFormat.yMMMM().format(now))),
                              _chart(all, now),
                              if (book != null && !details) ...[
                                const SizedBox(height: 14),
                                Card(
                                    color: LifeSyncPalette.paleGreen,
                                    child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text('LifeSync AI',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleLarge),
                                              const SizedBox(height: 6),
                                              Text(currentInsight ??
                                                  'Review six months of grouped spending and income with Gemini. Names, notes and transaction references stay private.'),
                                              const SizedBox(height: 10),
                                              if (thinking)
                                                const LinearProgressIndicator()
                                              else
                                                FilledButton.tonalIcon(
                                                    onPressed: _insights,
                                                    icon: const Icon(
                                                        Icons.auto_awesome),
                                                    label: Text(currentInsight ==
                                                            null
                                                        ? 'Analyze my finances'
                                                        : 'Refresh insights'))
                                            ]))),
                              ]
                            ],
                            _heading(
                                details ? 'Account history' : 'Transactions'),
                            TextField(
                                decoration: const InputDecoration(
                                    hintText: 'Search transactions',
                                    prefixIcon: Icon(Icons.search)),
                                onChanged: (s) =>
                                    setState(() => _searchQuery = s)),
                            const SizedBox(height: 8),
                            Wrap(spacing: 6, children: [
                              for (final t in [
                                'All',
                                'Expense',
                                'Income',
                                if (book != null) 'Transfer'
                              ])
                                ChoiceChip(
                                    showCheckmark: false,
                                    label:
                                        Text(t == 'Expense' ? 'Expenses' : t),
                                    selected: _selectedType == t,
                                    onSelected: (_) =>
                                        setState(() => _selectedType = t))
                            ]),
                            if (entries.isEmpty)
                              _emptyState(
                                  hasEntries: all.isNotEmpty,
                                  onAdd: _showEntryDialog),
                            ...entries.map(_entryCard),
                          ]
                        ]))),
            floatingActionButton: waiting || a?.archived == true
                ? null
                : FloatingActionButton.extended(
                    heroTag: 'budget-add-${widget.accountId}',
                    onPressed: _showEntryDialog,
                    icon: const Icon(Icons.add),
                    label: const Text('Add transaction')));
      });

  Widget _heading(String text, [Widget? action]) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(children: [
        Expanded(
            child: Text(text, style: Theme.of(context).textTheme.titleLarge)),
        if (action != null) action
      ]));
  double _sum(Iterable<BudgetEntry> rows, String type, DateTime month) => rows
      .where((e) => e.type == type && DateUtils.isSameMonth(e.date, month))
      .fold<double>(0, (sum, e) => sum + e.amount);

  Widget _hero(double balance, double income, double expense, Wallet? wallet) {
    final limit = widget.controller.budgetSettings.monthlyBudget;
    return Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xff102f29),
                  Color(0xff225640),
                  Color(0xff417967)
                ]),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x2424483a),
                  blurRadius: 20,
                  offset: Offset(0, 8))
            ]),
        child: DefaultTextStyle(
            style: const TextStyle(
                color: Colors.white70, fontSize: 13, height: 1.45),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(wallet == null ? 'TOTAL BALANCE' : 'AVAILABLE BALANCE',
                      style: const TextStyle(
                          letterSpacing: 1.7,
                          fontSize: 11,
                          color: Color(0xffebd29b),
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Text(formatRupees(balance),
                          style: const TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: -1))),
                  const Divider(color: Colors.white24, height: 30),
                  Row(children: [
                    for (final item in [
                      ('↙  Income', wallet?.income ?? income),
                      ('↗  Expenses', wallet?.spent ?? expense)
                    ])
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text(item.$1),
                            FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(formatRupees(item.$2),
                                    style: const TextStyle(
                                        fontSize: 17,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600)))
                          ]))
                  ]),
                  const SizedBox(height: 12),
                  if (wallet == null) ...[
                    Text(limit > 0
                        ? '${DateFormat.MMMM().format(DateTime.now())} · ${(100 * expense / limit).toStringAsFixed(0)}% of ${formatRupees(limit)} spent'
                        : 'This month · Set a monthly limit in settings'),
                    if (limit > 0)
                      _bar(expense / limit, const Color(0xfff5ce88))
                  ] else ...[
                    Text(
                        'Transfers in · ${formatRupees(wallet.inbound)}\nTransfers out · ${formatRupees(wallet.outbound)}'),
                    Text(
                        'Updated ${DateFormat.yMMMd().add_jm().format(wallet.updated)}'),
                    if (wallet.base > 0) ...[
                      Text(
                          '${(100 * wallet.balance / wallet.base).toStringAsFixed(1)}% of ${formatRupees(wallet.base)} remaining'),
                      _bar(wallet.balance / wallet.base, LifeSyncPalette.gold)
                    ]
                  ]
                ])));
  }

  Widget _bar(double fraction, Color color) => Padding(
      padding: const EdgeInsets.only(top: 9),
      child: TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 0, end: fraction.clamp(0.0, 1.0)),
          builder: (_, value, __) => LinearProgressIndicator(
              value: value,
              minHeight: 7,
              borderRadius: BorderRadius.circular(9),
              backgroundColor: color.withValues(alpha: .16),
              color: color)));

  Widget _walletCard(Wallet a, int i) {
    final color = const [
      LifeSyncPalette.forest,
      Color(0xff745428),
      Color(0xff425b86)
    ][i % 3];
    return SizedBox(
        width: 226,
        child: Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => BudgetScreen(
                            controller: widget.controller,
                            authAccess: widget.authAccess,
                            accountId: a.id))),
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(children: [
                            Icon(
                                a.kind == 'Bank Account'
                                    ? Icons.account_balance_outlined
                                    : Icons.wallet_outlined,
                                color: color),
                            const SizedBox(width: 8),
                            Expanded(
                                child: Text(a.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium)),
                            const Icon(Icons.chevron_right, size: 17)
                          ]),
                          const SizedBox(height: 12),
                          FittedBox(
                              alignment: Alignment.centerLeft,
                              fit: BoxFit.scaleDown,
                              child: Text(formatRupees(a.balance),
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(color: color))),
                          const Spacer(),
                          Text(
                              a.base > 0
                                  ? '${(100 * a.balance / a.base).toStringAsFixed(1)}% remaining'
                                  : 'No funded cycle',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          _bar(a.base > 0 ? a.balance / a.base : 0, color)
                        ])))));
  }

  Widget _chart(List<BudgetEntry> rows, DateTime now) {
    final months = [
      for (int offset = 5; offset >= 0; offset--)
        DateTime(now.year, now.month - offset)
    ];
    final points = [
      for (final month in months)
        (_sum(rows, 'Income', month), _sum(rows, 'Expense', month))
    ];
    final max = points
        .expand((p) => [p.$1, p.$2])
        .fold<double>(1, (m, n) => n > m ? n : m);
    final expense = points.last.$2;
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Wrap(spacing: 18, children: [
                Text('●  Income',
                    style: TextStyle(color: LifeSyncPalette.forest)),
                Text('●  Expenses', style: TextStyle(color: Color(0xffa34c37)))
              ]),
              const SizedBox(height: 14),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (int i = 0; i < 6; i++)
                  Expanded(
                      child: Tooltip(
                          message:
                              'Income ${formatRupees(points[i].$1)}\nExpenses ${formatRupees(points[i].$2)}',
                          child: Column(children: [
                            SizedBox(
                                height: 106,
                                child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      for (final bar in [
                                        (points[i].$1, LifeSyncPalette.forest),
                                        (points[i].$2, const Color(0xffca735a))
                                      ])
                                        AnimatedContainer(
                                            duration: const Duration(
                                                milliseconds: 420),
                                            width: 10,
                                            margin: const EdgeInsets.symmetric(
                                                horizontal: 1),
                                            height: bar.$1 / max * 104,
                                            decoration: BoxDecoration(
                                                color: bar.$2,
                                                borderRadius:
                                                    BorderRadius.circular(4)))
                                    ])),
                            const SizedBox(height: 6),
                            FittedBox(
                                child: Text(DateFormat.MMM().format(months[i]),
                                    style: const TextStyle(fontSize: 12)))
                          ])))
              ]),
              if (wallet == null && expense > 0 && finance != null) ...[
                const Divider(height: 26),
                Text('Spending by account',
                    style: Theme.of(context).textTheme.titleMedium),
                for (final a in finance!.accounts)
                  if (rows.any((e) =>
                      e.account == a.id &&
                      e.type == 'Expense' &&
                      DateUtils.isSameMonth(e.date, now)))
                    Builder(builder: (_) {
                      final value = _sum(
                          rows.where((e) => e.account == a.id), 'Expense', now);
                      return Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Column(children: [
                            Row(children: [
                              Expanded(child: Text(a.name)),
                              Text(formatRupees(value))
                            ]),
                            _bar(value / expense, LifeSyncPalette.leaf)
                          ]));
                    })
              ]
            ])));
  }

  Widget _entryCard(BudgetEntry entry) {
    final isIncome = entry.type == 'Income';
    final transfer = entry.type == 'Transfer';
    final color = transfer
        ? LifeSyncPalette.forest
        : isIncome
            ? Colors.green.shade700
            : Colors.red.shade700;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.1),
          child: Icon(
            transfer
                ? Icons.swap_horiz
                : isIncome
                    ? Icons.south_west
                    : Icons.north_east,
            color: color,
          ),
        ),
        title: Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          "${finance?.account(entry.account)?.name ?? entry.category}${transfer ? ' → ${finance?.account(entry.target)?.name ?? ''}' : ''} · ${entry.category} · ${DateFormat.yMMMd().format(entry.date)} · ${entry.source}",
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
                constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * .26),
                child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      "${transfer ? (entry.account == widget.accountId ? '−' : entry.target == widget.accountId ? '+' : '⇄ ') : isIncome ? '+' : '−'}${formatRupees(entry.amount)}",
                      style:
                          TextStyle(fontWeight: FontWeight.bold, color: color),
                    ))),
            PopupMenuButton<String>(
              tooltip: 'Transaction options',
              onSelected: (value) {
                if (value == 'edit') {
                  _showEntryDialog(
                      existing: entry,
                      review: finance?.reviews.contains(entry) == true);
                }
                if (value == 'delete') _deleteEntry(entry);
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.edit),
                    title: Text('Edit'),
                  ),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    dense: true,
                    leading: Icon(Icons.delete_outline, color: Colors.red),
                    title: Text('Delete'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyState({
    required bool hasEntries,
    required VoidCallback onAdd,
  }) {
    return SingleChildScrollView(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.account_balance_wallet_outlined,
                  size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 12),
              Text(
                hasEntries ? 'No matching transactions' : 'No transactions yet',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                hasEntries
                    ? 'Try another search or filter.'
                    : 'Add income and expenses to track your balance.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              if (!hasEntries) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add),
                  label: const Text('Add first transaction'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
