import 'package:flutter_test/flutter_test.dart';
import 'package:upi_tracker/services/sms_parser.dart';

void main() {
  test('parses debit SMS with Rs amount', () {
    final parsed = SmsParser.parse(
      'Rs.250 debited from A/c **1234 on 18-08 via UPI to swiggy@upi Ref 123',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 250);
    expect(parsed.isExpense, isTrue);
  });

  test('ignores credit SMS', () {
    final parsed = SmsParser.parse('Rs.500 credited to your account');
    expect(parsed, isNull);
  });

  test('parses INR debited format', () {
    final parsed = SmsParser.parse(
      'INR 1,299.50 debited from HDFC Bank A/c paid to Amazon India',
    );
    expect(parsed, isNotNull);
    expect(parsed!.amount, 1299.50);
  });
}
