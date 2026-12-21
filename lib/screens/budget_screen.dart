import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/life_sync_models.dart';
import '../state/app_controller.dart';
import '../utils/currency.dart';
import '../utils/local_id.dart';
import '../widgets/auth_required_prompt.dart';
import '../widgets/dispose_text_controllers.dart';

class BudgetScreen extends StatefulWidget {
  const BudgetScreen({
    required this.controller,
    required this.authAccess,
    super.key,
  });

  final AppController controller;
  final AuthRequiredPrompt authAccess;

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends State<BudgetScreen> {
  static const _categories = [
    'Salary',
    'Food',
    'Transport',
    'Housing',
    'Bills',
    'Health',
    'Education',
    'Shopping',
    'Other',
  ];

  String _selectedType = 'All';
  String _searchQuery = '';

  Future<void> _showEntryDialog({BudgetEntry? existing}) async {
    final canEdit = await widget.authAccess.requireAuthentication(
      context,
      feature: existing == null ? 'add budget entries' : 'edit budget entries',
    );
    if (!mounted || !canEdit) return;

    final formKey = GlobalKey<FormState>();
    final titleController = TextEditingController(text: existing?.title ?? '');
    final amountController = TextEditingController(
      text: existing == null ? '' : existing.amount.toStringAsFixed(2),
    );
    final notesController = TextEditingController(text: existing?.notes ?? '');
    var type = existing?.type ?? 'Expense';
    var category = existing?.category ?? _categories.first;
    var date = existing?.date ?? DateTime.now();
    var saving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => DisposeTextControllers(
          controllers: [titleController, amountController, notesController],
          child: AlertDialog(
            title:
                Text(existing == null ? 'Add transaction' : 'Edit transaction'),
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
                        autofocus: true,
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
                          final amount = double.tryParse(value?.trim() ?? '');
                          if (amount == null ||
                              !amount.isFinite ||
                              amount <= 0) {
                            return 'Enter an amount greater than zero.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                            value: 'Expense',
                            label: Text('Expense'),
                            icon: Icon(Icons.arrow_upward),
                          ),
                          ButtonSegment(
                            value: 'Income',
                            label: Text('Income'),
                            icon: Icon(Icons.arrow_downward),
                          ),
                        ],
                        selected: {type},
                        onSelectionChanged: (selection) =>
                            setDialogState(() => type = selection.first),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        decoration:
                            const InputDecoration(labelText: 'Category'),
                        items: _categories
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
                          id: existing?.id ?? createLocalId(),
                          title: titleController.text.trim(),
                          amount: double.parse(amountController.text.trim()),
                          type: type,
                          category: category,
                          date: date,
                          notes: notesController.text.trim(),
                        );
                        try {
                          if (existing == null) {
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
                            setDialogState(() => saving = false);
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(
                                content:
                                    Text('Could not save transaction: $error'),
                              ),
                            );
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
        content: Text('${entry.title} (${formatRupees(entry.amount)})'),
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
      await widget.controller.deleteBudgetEntry(entry.id);
      _showMessage('Transaction deleted.');
    } catch (error) {
      _showMessage('Could not delete transaction: $error');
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
      builder: (dialogContext) => AlertDialog(
        title: const Text('Monthly budget'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Monthly spending limit',
              prefixText: 'Rs ',
            ),
            validator: (value) {
              final amount = double.tryParse(value?.trim() ?? '');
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
              await widget.controller.saveBudgetSettings(
                BudgetSettings(
                  monthlyBudget: double.parse(controller.text.trim()),
                ),
              );
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final entries = widget.controller.budgetEntries.where((entry) {
          final matchesType =
              _selectedType == 'All' || entry.type == _selectedType;
          final query = _searchQuery.trim().toLowerCase();
          final matchesSearch = query.isEmpty ||
              entry.title.toLowerCase().contains(query) ||
              entry.category.toLowerCase().contains(query) ||
              entry.notes.toLowerCase().contains(query);
          return matchesType && matchesSearch;
        }).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
        final income = _sumType('Income');
        final expenses = _sumType('Expense');

        return Scaffold(
          appBar: AppBar(
            title: const Text('Budget & Expenses'),
            actions: [
              IconButton(
                tooltip: 'Monthly budget settings',
                onPressed: _showBudgetSettings,
                icon: const Icon(Icons.tune),
              ),
            ],
          ),
          body: Column(
            children: [
              _summary(income, expenses),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  decoration: InputDecoration(
                    hintText: 'Search transactions',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() => _searchQuery = ''),
                          ),
                  ),
                  onChanged: (value) => setState(() => _searchQuery = value),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'All', label: Text('All')),
                    ButtonSegment(value: 'Expense', label: Text('Expenses')),
                    ButtonSegment(value: 'Income', label: Text('Income')),
                  ],
                  selected: {_selectedType},
                  onSelectionChanged: (values) =>
                      setState(() => _selectedType = values.first),
                ),
              ),
              Expanded(
                child: entries.isEmpty
                    ? _emptyState(
                        hasEntries: widget.controller.budgetEntries.isNotEmpty,
                        onAdd: _showEntryDialog,
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: entries.length,
                        itemBuilder: (context, index) =>
                            _entryCard(entries[index]),
                      ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'budget-add',
            onPressed: _showEntryDialog,
            icon: const Icon(Icons.add),
            label: const Text('Add transaction'),
          ),
        );
      },
    );
  }

  double _sumType(String type) => widget.controller.budgetEntries
      .where((entry) => entry.type == type)
      .fold(0, (total, entry) => total + entry.amount);

  Widget _summary(double income, double expenses) {
    final limit = widget.controller.budgetSettings.monthlyBudget;
    final progress = limit <= 0 ? 0.0 : expenses / limit;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  _summaryValue('Income', income, Colors.green.shade700),
                  _divider(),
                  _summaryValue('Expenses', expenses, Colors.red.shade700),
                  _divider(),
                  _summaryValue(
                    'Balance',
                    income - expenses,
                    const Color(0xFF1B4332),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: limit <= 0
                    ? Text(
                        'Set a monthly budget limit to enable spending alerts.',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade600),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          LinearProgressIndicator(
                            value: progress.clamp(0, 1),
                            minHeight: 7,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${(progress * 100).toStringAsFixed(0)}% of monthly budget used',
                            style: TextStyle(
                              fontSize: 11,
                              color: progress >= 1
                                  ? Colors.red.shade700
                                  : Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryValue(String label, double value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(label,
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatRupees(value),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() =>
      Container(width: 1, height: 36, color: Colors.grey.shade300);

  Widget _entryCard(BudgetEntry entry) {
    final isIncome = entry.type == 'Income';
    final color = isIncome ? Colors.green.shade700 : Colors.red.shade700;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.1),
          child: Icon(
            isIncome ? Icons.south_west : Icons.north_east,
            color: color,
          ),
        ),
        title: Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${entry.category} • ${DateFormat('MMM d, yyyy').format(entry.date)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${isIncome ? '+' : '−'}${formatRupees(entry.amount)}',
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
            PopupMenuButton<String>(
              tooltip: 'Transaction options',
              onSelected: (value) {
                if (value == 'edit') _showEntryDialog(existing: entry);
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
