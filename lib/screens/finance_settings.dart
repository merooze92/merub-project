import '../theme/interactive.dart';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/finance_import.dart';
import '../services/finance_service.dart';
import '../services/reminders.dart';
import '../utils/currency.dart';
import '../utils/local_id.dart';
import '../widgets/life_sync_ui.dart';

Future<void> editWallet(BuildContext context, FinanceService service,
    {Wallet? wallet}) async {
  final form = GlobalKey<FormState>();
  String name = wallet?.name ?? '',
      kind = wallet?.kind ?? accountKinds.first,
      opening = '0',
      levels = (wallet?.thresholds ?? [50, 40, 20]).join(', ');
  final id = wallet?.id ?? createLocalId();
  bool alerts = wallet?.alerts ?? true, busy = false;
  String? error;
  List<int> percentages() =>
      levels.split(',').map((s) => int.tryParse(s.trim()) ?? 0).toList();
  await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, update) {
            Future<void> submit(String op) async {
              if (busy || !form.currentState!.validate()) return;
              update(() => busy = true);
              try {
                await service.call({
                  'op': op,
                  'id': id,
                  'version': wallet?.version,
                  'name': name.trim(),
                  'kind': kind,
                  'opening': parseMinor(opening),
                  'thresholds': percentages(),
                  'alerts': alerts
                });
                if (context.mounted) Navigator.pop(context);
              } catch (e) {
                if (context.mounted) {
                  update(() {
                    busy = false;
                    error = financeError(e);
                  });
                }
              }
            }

            return AlertDialog(
                title: Text(wallet == null ? 'New account' : 'Manage account'),
                content: SizedBox(
                    width: 420,
                    child: SingleChildScrollView(
                        child: Form(
                            key: form,
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextFormField(
                                      initialValue: name,
                                      maxLength: 48,
                                      onChanged: (s) => name = s,
                                      decoration: const InputDecoration(
                                          labelText: 'Account name',
                                          hintText: 'Example — HBL'),
                                      validator: (s) => s!.trim().isEmpty
                                          ? 'Enter a name.'
                                          : null),
                                  DropdownButtonFormField<String>(
                                      initialValue: kind,
                                      isExpanded: true,
                                      items: [
                                        for (final v in accountKinds)
                                          DropdownMenuItem(
                                              value: v, child: Text(v))
                                      ],
                                      onChanged: (s) => kind = s!,
                                      decoration: const InputDecoration(
                                          labelText: 'Account type')),
                                  const SizedBox(height: 12),
                                  if (wallet == null)
                                    TextFormField(
                                        initialValue: opening,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true),
                                        decoration: const InputDecoration(
                                            labelText: 'Opening balance',
                                            prefixText: 'Rs '),
                                        onChanged: (v) => opening = v,
                                        validator: (v) => parseMinor(v!) == null
                                            ? 'Use up to two decimal places.'
                                            : null),
                                  SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: const Text('Spending alerts'),
                                      value: alerts,
                                      onChanged: (v) =>
                                          update(() => alerts = v)),
                                  TextFormField(
                                      initialValue: levels,
                                      decoration: const InputDecoration(
                                          labelText: 'Remaining percentages',
                                          helperText:
                                              'Separate levels with commas'),
                                      onChanged: (s) => levels = s,
                                      validator: (_) => percentages().length >
                                                  10 ||
                                              percentages()
                                                  .any((n) => n < 1 || n > 99)
                                          ? 'Use 1–10 levels between 1 and 99.'
                                          : null),
                                  if (wallet != null) ...[
                                    const SizedBox(height: 12),
                                    Text(
                                        'Cycle baseline · ${formatRupees(wallet.base)}'),
                                    TextButton(
                                        onPressed: busy || wallet.archived
                                            ? null
                                            : () => submit('cycle'),
                                        child: const Text(
                                            'Start cycle at current balance')),
                                    TextButton(
                                        onPressed: busy
                                            ? null
                                            : () => submit('archive'),
                                        child: Text(wallet.archived
                                            ? 'Restore account'
                                            : 'Remove account · keep history')),
                                  ],
                                  if (error != null)
                                    Text(error!,
                                        style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .error))
                                ])))),
                actions: [
                  TextButton(
                      onPressed: busy ? null : () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: busy ? null : () => submit('account'),
                      child: Text(busy ? 'Saving…' : 'Save account'))
                ]);
          }));
}

class FinanceSettings extends StatefulWidget {
  const FinanceSettings(this.service, {super.key, this.shared = false});
  final FinanceService service;
  final bool shared;
  @override
  State<FinanceSettings> createState() => _FinanceSettingsState();
}

class _FinanceSettingsState extends State<FinanceSettings> {
  FinanceService get service => widget.service;
  bool busy = false;
  String? feedback;
  @override
  void initState() {
    super.initState();
    if (widget.shared) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) run(() => sms(true));
      });
    }
  }

  Future<void> run(Future<String?> Function() work) async {
    if (busy) return;
    setState(() {
      busy = true;
      feedback = null;
    });
    try {
      feedback = await work();
    } catch (e) {
      feedback = financeError(e);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<String?> ask(String title, String description, String? label,
      {String accept = 'Continue'}) async {
    String value = '';
    return showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
                title: Text(title),
                content: SingleChildScrollView(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(description),
                  if (label != null) ...[
                    const SizedBox(height: 16),
                    TextField(
                        autocorrect: false,
                        enableSuggestions: false,
                        maxLines: 4,
                        minLines: 1,
                        maxLength: 2500,
                        decoration: InputDecoration(labelText: label),
                        onChanged: (s) => value = s)
                  ]
                ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, value.trim()),
                      child: Text(accept))
                ]));
  }

  Future<String?> sms(bool shared) async {
    final answer = await ask(
        'Analyze one alert',
        'Only share a completed PKR transaction. Never include a PIN, OTP or password. Analysis runs on this device. Only structured details are submitted after your approval.',
        shared ? null : 'Paste financial SMS',
        accept: 'Analyze');
    if (answer == null) return null;
    final raw =
        shared ? await financeChannel.invokeMethod<String>('consume') : answer;
    final data = parseFinancialAlert(raw ?? '', DateTime.now());
    if (data == null) {
      return 'No supported completed transaction found. Enter it manually if needed.';
    }
    if (!mounted) return null;
    return preview([data]);
  }

  Future<String?> csv() async {
    if (await ask(
            'Statement format',
            'Select a UTF-8 CSV with up to 100 rows. Use this header in order.\n\ndate,account,type,amount,category,reference,status\n\nUse YYYY-MM-DD, Income / Expense / Transfer, positive PKR amounts and confirmed status. Pending and failed rows are skipped. Exclude credentials and account numbers.',
            null,
            accept: 'Select CSV') ==
        null) {
      return null;
    }
    final result = await FilePicker.pickFiles(
        type: FileType.custom, allowedExtensions: ['csv']);
    if (result.isEmpty) return null;
    final bytes = await result.single.readAsBytes();
    if (bytes.length > 500000) {
      return 'Please select a readable CSV under 500 KB.';
    }
    List<Map<String, dynamic>> rows;
    try {
      rows = parseStatement(utf8.decode(bytes));
    } catch (_) {
      return 'Check the CSV format. No records were submitted.';
    }
    if (!mounted) return null;
    return preview(rows);
  }

  Future<String?> preview(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return 'No confirmed records found.';
    final details = rows
        .map((r) =>
            "${r['institution']} · ${r['date']}\n${r['type']} · ${formatRupees(r['minor'] / 100)} · ${r['category']}")
        .join('\n\n');
    if (await ask(
            'Review import',
            "${service.auto ? 'Clear matches can post immediately.' : 'Every item will need review in Budget.'} Transfers always need confirmation.\n\n$details",
            null,
            accept: 'Import') ==
        null) {
      return null;
    }
    int saved = 0, pending = 0, duplicates = 0;
    for (final row in rows) {
      try {
        final status = await service.submitImport(row);
        if (status == 'duplicate') {
          duplicates++;
        } else if (status == 'review') {
          pending++;
        } else {
          saved++;
        }
      } catch (e) {
        return 'Stopped after ${saved + pending + duplicates} rows. ${financeError(e)}';
      }
    }
    return '$saved recorded · $pending for review in Budget · $duplicates duplicates';
  }

  Future<String?> history() async {
    final rows = await service.audit();
    if (!mounted) return null;
    await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => SafeArea(
            child: FractionallySizedBox(
                heightFactor: .8,
                child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      Text('Recent changes',
                          style: Theme.of(context).textTheme.headlineSmall),
                      const Text(
                          'The latest 100 account and transaction changes.'),
                      if (rows.isEmpty)
                        const ListTile(title: Text('No changes recorded yet.')),
                      for (final row in rows)
                        LifeCard(
                            margin: const EdgeInsets.only(top: 10),
                            child: ExpansionTile(
                                title: Text(row['next']?['title'] ??
                                    row['next']?['name'] ??
                                    'Automatic posting'),
                                subtitle: Text(
                                    "#${row['revision']} · ${row['op']} · ${DateFormat.yMMMd().add_jm().format(DateTime.fromMillisecondsSinceEpoch(row['at']))}"),
                                children: [
                                  for (final field in ['previous', 'next'])
                                    if (row[field]?['minor'] != null)
                                      ListTile(
                                          title: Text(
                                              "${field == 'previous' ? 'Before' : 'After'} · ${row[field]['type']} · ${formatRupees(row[field]['minor'] / 100)}"),
                                          subtitle: Text(
                                              "${row[field]['source']} · ${row[field]['category']} · ${row[field]['status']}")),
                                  for (final c in row['changes'] ?? [])
                                    ListTile(
                                        title: Text(service
                                                .account(c['account'])
                                                ?.name ??
                                            'Account'),
                                        subtitle: Text(
                                            "${formatRupees(c['from'] / 100)} → ${formatRupees(c['to'] / 100)}"))
                                ]))
                    ]))));
    return null;
  }

  Future<String?> mailbox(String op) async {
    String? sender;
    if (op == 'connect') {
      sender = await ask(
          'Connect Gmail',
          'Create a Gmail label named LifeSyncFinance and filter only your institution’s transaction alerts into it. Gmail grants read-only access to the mailbox. LifeSync queries this label and the exact sender below for new alerts. You will confirm the connected address before syncing.',
          'Exact sender email');
      if (sender == null) return null;
    }
    if (op == 'disconnect' &&
        await ask(
                'Disconnect Gmail?',
                'Revoke Google access and remove the stored authorization. Imported transactions remain available to review or remove.',
                null,
                accept: 'Disconnect') ==
            null) {
      return null;
    }
    final result = await service
        .call({'op': op, 'sender': sender}, endpoint: 'financeMailbox');
    if (op == 'connect') {
      final url = Uri.parse(result['url']);
      if (url.scheme != 'https' ||
          url.host != 'accounts.google.com' ||
          !await launchUrl(url, mode: LaunchMode.externalApplication)) {
        return 'Allow browser pop-ups and try connecting again.';
      }
      return 'Complete Google consent, return here and verify the address.';
    }
    return op == 'sync'
        ? "${result['count']} new records. Review pending items in Budget."
        : 'Email settings updated.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Financial integrations')),
      body: AnimatedBuilder(
          animation: service,
          builder: (context, _) {
            final mail = service.mail;
            final android =
                !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
            return Center(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 700),
                    child:
                        ListView(padding: const EdgeInsets.all(16), children: [
                      const StudioHeader('Your data, your call',
                          'Import individual alerts or statements. LifeSync records activity and cannot move money.',
                          icon: Icons.shield_outlined),
                      if (busy) const LinearProgressIndicator(),
                      if (feedback != null)
                        LifeCard(
                            child: ListTile(
                                title: Text(feedback!),
                                trailing: IconButton(
                                    onPressed: () =>
                                        setState(() => feedback = null),
                                    icon: const Icon(Icons.close)))),
                      const SizedBox(height: 16),
                      LifeCard(
                          child: Column(children: [
                        SwitchListTile(
                            title: const Text('Automatic posting'),
                            subtitle: const Text(
                                'Post clear, referenced matches and create recognized accounts for incoming funds. Unclear records stay in review.'),
                            value: service.auto,
                            onChanged: busy
                                ? null
                                : (v) => run(() async {
                                      await service.call({
                                        'op': 'auto',
                                        'enabled': v,
                                        'id': createLocalId()
                                      });
                                      return 'Detection settings saved.';
                                    })),
                        const Divider(),
                        if (service.smsAvailable)
                          SwitchListTile(
                              title: const Text('Check new financial SMS'),
                              subtitle: Text(service.smsError ??
                                  (service.smsSender == null
                                      ? 'Off · optional Android access'
                                      : 'From ${service.smsSender} · while LifeSync is open')),
                              value: service.smsSender != null,
                              onChanged: busy
                                  ? null
                                  : (enabled) => run(() async {
                                        String? sender;
                                        if (enabled) {
                                          sender = await ask(
                                              'Allow SMS detection?',
                                              'Android grants sensitive SMS access. LifeSync checks only new PKR alerts from the institution sender you specify while the app is open. Matching uses device filters. Only extracted transaction fields sync to your account. Use manual import to avoid this permission.',
                                              'Institution sender ID or short code');
                                          if (sender == null) return null;
                                        }
                                        await service.selectSender(sender);
                                        return enabled
                                            ? 'Detection enabled for new alerts.'
                                            : 'Detection disabled. Revoke SMS permission in Android settings if desired.';
                                      })),
                        ListTile(
                            leading: const Icon(Icons.sms_outlined),
                            title: const Text('Import a financial SMS'),
                            subtitle: Text(android
                                ? 'Share from Messages or paste one alert. No inbox permission needed.'
                                : 'Paste an alert. Automatic inbox access is unavailable.'),
                            onTap: busy ? null : () => run(() => sms(false))),
                        ListTile(
                            leading: const Icon(Icons.file_upload_outlined),
                            title: const Text('Import CSV statement'),
                            subtitle: const Text('Preview before saving'),
                            onTap: busy ? null : () => run(csv))
                      ])),
                      const SizedBox(height: 16),
                      LifeCard(
                          child: Column(children: [
                        ListTile(
                            leading: const Icon(Icons.mail_outline),
                            title: Text(
                                mail == null ? 'Connect Gmail' : mail['email']),
                            subtitle: Text(mail == null
                                ? 'Optional · read-only OAuth'
                                : "${mail['sender']}\n${mail['enabled'] == true ? 'Sync every 15 minutes' : 'Sync paused'}${mail['error'] == true ? ' · Check connection' : ''}${mail['last'] == null ? '' : '\nLast sync ${DateFormat.MMMd().add_jm().format(DateTime.fromMillisecondsSinceEpoch(mail['last']))}'}")),
                        Wrap(alignment: WrapAlignment.center, children: [
                          for (final entry in (mail == null
                                  ? {'connect': 'Connect'}
                                  : {
                                      if (mail['enabled'] == true) ...{
                                        'pause': 'Pause',
                                        'sync': 'Sync now'
                                      } else
                                        'enable': 'Confirm email & enable',
                                      'disconnect': 'Disconnect'
                                    })
                              .entries)
                            TextButton(
                                onPressed: busy
                                    ? null
                                    : () => run(() => mailbox(entry.key)),
                                child: Text(entry.value))
                        ])
                      ])),
                      const SizedBox(height: 16),
                      if (Reminders.supported)
                        ValueListenableBuilder(
                            valueListenable: Reminders.status,
                            builder: (_, status, __) => LifeCard(
                                child: ListTile(
                                    leading:
                                        const Icon(Icons.notifications_none),
                                    title: const Text('Device notifications'),
                                    subtitle: Text(status),
                                    onTap: Reminders.settings))),
                      const SizedBox(height: 18),
                      ListTile(
                          leading: const Icon(Icons.history),
                          title: const Text('Activity audit trail'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: busy ? null : () => run(history)),
                      Text('Account monitoring',
                          style: Theme.of(context).textTheme.titleLarge),
                      for (final a in service.accounts)
                        ListTile(
                            title: Text(a.name),
                            subtitle: Text(a.archived
                                ? 'Archived · restore'
                                : a.alerts
                                    ? "${a.thresholds.join('% · ')}% remaining"
                                    : 'Alerts off'),
                            trailing: const Icon(Icons.tune),
                            onTap: () =>
                                editWallet(context, service, wallet: a)),
                      OutlinedButton.icon(
                          onPressed: () => editWallet(context, service),
                          icon: const Icon(Icons.add),
                          label: const Text('Add account')),
                      const SizedBox(height: 16),
                      const Text(
                          'Only transaction fields are saved. Removing an entry reverses its effect and preserves the audit trail. Never enter account numbers, PINs or passwords. Finance insights share grouped amounts with Gemini only when requested.')
                    ])));
          }));
}
