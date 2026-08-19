import 'package:flutter_test/flutter_test.dart';
import 'package:upi_tracker/services/payment_parser.dart';

void main() {
  test('parses debit SMS with Rs amount', () {
    final parsed = PaymentParser.parseText(
      'Rs.250 debited from A/c **1234 on 18-08 via UPI to swiggy@upi Ref 123',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 250);
    expect(parsed.isExpense, isTrue);
  });

  test('ignores credit SMS', () {
    final parsed = PaymentParser.parseText('Rs.500 credited to your account');
    expect(parsed, isNull);
  });

  test('parses INR debited format', () {
    final parsed = PaymentParser.parseText(
      'INR 1,299.50 debited from HDFC Bank A/c paid to Amazon India',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 1299.50);
  });

  test('parses Google Pay notification', () {
    final parsed = PaymentParser.parseText(
      'You paid ₹120 to Chai Point',
      title: 'Payment successful',
      packageName: 'com.google.android.apps.nbu.paisa.user',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 120);
    expect(parsed.merchant.toLowerCase(), contains('chai'));
  });

  test('parses SBI towards UPI format', () {
    final parsed = PaymentParser.parseText(
      'Dear Customer, Rs.500.00 debited from account XX1234 on 18-Aug-25 towards UPI/SWIGGY/MERCHANT',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 500);
  });

  test('parses PhonePe paid format', () {
    final parsed = PaymentParser.parseText(
      'Paid Rs.99 to Swiggy',
      packageName: 'com.phonepe.app',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 99);
    expect(parsed.merchant.toLowerCase(), contains('swiggy'));
  });

  test('parses title-only GPay notification', () {
    final parsed = PaymentParser.parseText(
      '',
      title: 'Paid ₹250 to Amazon Pay',
      packageName: 'com.google.android.apps.nbu.paisa.user',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 250);
  });

  test('ignores OTP notifications', () {
    final parsed = PaymentParser.parseText(
      'Your OTP for transaction is 123456',
      packageName: 'com.phonepe.app',
    );
    expect(parsed, isNull);
  });
}
