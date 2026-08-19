import 'package:flutter_test/flutter_test.dart';
import 'package:upi_tracker/models/transaction.dart';
import 'package:upi_tracker/utils/payment_dedupe.dart';

void main() {
  Transaction txn({
    required double amount,
    required String merchant,
    required DateTime date,
    String? reference,
    String source = 'sms',
    String detailText = '',
    String rawSms = '',
  }) {
    return Transaction(
      amount: amount,
      merchant: merchant,
      category: 'other',
      rawSms: rawSms,
      detailText: detailText,
      reference: reference,
      smsDate: date,
      createdAt: date,
      source: source,
      isExpense: true,
    );
  }

  test('matches duplicate rows by shared reference', () {
    final left = txn(
      amount: 120,
      merchant: 'JioHotstar',
      date: DateTime(2026, 8, 17, 10, 0),
      reference: 'RRN123456',
      source: 'sms',
    );
    final right = txn(
      amount: 120,
      merchant: 'Jio',
      date: DateTime(2026, 8, 19, 10, 5),
      reference: 'RRN123456',
      source: 'notification',
    );

    expect(PaymentDedupe.areDuplicates(left, right), isTrue);
  });

  test('matches sms and notification with reference only in sms body', () {
    final left = txn(
      amount: 250,
      merchant: 'Swiggy',
      date: DateTime(2026, 8, 18, 12, 0),
      reference: 'UTR998877',
      detailText: 'Paid Rs 250 to Swiggy ref UTR998877',
      source: 'sms',
    );
    final right = txn(
      amount: 250,
      merchant: 'Swiggy',
      date: DateTime(2026, 8, 18, 12, 2),
      detailText: 'Payment successful to Swiggy',
      source: 'notification',
    );

    expect(PaymentDedupe.areDuplicates(left, right), isTrue);
  });

  test('does not merge different payments with same amount and merchant days apart', () {
    final left = txn(
      amount: 200,
      merchant: 'Starbucks',
      date: DateTime(2026, 8, 1, 9, 0),
      source: 'sms',
    );
    final right = txn(
      amount: 200,
      merchant: 'Starbucks',
      date: DateTime(2026, 8, 10, 9, 0),
      source: 'sms',
    );

    expect(PaymentDedupe.areDuplicates(left, right), isFalse);
  });

  test('sms dedupe key is stable without date', () {
    final key = PaymentDedupe.smsDedupeKey(
      address: 'VK-SBIUPI-S',
      body: 'Dear UPI user debited by 120.00 trf to MERCHANT Refno ABC123',
      reference: 'ABC123',
    );

    expect(key, 'sms:ref:ABC123');
  });

  test('body key blocks same sms when reference key differs', () {
    final refKey = PaymentDedupe.smsDedupeKey(
      address: 'VK-SBIUPI-S',
      body: 'Dear UPI user debited by 120.00 trf to MERCHANT Refno ABC123',
      reference: 'ABC123',
    );
    final bodyKey = PaymentDedupe.smsBodyDedupeKey(
      address: 'VK-SBIUPI-S',
      body: 'Dear UPI user debited by 120.00 trf to MERCHANT Refno ABC123',
    );

    expect(refKey, isNot(bodyKey));
    expect(bodyKey.startsWith('sms:VK-SBIUPI-S:'), isTrue);
  });

  test('matches duplicate sms rows with identical body text', () {
    final body = 'Dear UPI user debited by 120.00 trf to MERCHANT Refno ABC123';
    final left = txn(
      amount: 120,
      merchant: 'MERCHANT',
      date: DateTime(2026, 8, 1, 10, 0),
      source: 'sms',
      detailText: body,
    );
    final right = txn(
      amount: 120,
      merchant: 'MERCHANT',
      date: DateTime(2026, 8, 17, 10, 0),
      reference: 'ABC123',
      source: 'sms',
      detailText: body,
    );

    expect(PaymentDedupe.areDuplicates(left, right), isTrue);
  });
}
