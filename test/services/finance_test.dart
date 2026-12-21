import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/services/finance_import.dart';
import 'package:lifesync/services/finance_service.dart';

void main() {
  final now = DateTime(2026, 12, 21);
  test('PKR preserves paisa and rejects excess precision', () {
    expect(parseMinor('10,000.05'), 1000005);
    for (final v in ['-2', '2.005', 'NaN', '1,00', '1e6']) {
      expect(parseMinor(v), isNull);
    }
  });
  test('incoming selected SMS only sends extracted fields', () {
    const sms =
        'EasyPaisa salary credited Rs. 10,000.25 on 21/12/2026 Ref: abc1234 private text';
    final row = parseFinancialAlert(sms, now)!;
    expect(row['minor'], 1000025);
    expect(row['institution'], 'EasyPaisa');
    expect(row['type'], 'Income');
    expect(row['certain'], true);
    expect(row['reference'], 'ABC1234');
    expect(row['date'], '2026-12-21');
    expect(row.toString(), isNot(contains('private text')));
    expect(parseFinancialAlert(sms, now)!['id'], row['id']);
  });
  test('outgoing, transfers and ambiguous alerts', () {
    final out = parseFinancialAlert(
        'JazzCash paid PKR 2,000 electricity bill 2026-12-20 TID 123456', now)!;
    expect(out['type'], 'Expense');
    expect(out['category'], 'Bills');
    expect(out['certain'], true);
    expect(parseFinancialAlert('HBL ATM withdrawal Rs 2000', now)!['type'],
        'Transfer');
    expect(parseFinancialAlert('HBL sent PKR 500 to JazzCash', now)!['certain'],
        false);
    expect(
        parseFinancialAlert(
            'HBL credited Rs 500 balance Rs 1000', now)!['certain'],
        false);
    for (final flag in [
      'OTP',
      'PIN',
      'password',
      'verification code',
      'pending',
      'declined',
      'failed',
      'reversed'
    ]) {
      expect(parseFinancialAlert('HBL credited PKR 1000 $flag', now), isNull);
    }
    expect(parseFinancialAlert('Your appointment is tomorrow', now), isNull);
  });
  test('CSV preview skips failed rows and keeps stable identity', () {
    const csv =
        'date,account,type,amount,category,reference,status\r\n2026-01-01,HBL,Expense,"1,234.50",Food,1234,confirmed\r\n2026-01-01,HBL,Expense,10,Bills,4444,pending';
    expect(parseStatement(csv).single['minor'], 123450);
    expect(parseStatement(csv).single['id'], parseStatement(csv).single['id']);
    expect(() => parseStatement(csv.replaceFirst('2026-01-01', '2026-02-31')),
        throwsFormatException);
  });
}
