import 'package:intl/intl.dart';

final _currency = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

String formatCurrency(double amount) => _currency.format(amount);

String formatDate(DateTime date) => DateFormat('dd MMM yyyy, hh:mm a').format(date);

String formatDay(DateTime date) => DateFormat('dd MMM').format(date);
