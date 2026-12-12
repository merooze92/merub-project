import 'package:intl/intl.dart';

final NumberFormat _rupeeFormat = NumberFormat.currency(
  name: 'PKR',
  symbol: 'Rs ',
  decimalDigits: 2,
);

String formatRupees(num amount) => _rupeeFormat.format(amount);
