import 'package:intl/intl.dart';

/// Calendar month window: 1st 00:00:00 through last moment of the month.
class MonthRange {
  final DateTime start;
  final DateTime endExclusive;

  const MonthRange({required this.start, required this.endExclusive});

  factory MonthRange.forDate(DateTime date) {
    final start = DateTime(date.year, date.month, 1);
    final endExclusive = DateTime(date.year, date.month + 1, 1);
    return MonthRange(start: start, endExclusive: endExclusive);
  }

  factory MonthRange.current() => MonthRange.forDate(DateTime.now());

  bool contains(DateTime date) {
    final ms = date.millisecondsSinceEpoch;
    return ms >= start.millisecondsSinceEpoch && ms < endExclusive.millisecondsSinceEpoch;
  }

  String get label => DateFormat('MMMM yyyy').format(start);
}
