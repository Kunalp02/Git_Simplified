import '../models/transaction.dart';
import '../utils/month_range.dart';
import 'database_service.dart';
import 'payment_parser.dart';

class TransactionImporter {
  TransactionImporter._();
  static final TransactionImporter instance = TransactionImporter._();

  final DatabaseService _db = DatabaseService.instance;

  Future<bool> import({
    required ParsedPayment parsed,
    required String dedupeKey,
    required DateTime eventDate,
    required String source,
    required String detailText,
    MonthRange? month,
  }) async {
    final range = month ?? MonthRange.current();
    if (!range.contains(eventDate)) {
      return false;
    }

    if (await _db.existsByDedupeKey(dedupeKey)) {
      return false;
    }

    if (await _db.existsPaymentDuplicate(
      parsed.amount,
      eventDate,
      importingSource: source,
      merchant: parsed.merchant,
    )) {
      return false;
    }

    final now = DateTime.now();
    final transaction = Transaction(
      amount: parsed.amount,
      merchant: parsed.merchant,
      category: parsed.category,
      rawSms: dedupeKey,
      detailText: detailText.trim(),
      reference: parsed.reference,
      smsDate: eventDate,
      createdAt: now,
      source: source,
      isExpense: parsed.isExpense,
    );

    final id = await _db.insertTransaction(transaction);
    return id > 0;
  }
}
