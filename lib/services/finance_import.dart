import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:csv/csv.dart';
import 'finance_service.dart';

String _id(String s) => sha256.convert(utf8.encode(s)).toString();
final _unsafe = RegExp(
    r'\b(otp|pin|password|code|failed|pending|reversed|unsuccessful|declined|cancelled|canceled|requested|processing|scheduled|verification|unsuccessful|expired|denied|initiated|passcode|authentication)\b|one.time|not (?:been )?(?:credited|debited|received|paid|sent|completed)',
    caseSensitive: false);

Map<String, dynamic>? parseFinancialAlert(String raw, DateTime now) {
  if (raw.length > 2500 || _unsafe.hasMatch(raw)) return null;
  final s = raw.trim().toLowerCase();
  bool has(String pattern) => RegExp(pattern).hasMatch(s);
  final amounts = RegExp(
          r'\b(?:pkr|rs\.?)\s*((?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d{1,2})?)(?![\d,]|\.\d)')
      .allMatches(s)
      .toList();
  if (amounts.isEmpty) return null;
  final minor = parseMinor(amounts.first[1]!);
  if (minor == null || minor == 0) return null;
  final incoming = has(r'\b(received|credited|deposited)\b');
  final outgoing = has(
      r'\b(sent|paid|debited|withdrawn|transferred|purchased|withdrawal)\b');
  if (!incoming && !outgoing) return null;
  final cash = has('withdraw'),
      transfer = has(r'transfer|\bsent\b|own account');
  final banks = [
    'EasyPaisa',
    'JazzCash',
    'HBL',
    'UBL',
    'Meezan',
    'Bank Alfalah',
    'MCB',
    'Allied Bank'
  ]
      .where((bank) =>
          RegExp('\\b${RegExp.escape(bank.toLowerCase())}\\b').hasMatch(s))
      .toList();
  final institution = banks.length == 1 ? banks.first : 'Unknown bank';
  final ref =
      RegExp(r'\b(?:txn|tid|trx|ref(?:erence)?|transaction)(?:\s*(?:id|no\.?))?\s*[:#-]?\s*((?=[a-z0-9-]*\d)[a-z0-9-]{4,64})\b')
              .firstMatch(s)?[1]
              ?.toUpperCase() ??
          '';
  final matches = {
    'Salary': 'salary|payroll',
    'Freelance Income': 'freelance',
    'Business Income': 'business income',
    'Food': 'restaurant|food|grocery',
    'Shopping': 'shopping|retail',
    'Bills': 'bill|electricity|utility',
    'Transportation': 'fuel|transport|taxi',
    'Education': 'tuition|school',
    'Healthcare': 'hospital|pharmacy',
    'Entertainment': 'cinema|movie'
  }.entries.where((e) => has(e.value)).toList();
  final category = cash
      ? 'Cash Withdrawals'
      : transfer
          ? 'Transfers'
          : matches.length == 1
              ? matches.first.key
              : 'Other';
  final type = cash || transfer
      ? 'Transfer'
      : incoming
          ? 'Income'
          : 'Expense';
  String? date = RegExp(r'\b\d{4}-\d\d-\d\d\b').firstMatch(s)?[0];
  final local = RegExp(r'\b(\d\d)[/-](\d\d)[/-](\d{4})\b').firstMatch(s);
  if (local != null) date = '${local[3]}-${local[2]}-${local[1]}';
  final when = DateTime.tryParse(date ?? '');
  if (date != null && (when == null || financeDay(when) != date)) return null;
  return {
    'id': 'sms-${_id(s)}',
    'minor': minor,
    'source': 'SMS',
    'institution': institution,
    'reference': ref,
    'type': type,
    'date': date ?? financeDay(now),
    'category': category,
    'title': '$institution · $category',
    'status': 'confirmed',
    'certain': date != null &&
        incoming != outgoing &&
        banks.length == 1 &&
        amounts.length == 1 &&
        matches.length == 1 &&
        RegExp(r'\d').hasMatch(ref) &&
        !cash &&
        !transfer &&
        !has('refund|reversal|balance only')
  };
}

List<Map<String, dynamic>> parseStatement(String text) {
  const header = 'date,account,type,amount,category,reference,status';
  if (text.length > 500000) {
    throw const FormatException('Use a CSV smaller than 500 KB.');
  }
  final rows = const CsvToListConverter(
          shouldParseNumbers: false, eol: '\n', allowInvalid: false)
      .convert(text.replaceAll('\r', '').trim());
  if (rows.length < 2 ||
      rows.length > 101 ||
      rows.first.join(',').toLowerCase() != header) {
    throw const FormatException('Use the displayed header and 1–100 rows.');
  }
  final result = <Map<String, dynamic>>[];
  for (final row in rows.skip(1)) {
    final cells = row.map((e) => e.toString().trim()).toList();
    if (cells.length != 7 || _unsafe.hasMatch(cells.take(6).join(' '))) {
      throw const FormatException('Invalid or sensitive CSV row.');
    }
    final [date, account, type, value, category, ref, status] = cells;
    if (['failed', 'pending', 'declined', 'reversed']
        .contains(status.toLowerCase())) {
      continue;
    }
    final minor = parseMinor(value), day = DateTime.tryParse(date);
    if (day == null ||
        financeDay(day) != date ||
        account.isEmpty ||
        account.length > 48 ||
        minor == null ||
        minor <= 0 ||
        !['Income', 'Expense', 'Transfer'].contains(type) ||
        !financeCategories.contains(category) ||
        (type != 'Transfer' &&
            ['Transfers', 'Cash Withdrawals'].contains(category)) ||
        status.toLowerCase() != 'confirmed' ||
        (ref.isNotEmpty && !RegExp(r'^[a-zA-Z0-9-]{4,64}$').hasMatch(ref))) {
      throw const FormatException(
          'Check dates, amounts, categories, status and references.');
    }
    result.add({
      'id': 'csv-${_id(jsonEncode(cells))}',
      'source': 'CSV',
      'minor': minor,
      'date': date,
      'institution': account,
      'type': type,
      'title': '$account · $category',
      'category': category,
      'reference': ref,
      'status': 'confirmed',
      'certain': ref.isNotEmpty
    });
  }
  return result;
}
