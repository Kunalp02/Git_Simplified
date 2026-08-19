import 'package:flutter_test/flutter_test.dart';
import 'package:upi_tracker/services/payment_parser.dart';

void main() {
  const sbiAddress = 'SBIUPI';

  test('parses SBI Dear UPI user debited by format', () {
    final parsed = PaymentParser.parseSmsAggressive(
      'Dear UPI user A/C X6001 debited by 120.00 on date 17Aug26 trf to KWALITY GRAIN ST Refno 312670435198 If not u? call-1800111109',
      address: sbiAddress,
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 120);
    expect(parsed.merchant.toUpperCase(), contains('KWALITY'));
    expect(parsed.reference, '312670435198');
  });

  test('parses SBI trf to goibibo', () {
    final parsed = PaymentParser.parseSmsAggressive(
      'Dear UPI user A/C X6001 debited by 2611.00 on date 19Aug26 trf to goibibo Refno 213557158662',
      address: sbiAddress,
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 2611);
    expect(parsed.merchant.toLowerCase(), contains('goibibo'));
  });

  test('parses SBI trf to person', () {
    final parsed = PaymentParser.parseSmsAggressive(
      'Dear UPI user A/C X6001 debited by 20.00 on date 18Aug26 trf to Naimuddin Refno 312756389119',
      address: sbiAddress,
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 20);
    expect(parsed.merchant.toLowerCase(), contains('naimuddin'));
  });

  test('parses YES BANK prepaid debit with balance line', () {
    final parsed = PaymentParser.parseSmsAggressive(
      'INR 10 debited from your YES BANK prepaid card on BEST YPP COLLECTION ACCOUNT Bal: INR 70.0. Not you, contact 18001035485',
      address: 'YESBANK',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 10);
    expect(parsed.merchant.toUpperCase(), contains('BEST YPP'));
  });

  test('parses SBI credit card payment', () {
    final parsed = PaymentParser.parseSmsAggressive(
      'Dear SBI Cardholder, payment of Rs. 4448.00 for your SBI Credit Card has been successfully processed. ref no : DKT56FN1SL897E.',
      address: sbiAddress,
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 4448);
    expect(parsed.reference, 'DKT56FN1SL897E');
  });

  test('parses Bank of Maharashtra UPI mandate', () {
    final parsed = PaymentParser.parseSmsAggressive(
      'Your account has been successfully debited with Rs 79.00 on 22-Jul-26 towards JioHotstar for UPI Mandate AutoPay, RRN 620334348343-Bank of Maharashtra',
      address: 'BOMSMS',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 79);
    expect(parsed.merchant.toLowerCase(), contains('jiohotstar'));
    expect(parsed.reference, '620334348343');
  });

  test('parses embedded date 17Aug26', () {
    final date = PaymentParser.parseEmbeddedDate('on date 17Aug26 trf to shop');
    expect(date, isNotNull);
    expect(date!.year, 2026);
    expect(date.month, 8);
    expect(date.day, 17);
  });

  test('parses embedded date 22-Jul-26', () {
    final date = PaymentParser.parseEmbeddedDate('debited on 22-Jul-26 towards merchant');
    expect(date, isNotNull);
    expect(date!.month, 7);
    expect(date.day, 22);
  });

  test('parses without sender when Dear UPI user', () {
    final parsed = PaymentParser.parseSmsAggressive(
      'Dear UPI user A/C X6001 debited by 50.00 on date 19Aug26 trf to Shop Refno 123456789012',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 50);
  });

  test('ignores credit SMS', () {
    final parsed = PaymentParser.parseSms(
      'Rs.500 credited to your account',
      address: 'VK-HDFCBK',
    );
    expect(parsed, isNull);
  });

  test('ignores OTP notifications', () {
    final parsed = PaymentParser.parseText(
      'Your OTP for transaction is 123456',
      packageName: 'com.phonepe.app',
    );
    expect(parsed, isNull);
  });

  test('ignores GPay you received P2P payment', () {
    const gpay = 'com.google.android.apps.nbu.paisa.user';
    final parsed = PaymentParser.parseText(
      'You received ₹1 from Kunal',
      packageName: gpay,
    );
    expect(parsed, isNull);
  });

  test('ignores received amount with payment successful combo on receiver', () {
    const gpay = 'com.google.android.apps.nbu.paisa.user';
    final parsed = PaymentParser.parseText(
      'Received ₹1 from Kunal Payment successful',
      title: 'Google Pay',
      packageName: gpay,
    );
    expect(parsed, isNull);
  });

  test('ignores bank SMS credited from person', () {
    final parsed = PaymentParser.parseSmsAggressive(
      'Rs.1 credited to your account from VPA kunal@paytm on 19-Aug-26',
      address: 'VK-SBIUPI-S',
    );
    expect(parsed, isNull);
  });

  test('parses GPay paid to person as expense', () {
    const gpay = 'com.google.android.apps.nbu.paisa.user';
    final parsed = PaymentParser.parseText(
      'Payment successful ₹1 paid to Kunal',
      packageName: gpay,
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 1);
    expect(parsed.isExpense, isTrue);
  });

  test('ignores GPay bare amount from person without received keyword', () {
    const gpay = 'com.google.android.apps.nbu.paisa.user';
    final parsed = PaymentParser.parseText(
      '₹1 from Kunal',
      title: 'Google Pay',
      packageName: gpay,
    );
    expect(parsed, isNull);
  });

  test('ignores PhonePe received from person', () {
    const phonepe = 'com.phonepe.app';
    final parsed = PaymentParser.parseText(
      'Rs.1 from Kunal',
      packageName: phonepe,
    );
    expect(parsed, isNull);
  });

  test('isOutgoingPayment required for expense parse', () {
    expect(PaymentParser.isOutgoingPayment('Payment successful ₹1 paid to Kunal'), isTrue);
    expect(PaymentParser.isOutgoingPayment('₹1 from Kunal'), isFalse);
    expect(PaymentParser.isOutgoingPayment('You received ₹1 from Kunal'), isFalse);
  });
}
