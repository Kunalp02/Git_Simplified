import 'category_detector.dart';

class ParsedSms {
  final double amount;
  final String merchant;
  final String category;
  final bool isExpense;

  const ParsedSms({
    required this.amount,
    required this.merchant,
    required this.category,
    required this.isExpense,
  });
}

class SmsParser {
  static final List<RegExp> _creditPatterns = [
    RegExp(r'credited', caseSensitive: false),
    RegExp(r'credit of', caseSensitive: false),
    RegExp(r'received', caseSensitive: false),
    RegExp(r'deposited', caseSensitive: false),
  ];

  static final List<RegExp> _debitPatterns = [
    RegExp(r'debited', caseSensitive: false),
    RegExp(r'debit of', caseSensitive: false),
    RegExp(r'paid\s+rs', caseSensitive: false),
    RegExp(r'spent\s+rs', caseSensitive: false),
    RegExp(r'purchase of', caseSensitive: false),
    RegExp(r'withdrawn', caseSensitive: false),
    RegExp(r'upi\s+txn', caseSensitive: false),
    RegExp(r'upi/'), // common in bank SMS
  ];

  static final List<RegExp> _amountPatterns = [
    RegExp(r'rs\.?\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'inr\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'₹\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
  ];

  static final List<RegExp> _merchantPatterns = [
    RegExp(r'paid to\s+([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+ref|\s+upi|\s+at|\s*$)', caseSensitive: false),
    RegExp(r'trf to\s+([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+ref|\s+upi|\s+at|\s*$)', caseSensitive: false),
    RegExp(r'to\s+([A-Za-z0-9._@-]+@[A-Za-z0-9._-]+)', caseSensitive: false),
    RegExp(r'at\s+([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+ref|\s+upi|\s*$)', caseSensitive: false),
    RegExp(r'merchant\s*:?\s*([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+ref|\s*$)', caseSensitive: false),
  ];

  static final List<RegExp> _upiIndicators = [
    RegExp(r'upi', caseSensitive: false),
    RegExp(r'vpa', caseSensitive: false),
    RegExp(r'gpay', caseSensitive: false),
    RegExp(r'phonepe', caseSensitive: false),
    RegExp(r'paytm', caseSensitive: false),
    RegExp(r'bhim', caseSensitive: false),
    RegExp(r'imps', caseSensitive: false),
    RegExp(r'neft', caseSensitive: false),
  ];

  static ParsedSms? parse(String body) {
    final normalized = body.replaceAll('\n', ' ').trim();
    if (normalized.isEmpty) {
      return null;
    }

    final isCredit = _creditPatterns.any((p) => p.hasMatch(normalized));
    final isDebit = _debitPatterns.any((p) => p.hasMatch(normalized));
    final looksLikePayment = _upiIndicators.any((p) => p.hasMatch(normalized));

    if (isCredit && !isDebit) {
      return null;
    }

    if (!isDebit && !looksLikePayment) {
      return null;
    }

    final amount = _extractAmount(normalized);
    if (amount == null || amount <= 0) {
      return null;
    }

    final merchant = _extractMerchant(normalized);
    final category = CategoryDetector.detect(merchant, normalized);

    return ParsedSms(
      amount: amount,
      merchant: merchant,
      category: category,
      isExpense: true,
    );
  }

  static double? _extractAmount(String text) {
    for (final pattern in _amountPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final raw = match.group(1)?.replaceAll(',', '') ?? '';
        final value = double.tryParse(raw);
        if (value != null && value > 0) {
          return value;
        }
      }
    }
    return null;
  }

  static String _extractMerchant(String text) {
    for (final pattern in _merchantPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final merchant = match.group(1)?.trim() ?? '';
        if (merchant.isNotEmpty && merchant.length > 2) {
          return _cleanMerchant(merchant);
        }
      }
    }

    return 'Unknown merchant';
  }

  static String _cleanMerchant(String merchant) {
    var cleaned = merchant;
    if (cleaned.length > 48) {
      cleaned = cleaned.substring(0, 48);
    }
    return cleaned;
  }
}
