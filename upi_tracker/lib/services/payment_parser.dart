import 'category_detector.dart';

class ParsedPayment {
  final double amount;
  final String merchant;
  final String category;
  final bool isExpense;

  const ParsedPayment({
    required this.amount,
    required this.merchant,
    required this.category,
    required this.isExpense,
  });
}

class PaymentParser {
  static final List<RegExp> _creditPatterns = [
    RegExp(r'credited', caseSensitive: false),
    RegExp(r'credit of', caseSensitive: false),
    RegExp(r'received from', caseSensitive: false),
    RegExp(r'deposited', caseSensitive: false),
    RegExp(r'money received', caseSensitive: false),
  ];

  static final List<RegExp> _skipPatterns = [
    RegExp(r'\botp\b', caseSensitive: false),
    RegExp(r'one[\s-]?time password', caseSensitive: false),
    RegExp(r'verification code', caseSensitive: false),
    RegExp(r'promotional', caseSensitive: false),
    RegExp(r'offer for you', caseSensitive: false),
    RegExp(r'cashback credited', caseSensitive: false),
    RegExp(r'reward', caseSensitive: false),
  ];

  static final List<RegExp> _debitPatterns = [
    RegExp(r'debited', caseSensitive: false),
    RegExp(r'debit of', caseSensitive: false),
    RegExp(r'paid\s+rs', caseSensitive: false),
    RegExp(r'you paid', caseSensitive: false),
    RegExp(r'paid\s+₹', caseSensitive: false),
    RegExp(r'spent\s+rs', caseSensitive: false),
    RegExp(r'purchase of', caseSensitive: false),
    RegExp(r'withdrawn', caseSensitive: false),
    RegExp(r'upi\s+txn', caseSensitive: false),
    RegExp(r'upi/'),
    RegExp(r'sent\s+₹', caseSensitive: false),
    RegExp(r'sent\s+rs', caseSensitive: false),
    RegExp(r'transferred\s+₹', caseSensitive: false),
    RegExp(r'payment successful', caseSensitive: false),
    RegExp(r'payment of', caseSensitive: false),
  ];

  static final List<RegExp> _amountPatterns = [
    RegExp(r'₹\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'rs\.?\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'inr\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
  ];

  static final List<RegExp> _merchantPatterns = [
    RegExp(
      r'(?:paid|sent|transferred)\s+(?:₹|rs\.?|inr)\s*[\d,.]+\s+(?:to|for)\s+([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+using|\s+ref|\s+upi|\s+at|\s*$)',
      caseSensitive: false,
    ),
    RegExp(r'paid to\s+([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+ref|\s+upi|\s+at|\s*$)', caseSensitive: false),
    RegExp(r'trf to\s+([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+ref|\s+upi|\s+at|\s*$)', caseSensitive: false),
    RegExp(r'to\s+([A-Za-z0-9._@-]+@[A-Za-z0-9._-]+)', caseSensitive: false),
    RegExp(r'at\s+([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+ref|\s+upi|\s*$)', caseSensitive: false),
    RegExp(r'merchant\s*:?\s*([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+ref|\s*$)', caseSensitive: false),
    RegExp(r'from\s+([A-Za-z0-9 .&@-]{3,48})\s+to', caseSensitive: false),
  ];

  static final List<RegExp> _upiIndicators = [
    RegExp(r'upi', caseSensitive: false),
    RegExp(r'vpa', caseSensitive: false),
    RegExp(r'gpay', caseSensitive: false),
    RegExp(r'google pay', caseSensitive: false),
    RegExp(r'phonepe', caseSensitive: false),
    RegExp(r'paytm', caseSensitive: false),
    RegExp(r'bhim', caseSensitive: false),
    RegExp(r'imps', caseSensitive: false),
    RegExp(r'neft', caseSensitive: false),
    RegExp(r'paid', caseSensitive: false),
    RegExp(r'payment', caseSensitive: false),
  ];

  static const Set<String> _paymentPackages = {
    'com.google.android.apps.nbu.paisa.user',
    'com.phonepe.app',
    'net.one97.paytm',
    'in.org.npci.upiapp',
    'com.amazon.mShop.android.shopping',
    'com.whatsapp',
    'com.dreamplug.androidapp',
    'com.csam.icici.bank.imobile',
    'com.snapwork.hdfc',
    'com.sbi.SBIFreedomPlus',
    'com.axis.mobile',
    'com.idfcfirstbank.mobile',
    'com.kotak811',
    'com.yesbank.mobile',
  };

  static ParsedPayment? parseText(String body, {String? title, String? packageName}) {
    final combined = _normalize('${title ?? ''} ${body}');
    if (combined.isEmpty) {
      return null;
    }

    if (_skipPatterns.any((p) => p.hasMatch(combined))) {
      return null;
    }

    final fromPaymentApp = packageName != null && _isPaymentRelatedPackage(packageName);
    final isCredit = _creditPatterns.any((p) => p.hasMatch(combined));
    final isDebit = _debitPatterns.any((p) => p.hasMatch(combined));
    final looksLikePayment = _upiIndicators.any((p) => p.hasMatch(combined));

    if (isCredit && !isDebit) {
      return null;
    }

    if (!isDebit && !looksLikePayment) {
      if (!fromPaymentApp) {
        return null;
      }
    }

    final amount = _extractAmount(combined);
    if (amount == null || amount <= 0) {
      return null;
    }

    final merchant = _extractMerchant(combined, title: title);
    final category = CategoryDetector.detect(merchant, combined);

    return ParsedPayment(
      amount: amount,
      merchant: merchant,
      category: category,
      isExpense: true,
    );
  }

  static bool isPaymentPackage(String packageName) {
    return _isPaymentRelatedPackage(packageName);
  }

  static bool _isPaymentRelatedPackage(String packageName) {
    if (_paymentPackages.contains(packageName)) {
      return true;
    }
    final lower = packageName.toLowerCase();
    return lower.contains('bank') ||
        lower.contains('paytm') ||
        lower.contains('phonepe') ||
        lower.contains('paisa') ||
        lower.contains('upi');
  }

  static String _normalize(String text) {
    return text.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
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

  static String _extractMerchant(String text, {String? title}) {
    for (final pattern in _merchantPatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final merchant = match.group(1)?.trim() ?? '';
        if (merchant.isNotEmpty && merchant.length > 2) {
          return _cleanMerchant(merchant);
        }
      }
    }

    if (title != null && title.trim().isNotEmpty) {
      final cleanedTitle = title.trim();
      if (!_looksLikeAmountOnly(cleanedTitle)) {
        return _cleanMerchant(cleanedTitle);
      }
    }

    return 'Unknown merchant';
  }

  static bool _looksLikeAmountOnly(String text) {
    return RegExp(r'^₹?\s*[\d,.]+\s*$').hasMatch(text);
  }

  static String _cleanMerchant(String merchant) {
    var cleaned = merchant;
    if (cleaned.length > 48) {
      cleaned = cleaned.substring(0, 48);
    }
    return cleaned;
  }
}
