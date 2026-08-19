import 'package:flutter_test/flutter_test.dart';
import 'package:upi_tracker/services/payment_parser.dart';

void main() {
  const gpay = 'com.google.android.apps.nbu.paisa.user';
  const phonepe = 'com.phonepe.app';
  const paytm = 'net.one97.paytm';

  group('NOT expense — incoming / credit', () {
    final notExpense = <String>[
      'You received ₹1 from Kunal',
      'You got ₹50 from Priya',
      '₹1 from Kunal',
      'Rs.1 from Kunal',
      'INR 100 from friend@paytm',
      'Payment received ₹1 from Kunal',
      'Received ₹1 from Kunal Payment successful',
      'Payment successful ₹1 from Kunal',
      'Google Pay ₹1 from Kunal',
      'Money received ₹500 from Rahul',
      'Rs.500 credited to your account',
      'Rs.1 credited to your account from VPA kunal@paytm',
      'Your account is credited with Rs 100',
      'Salary credited to your account',
      'Cashback credited Rs 10',
      'Refund of Rs 79 credited',
      'Money added to your Paytm wallet',
      'Added to your account Rs 50',
      'Kunal sent you ₹1',
      'Kunal paid you ₹1',
      'Incoming UPI transfer Rs 100',
      'Transfer received Rs 200',
    ];

    for (final text in notExpense) {
      test('rejects: $text', () {
        expect(PaymentParser.isIncomingPayment(text), isTrue,
            reason: 'should be incoming');
        expect(PaymentParser.isOutgoingPayment(text), isFalse,
            reason: 'should not be outgoing');
        expect(
          PaymentParser.parseText(text, packageName: gpay),
          isNull,
          reason: 'should not parse as payment',
        );
      });
    }

    test('rejects GPay payment successful with amount only', () {
      expect(
        PaymentParser.parseText(
          'Payment successful',
          title: '₹1',
          packageName: gpay,
        ),
        isNull,
      );
    });

    test('rejects Paytm wallet credit', () {
      expect(
        PaymentParser.parseText(
          'Money added to your wallet Rs 50',
          packageName: paytm,
        ),
        isNull,
      );
    });

    test('rejects PhonePe you have received', () {
      expect(
        PaymentParser.parseText(
          'You have received Rs 1 from Kunal',
          packageName: phonepe,
        ),
        isNull,
      );
    });
  });

  group('IS expense — outgoing / debit', () {
    final expenses = <Map<String, String>>[
      {
        'text': 'Payment successful ₹1 paid to Kunal',
        'pkg': gpay,
      },
      {
        'text': 'You paid ₹120 to Swiggy',
        'pkg': gpay,
      },
      {
        'text': 'Paid Rs 50 to Merchant',
        'pkg': phonepe,
      },
      {
        'text': 'Sent ₹20 to Rahul',
        'pkg': phonepe,
      },
      {
        'text': 'Dear UPI user A/C X6001 debited by 1.00 trf to Kunal Refno 123456789012',
        'pkg': '',
      },
    ];

    for (final case_ in expenses) {
      test('accepts: ${case_['text']}', () {
        final text = case_['text']!;
        final pkg = case_['pkg']!;
        expect(PaymentParser.isOutgoingPayment(text), isTrue);
        expect(PaymentParser.isIncomingPayment(text), isFalse);

        final parsed = pkg.isEmpty
            ? PaymentParser.parseSmsAggressive(text, address: 'SBIUPI')
            : PaymentParser.parseText(text, packageName: pkg);
        expect(parsed, isNotNull);
        expect(parsed!.isExpense, isTrue);
      });
    }

    test('accepts SBI credit card bill payment', () {
      final parsed = PaymentParser.parseSmsAggressive(
        'Dear SBI Cardholder, payment of Rs. 4448.00 for your SBI Credit Card has been successfully processed. ref no : ABC123.',
        address: 'SBIUPI',
      );
      expect(parsed, isNotNull);
      expect(parsed!.isExpense, isTrue);
    });

    test('accepts BOM mandate debit', () {
      final parsed = PaymentParser.parseSmsAggressive(
        'Your account has been successfully debited with Rs 79.00 towards JioHotstar for UPI Mandate AutoPay, RRN 620334348343',
        address: 'BOMSMS',
      );
      expect(parsed, isNotNull);
      expect(parsed!.amount, 79);
    });
  });
}
