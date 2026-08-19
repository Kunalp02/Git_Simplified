import 'package:flutter_test/flutter_test.dart';
import 'package:upi_tracker/services/payment_parser.dart';

void main() {
  test('parses debit SMS with Rs amount', () {
    final parsed = PaymentParser.parseSms(
      'Rs.250 debited from A/c **1234 on 18-08 via UPI to swiggy@upi Ref 123',
      address: 'VK-HDFCBK',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 250);
    expect(parsed.isExpense, isTrue);
  });

  test('ignores credit SMS', () {
    final parsed = PaymentParser.parseSms(
      'Rs.500 credited to your account',
      address: 'VK-HDFCBK',
    );
    expect(parsed, isNull);
  });

  test('parses INR debited format', () {
    final parsed = PaymentParser.parseSms(
      'INR 1,299.50 debited from HDFC Bank A/c paid to Amazon India',
      address: 'HDFCBK',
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
    final parsed = PaymentParser.parseSms(
      'Dear Customer, Rs.500.00 debited from account XX1234 on 18-Aug-25 towards UPI/SWIGGY/MERCHANT',
      address: 'SBIUPI',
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

  test('parses amount-before-currency bank SMS', () {
    final parsed = PaymentParser.parseSms(
      '500.00 has been debited from your account on UPI txn to merchant@paytm',
      address: 'AX-ICICI',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 500);
  });

  test('parses lenient bank sender SMS', () {
    final parsed = PaymentParser.parseSms(
      'UPI txn of Rs 75 to SWIGGY Ref 123456',
      address: 'VM-HDFCBK',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 75);
  });

  test('ignores balance inquiry SMS', () {
    final parsed = PaymentParser.parseSms(
      'Available balance in your account is Rs 12,500.00',
      address: 'HDFCBK',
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
}
