import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'finance_import.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import '../models/life_sync_models.dart';
import '../utils/local_id.dart';

const financeChannel = MethodChannel('lifesync/finance');
const accountKinds = [
  'Bank Account',
  'EasyPaisa',
  'JazzCash',
  'Cash',
  'Salary',
  'Freelance Income',
  'Other'
];
const financeCategories = [
  'Salary',
  'Freelance Income',
  'Business Income',
  'Shopping',
  'Food',
  'Transportation',
  'Transport',
  'Housing',
  'Bills',
  'Education',
  'Healthcare',
  'Health',
  'Entertainment',
  'Transfers',
  'Cash Withdrawals',
  'Other'
];
String financeDay(DateTime d) => DateFormat('yyyy-MM-dd', 'en_US').format(d);
int? parseMinor(String value) {
  final raw = value.trim();
  if (!RegExp(r'^(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d{1,2})?$').hasMatch(raw)) {
    return null;
  }
  final parts = raw.replaceAll(',', '').split('.');
  if (parts.first.length > 12) return null;
  final n = int.parse(parts.first) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
  return n <= 10000000000000 ? n : null;
}

class Wallet {
  Wallet(Map<String, dynamic> d)
      : id = d['id'],
        name = d['name'],
        kind = d['kind'],
        version = d['version'],
        balance = d['balance'] / 100,
        base = d['base'] / 100,
        income = d['income'] / 100,
        spent = d['spent'] / 100,
        inbound = d['inbound'] / 100,
        outbound = d['outbound'] / 100,
        archived = d['archived'],
        alerts = d['alerts'],
        thresholds = List<int>.from(d['thresholds']),
        updated = DateTime.fromMillisecondsSinceEpoch(d['updated']);
  final String id, name, kind;
  final double balance, base, income, spent, inbound, outbound;
  final int version;
  final List<int> thresholds;
  final bool archived, alerts;
  final DateTime updated;
}

String financeError(Object e) {
  if (e is FirebaseFunctionsException) {
    if (['invalid-argument', 'failed-precondition'].contains(e.code)) {
      return e.message ?? 'Check the record.';
    }
    if (e.code == 'not-found') return 'Finance services need to be deployed.';
    if (e.code == 'unauthenticated') return 'Sign in again to continue.';
  }
  if (e is FormatException) return e.message;
  return 'Could not synchronize. Check your connection and try again.';
}

class FinanceService extends ChangeNotifier {
  FinanceService(this.uid);
  final String uid;
  final _streams = <StreamSubscription>[];
  List<Wallet> accounts = [];
  List<Wallet> get active => accounts.where((a) => !a.archived).toList();
  List<BudgetEntry> entries = [], reviews = [];
  List<LifeNotification> alerts = [];
  Map<String, dynamic>? mail;
  bool auto = false, ready = false, _closed = false;
  int revision = 0;
  String? error;
  Wallet? account(String id) => accounts.where((a) => a.id == id).firstOrNull;
  double get total =>
      active.fold<int>(0, (total, a) => total + (a.balance * 100).round()) /
      100;
  DocumentReference<Map<String, dynamic>> get ref =>
      FirebaseFirestore.instance.doc('users/$uid/finance/ledger');

  Future<Map<String, dynamic>> call(Map<String, dynamic> data,
      {String endpoint = 'financeCommand'}) async {
    if (_closed) throw const FormatException('Account changed.');
    final response = await FirebaseFunctions.instance
        .httpsCallable(endpoint,
            options:
                HttpsCallableOptions(timeout: const Duration(seconds: 120)))
        .call({...data, 'expectedUid': uid});
    return Map<String, dynamic>.from(response.data);
  }

  Future<String> insights() async {
    if (_closed) throw const FormatException('Account changed.');
    final result = await FirebaseFunctions.instance
        .httpsCallable('financeInsights',
            options: HttpsCallableOptions(timeout: const Duration(seconds: 90)))
        .call<String>({
      'expectedUid': uid,
      'month': financeDay(DateTime.now()).substring(0, 7)
    });
    return result.data;
  }

  void _failed(Object e) {
    if (!_closed) {
      error = financeError(e);
      notifyListeners();
    }
  }

  bool smsAvailable = false, _scanning = false;
  String? smsSender, smsError;
  Timer? _timer;
  String get _smsKey => 'finance.sms.$uid';

  Future<void> _restoreSms() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      smsAvailable =
          await financeChannel.invokeMethod<bool>('available') == true;
      if (!smsAvailable || _closed) return;
      final prefs = await SharedPreferences.getInstance();
      smsSender = prefs.getString(_smsKey);
      if (_closed) return;
      notifyListeners();
      _timer?.cancel();
      _timer = Timer.periodic(const Duration(minutes: 1), (_) => scanSms());
      await scanSms();
    } on PlatformException {
      smsAvailable = false;
    }
  }

  Future<void> selectSender(String? sender) async {
    final prefs = await SharedPreferences.getInstance();
    if (sender == null) {
      smsSender = null;
      await prefs.remove(_smsKey);
      await prefs.remove('$_smsKey.since');
    } else {
      if (!RegExp(r'^(?:[A-Za-z][A-Za-z0-9 -]{1,19}|[0-9]{4,6})$')
          .hasMatch(sender)) {
        throw const FormatException(
            'Use an institution sender ID or a 4–6 digit short code.');
      }
      if (await financeChannel.invokeMethod<bool>('request') != true) {
        throw const FormatException(
            'Permission denied. Use manual import or enable SMS in device settings.');
      }
      if (_closed) return;
      await prefs.setInt(
          '$_smsKey.since', DateTime.now().millisecondsSinceEpoch);
      await prefs.setString(_smsKey, sender);
      smsSender = sender;
    }
    smsError = null;
    if (!_closed) notifyListeners();
  }

  Future<void> scanSms() async {
    final sender = smsSender;
    if (_closed ||
        _scanning ||
        sender == null ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _scanning = true;
    try {
      if (await financeChannel.invokeMethod<bool>('granted') != true) {
        throw const FormatException(
            'SMS permission is off. Disconnect or re-enable in device settings.');
      }
      final prefs = await SharedPreferences.getInstance();
      final until = DateTime.now().millisecondsSinceEpoch;
      final since = prefs.getInt('$_smsKey.since') ?? until;
      final rows = await financeChannel.invokeListMethod<dynamic>(
          'scan', {'sender': sender, 'since': since, 'until': until});
      for (final row in rows ?? []) {
        if (_closed || smsSender != sender) return;
        final alert = parseFinancialAlert(
            row['body'], DateTime.fromMillisecondsSinceEpoch(row['date']));
        if (alert != null) await submitImport(alert);
      }
      if (!_closed && sender == smsSender) {
        await prefs.setInt('$_smsKey.since', until);
      }
      smsError = null;
    } catch (e) {
      smsError = financeError(e);
    } finally {
      _scanning = false;
      if (!_closed) notifyListeners();
    }
  }

  Future<void> start() async {
    for (final s in _streams) {
      await s.cancel();
    }
    _streams.clear();
    if (_closed) return;
    error = null;
    notifyListeners();
    try {
      await call({'op': 'init'});
      if (!_closed) unawaited(_restoreSms());
      if (_closed) return;
      _streams.add(ref.snapshots().listen((doc) {
        final d = doc.data();
        if (d == null || _closed) return;
        accounts = [
          for (final a in d['accounts']) Wallet(Map<String, dynamic>.from(a))
        ];
        auto = d['auto'] == true;
        revision = d['revision'] ?? 0;
        mail = d['mail'] == null ? null : Map<String, dynamic>.from(d['mail']);
        ready = true;
        notifyListeners();
      }, onError: _failed));
      _streams.add(ref
          .collection('entries')
          .orderBy('updated', descending: true)
          .snapshots()
          .listen((snapshot) {
        if (_closed) return;
        final posted = <BudgetEntry>[], pending = <BudgetEntry>[];
        for (final doc in snapshot.docs) {
          final d = doc.data();
          if (d['status'] == 'void') continue;
          final row = BudgetEntry.fromJson({...d, 'amount': d['minor'] / 100});
          (d['status'] == 'review' ? pending : posted).add(row);
        }
        entries = posted;
        reviews = pending;
        notifyListeners();
      }, onError: _failed));
      _streams.add(ref
          .collection('alerts')
          .orderBy('created', descending: true)
          .snapshots()
          .listen((snapshot) {
        if (_closed) return;
        alerts = [
          for (final doc in snapshot.docs)
            LifeNotification(
                id: 'finance-${doc.id}',
                title: doc['title'],
                message: doc['message'],
                isRead: doc['read'],
                createdAt: DateTime.fromMillisecondsSinceEpoch(doc['created']),
                type: 'Finance')
        ];
        notifyListeners();
      }, onError: _failed));
    } catch (e) {
      _failed(e);
    }
  }

  Future<List<Map<String, dynamic>>> audit() async {
    final result = await ref
        .collection('audit')
        .orderBy('revision', descending: true)
        .limit(100)
        .get();
    return [for (final row in result.docs) row.data()];
  }

  Future<String> save(BudgetEntry row, {bool review = false}) async {
    final result = await call({
      ...row.toJson(),
      'op': review
          ? 'approve'
          : row.version > 0
              ? 'edit'
              : 'post',
      'minor': (row.amount * 100).round(),
      'date': financeDay(row.date)
    });
    return result['status'];
  }

  Future<String> submitImport(Map<String, dynamic> data) async {
    final result = await call(
        {...data, 'op': 'import', 'id': data['id'] ?? createLocalId()});
    return result['status'];
  }

  @override
  void dispose() {
    _closed = true;
    _timer?.cancel();
    for (final s in _streams) {
      s.cancel();
    }
    super.dispose();
  }
}
