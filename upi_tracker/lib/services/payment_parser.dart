import 'category_detector.dart';

class ParsedPayment {
  final double amount;
  final String merchant;
  final String category;
  final String? reference;
  final bool isExpense;

  const ParsedPayment({
    required this.amount,
    required this.merchant,
    required this.category,
    this.reference,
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
    RegExp(r'cashback credited', caseSensitive: false),
    RegExp(r'refund (?:of|received|credited)', caseSensitive: false),
    RegExp(r'reversal of', caseSensitive: false),
    RegExp(r'salary (?:credited|received)', caseSensitive: false),
    RegExp(r'interest (?:credited|paid)', caseSensitive: false),
    RegExp(r'upi\s+credit', caseSensitive: false),
  ];

  /// Money coming IN — must not count as spending (e.g. P2P receive on both phones).
  static final List<RegExp> _incomingPatterns = [
    RegExp(r'you\s+received', caseSensitive: false),
    RegExp(r'you\s+got', caseSensitive: false),
    RegExp(r'you\s+have\s+received', caseSensitive: false),
    RegExp(r'received\s+(?:a\s+)?payment', caseSensitive: false),
    RegExp(r'received\s+(?:₹|rs\.?|inr)', caseSensitive: false),
    RegExp(r'received\s+[\d,.]+\s+from', caseSensitive: false),
    RegExp(r'payment\s+received', caseSensitive: false),
    RegExp(r'got\s+(?:₹|rs\.?|inr)', caseSensitive: false),
    RegExp(r'money\s+added', caseSensitive: false),
    RegExp(r'added\s+to\s+your', caseSensitive: false),
    RegExp(r'added\s+to\s+(?:a/c|account|wallet)', caseSensitive: false),
    RegExp(r'wallet\s+(?:is\s+)?credited', caseSensitive: false),
    RegExp(r'credited\s+to', caseSensitive: false),
    RegExp(r'credited\s+in', caseSensitive: false),
    RegExp(r'credited\s+from', caseSensitive: false),
    RegExp(r'credited\s+by', caseSensitive: false),
    RegExp(r'has been credited', caseSensitive: false),
    RegExp(r'was credited', caseSensitive: false),
    RegExp(r'is credited', caseSensitive: false),
    RegExp(r'incoming\s+(?:upi|transfer|payment|txn)', caseSensitive: false),
    RegExp(r'transfer\s+received', caseSensitive: false),
    RegExp(r'sent\s+you', caseSensitive: false),
    RegExp(r'paid\s+you', caseSensitive: false),
    RegExp(r'from\s+vpa', caseSensitive: false),
    RegExp(r'from\s+[A-Za-z0-9._@-]+@', caseSensitive: false),
  ];

  /// Amount-from-person without paid-to (common GPay/PhonePe receive text).
  static final RegExp _amountFromPersonPattern = RegExp(
    r'(?:₹|rs\.?|inr)\s*[\d,.]+\s+from\s+[A-Za-z]',
    caseSensitive: false,
  );

  static final RegExp _paidToSignals = RegExp(
    r'paid\s+to|trf\s+to|transfer\s+to|towards\s+|debited|sent\s+₹|sent\s+rs|transferred\s+₹',
    caseSensitive: false,
  );

  static final RegExp _strongOutgoingPattern = RegExp(
    r'debited|deducted|withdrawn|you\s+paid|paid\s+to|paid\s+rs|paid\s+₹|'
    r'trf\s+to|transfer\s+to|towards\s+|purchase\s+of|have\s+spent|spent\s+rs|'
    r'sent\s+₹|sent\s+rs|transferred\s+₹|autopay|auto\s*pay|mandate|charged|purchased|'
    r'dear\s+upi\s+user|used\s+for',
    caseSensitive: false,
  );

  static final RegExp _weakOutgoingPattern = RegExp(
    r'payment\s+successful|paid\s+successfully|payment\s+of|successfully\s+processed|'
    r'txn\s+of|transaction\s+of|upi\s+txn|upi/',
    caseSensitive: false,
  );

  /// Clear money going OUT — payer side of P2P / merchant pay.
  static final List<RegExp> _outgoingPatterns = [
    RegExp(r'debited', caseSensitive: false),
    RegExp(r'you\s+paid', caseSensitive: false),
    RegExp(r'paid\s+to', caseSensitive: false),
    RegExp(r'paid\s+rs', caseSensitive: false),
    RegExp(r'paid\s+₹', caseSensitive: false),
    RegExp(r'trf\s+to', caseSensitive: false),
    RegExp(r'transfer\s+to', caseSensitive: false),
    RegExp(r'sent\s+₹', caseSensitive: false),
    RegExp(r'sent\s+rs', caseSensitive: false),
    RegExp(r'transferred\s+₹', caseSensitive: false),
    RegExp(r'towards\s+', caseSensitive: false),
    RegExp(r'deducted', caseSensitive: false),
    RegExp(r'withdrawn', caseSensitive: false),
    RegExp(r'purchase of', caseSensitive: false),
    RegExp(r'have spent', caseSensitive: false),
    RegExp(r'spent\s+rs', caseSensitive: false),
  ];

  /// Incoming payment (credit / receive) — never treat as expense.
  static bool isIncomingPayment(String text) {
    final normalized = _normalize(text);
    if (normalized.isEmpty) {
      return false;
    }

    if (_amountFromPersonPattern.hasMatch(normalized)) {
      if (!_paidToSignals.hasMatch(normalized)) {
        return true;
      }
    }

    final hasIncomingSignal =
        _incomingPatterns.any((p) => p.hasMatch(normalized)) ||
        _creditPatterns.any((p) => p.hasMatch(normalized));

    if (!hasIncomingSignal) {
      return false;
    }

    return !_hasOutgoingSignal(normalized);
  }

  /// Money going OUT — required before we record an expense.
  static bool isOutgoingPayment(String text) {
    final normalized = _normalize(text);
    if (normalized.isEmpty) {
      return false;
    }

    if (isIncomingPayment(normalized)) {
      return false;
    }

    return _hasOutgoingSignal(normalized);
  }

  static bool _hasOutgoingSignal(String normalized) {
    if (_outgoingPatterns.any((p) => p.hasMatch(normalized))) {
      return true;
    }

    if (_strongOutgoingPattern.hasMatch(normalized)) {
      return true;
    }

    if (RegExp(r'payment\s+of', caseSensitive: false).hasMatch(normalized) &&
        RegExp(r'credit\s+card|for your|successfully\s+processed', caseSensitive: false)
            .hasMatch(normalized)) {
      return true;
    }

    if (_weakOutgoingPattern.hasMatch(normalized) && _paidToSignals.hasMatch(normalized)) {
      return true;
    }

    return _debitPatterns.any((p) => p.hasMatch(normalized)) &&
        _strongOutgoingPattern.hasMatch(normalized);
  }

  static bool _shouldSkip(String text) {
    final hardSkip = [
      RegExp(r'\botp\b', caseSensitive: false),
      RegExp(r'one[\s-]?time password', caseSensitive: false),
      RegExp(r'verification code', caseSensitive: false),
      RegExp(r'promotional', caseSensitive: false),
      RegExp(r'offer for you', caseSensitive: false),
      RegExp(r'reward points', caseSensitive: false),
      RegExp(r'reward coupon', caseSensitive: false),
      RegExp(r'win\s+\d', caseSensitive: false),
      RegExp(r'statement', caseSensitive: false),
      RegExp(r'emi due', caseSensitive: false),
    ];

    if (hardSkip.any((p) => p.hasMatch(text))) {
      return true;
    }

    final isDebit = _debitPatterns.any((p) => p.hasMatch(text));
    if (isDebit) {
      return false;
    }

    final balanceOnlySkip = [
      RegExp(r'availab(?:le|ility)\s+bal', caseSensitive: false),
      RegExp(r'account balance', caseSensitive: false),
      RegExp(r'bal(?:ance)?\s*(?:is|:)\s*(?:rs|inr)', caseSensitive: false),
      RegExp(r'loan', caseSensitive: false),
    ];
    return balanceOnlySkip.any((p) => p.hasMatch(text));
  }

  static final List<RegExp> _debitPatterns = [
    RegExp(r'debited', caseSensitive: false),
    RegExp(r'debited by', caseSensitive: false),
    RegExp(r'debited with', caseSensitive: false),
    RegExp(r'debit of', caseSensitive: false),
    RegExp(r'has been debited', caseSensitive: false),
    RegExp(r'is debited', caseSensitive: false),
    RegExp(r'was debited', caseSensitive: false),
    RegExp(r'successfully debited', caseSensitive: false),
    RegExp(r'deducted', caseSensitive: false),
    RegExp(r'paid\s+rs', caseSensitive: false),
    RegExp(r'you paid', caseSensitive: false),
    RegExp(r'paid\s+₹', caseSensitive: false),
    RegExp(r'spent\s+rs', caseSensitive: false),
    RegExp(r'have spent', caseSensitive: false),
    RegExp(r'purchase of', caseSensitive: false),
    RegExp(r'withdrawn', caseSensitive: false),
    RegExp(r'upi\s+txn', caseSensitive: false),
    RegExp(r'upi/', caseSensitive: false),
    RegExp(r'upi ref', caseSensitive: false),
    RegExp(r'upi-/', caseSensitive: false),
    RegExp(r'dear upi user', caseSensitive: false),
    RegExp(r'sent\s+₹', caseSensitive: false),
    RegExp(r'sent\s+rs', caseSensitive: false),
    RegExp(r'transferred\s+₹', caseSensitive: false),
    RegExp(r'payment successful', caseSensitive: false),
    RegExp(r'payment of', caseSensitive: false),
    RegExp(r'successfully processed', caseSensitive: false),
    RegExp(r'towards', caseSensitive: false),
    RegExp(r'trf to', caseSensitive: false),
    RegExp(r'transfer to', caseSensitive: false),
    RegExp(r'txn of', caseSensitive: false),
    RegExp(r'transaction of', caseSensitive: false),
    RegExp(r'paid successfully', caseSensitive: false),
    RegExp(r'paid to', caseSensitive: false),
    RegExp(r'paid rs', caseSensitive: false),
    RegExp(r'used for', caseSensitive: false),
    RegExp(r'charged', caseSensitive: false),
    RegExp(r'purchased', caseSensitive: false),
    RegExp(r'autopay', caseSensitive: false),
    RegExp(r'auto\s*pay', caseSensitive: false),
    RegExp(r'mandate', caseSensitive: false),
  ];

  static final List<RegExp> _amountPatterns = [
    RegExp(r'debited by\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'debited with\s+(?:rs\.?|inr)\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'₹\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'rs\.?\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'inr\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'amount\s*:?\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'([\d,]+(?:\.\d{1,2})?)\s*(?:rs\.?|inr|₹)', caseSensitive: false),
    RegExp(r'for\s+rs\.?\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'debited\s+(?:for\s+)?(?:inr|rs\.?)\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false),
    RegExp(r'(?:inr|rs\.?)\s*([\d,]+(?:\.\d{1,2})?)\s+(?:has been|is|was)\s+debited', caseSensitive: false),
    RegExp(r'([\d,]+(?:\.\d{1,2})?)\s+(?:has been|is|was)\s+debited', caseSensitive: false),
  ];

  static final List<RegExp> _merchantPatterns = [
    RegExp(
      r'(?:paid|sent|transferred)\s+(?:₹|rs\.?|inr)\s*[\d,.]+\s+(?:to|for)\s+([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+using|\s+ref|\s+upi|\s+at|\s*$)',
      caseSensitive: false,
    ),
    RegExp(r'paid to\s+([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+ref|\s+upi|\s+at|\s*$)', caseSensitive: false),
    RegExp(r'trf to\s+([A-Za-z0-9 .&@-]+?)(?:\s+Refno|\s+Ref|\s+If|\s+on|\s+via|\s*$)', caseSensitive: false),
    RegExp(r'towards\s+([A-Za-z0-9 .&/@-]+?)(?:\s+for|\s+on|\s+via|\s+ref|\s+upi|\s+at|\s*,|\s*$)', caseSensitive: false),
    RegExp(
      r'card on\s+([A-Za-z0-9 .&@-]+?)(?:\s+Bal|\s+Not|\s+Ref|\s*$)',
      caseSensitive: false,
    ),
    RegExp(
      r'(?:debited from|on)\s+([A-Za-z0-9 .&@-]+?)(?:\s+Bal|\s+Not|\s+Ref|\s+on|\s*$)',
      caseSensitive: false,
    ),
    RegExp(r'for your\s+([A-Za-z0-9 .&@-]+?)(?:\s+has|\s+on|\s+ref|\s*$)', caseSensitive: false),
    RegExp(r'to\s+([A-Za-z0-9._@-]+@[A-Za-z0-9._-]+)', caseSensitive: false),
    RegExp(r'at\s+([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+ref|\s+upi|\s*$)', caseSensitive: false),
    RegExp(r'merchant\s*:?\s*([A-Za-z0-9 .&@-]+?)(?:\s+on|\s+via|\s+ref|\s*$)', caseSensitive: false),
    RegExp(r'from\s+([A-Za-z0-9 .&@-]{3,48})\s+to\s+([A-Za-z0-9 .&@-]+)', caseSensitive: false),
    RegExp(r'(?:^|\s)to\s+([A-Za-z][A-Za-z0-9 .&@-]{2,48})(?:\s+on|\s+via|\s+ref|\s+upi|\s+at|\s*$)', caseSensitive: false),
    RegExp(r'upi[/-]([A-Za-z0-9 .&/@-]+?)(?:\s+on|\s+ref|\s+upi|\s+at|\s*$)', caseSensitive: false),
    RegExp(r'vpa\s+([A-Za-z0-9._@-]+@[A-Za-z0-9._-]+)', caseSensitive: false),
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
    RegExp(r'debited', caseSensitive: false),
    RegExp(r'spent', caseSensitive: false),
    RegExp(r'txn', caseSensitive: false),
    RegExp(r'trf', caseSensitive: false),
    RegExp(r'transfer', caseSensitive: false),
  ];

  static final List<RegExp> _bankSenderPatterns = [
    RegExp(r'hdfc', caseSensitive: false),
    RegExp(r'sbi', caseSensitive: false),
    RegExp(r'icici', caseSensitive: false),
    RegExp(r'axis', caseSensitive: false),
    RegExp(r'kotak', caseSensitive: false),
    RegExp(r'yes', caseSensitive: false),
    RegExp(r'idfc', caseSensitive: false),
    RegExp(r'bank', caseSensitive: false),
    RegExp(r'paytm', caseSensitive: false),
    RegExp(r'phonepe', caseSensitive: false),
    RegExp(r'^vk-', caseSensitive: false),
    RegExp(r'^vm-', caseSensitive: false),
    RegExp(r'^ax-', caseSensitive: false),
    RegExp(r'^jd-', caseSensitive: false),
    RegExp(r'^bp-', caseSensitive: false),
    RegExp(r'maharashtra', caseSensitive: false),
    RegExp(r'bom', caseSensitive: false),
    RegExp(r'upi', caseSensitive: false),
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
    'com.mobikwik_new',
    'com.freecharge.android',
    'com.myairtelapp',
    'com.jio.myjio',
    'com.olacabs.customer',
    'com.ubercab',
    'com.swiggy.android',
    'in.amazon.mShop.android.shopping',
  };

  /// Aggressive parse for bank SMS — used during monthly inbox scan.
  static ParsedPayment? parseSmsAggressive(String body, {String? address}) {
    final parsed = parseSms(body, address: address);
    if (parsed != null) {
      return parsed;
    }

    if (!isPaymentSender(address)) {
      return null;
    }

    final normalized = _normalize(body);
    if (normalized.isEmpty || _shouldSkip(normalized)) {
      return null;
    }

    if (_isCreditOnly(normalized)) {
      return null;
    }

    if (isIncomingPayment(normalized)) {
      return null;
    }

    final amount = _extractAmount(normalized);
    if (amount == null || amount <= 0) {
      return null;
    }

    final hasPaymentSignal =
        _debitPatterns.any((p) => p.hasMatch(normalized)) ||
        _upiIndicators.any((p) => p.hasMatch(normalized));

    if (!hasPaymentSignal) {
      return null;
    }

    if (!isOutgoingPayment(normalized)) {
      return null;
    }

    final merchant = _extractMerchant(normalized);
    return ParsedPayment(
      amount: amount,
      merchant: merchant,
      category: CategoryDetector.detect(merchant, normalized),
      reference: _extractReference(normalized),
      isExpense: true,
    );
  }

  static bool _isCreditOnly(String text) {
    return isIncomingPayment(text);
  }

  static final List<RegExp> _referencePatterns = [
    RegExp(r'refno\s*([A-Za-z0-9]+)', caseSensitive: false),
    RegExp(r'ref\s*no\s*:\s*([A-Za-z0-9]+)', caseSensitive: false),
    RegExp(r'rrn\s+([0-9]+)', caseSensitive: false),
    RegExp(r'(?:ref(?:erence)?|txn(?:\s*id)?|upi\s*ref)\s*(?:no\.?|:)?\s*([A-Za-z0-9/-]+)', caseSensitive: false),
    RegExp(r'(?:imps|neft|utr)\s*(?:ref(?:erence)?|no\.?|:)?\s*([A-Za-z0-9]+)', caseSensitive: false),
  ];

  static String? _extractReference(String text) {
    for (final pattern in _referencePatterns) {
      final match = pattern.firstMatch(text);
      if (match != null) {
        final ref = match.group(1)?.trim();
        if (ref != null && ref.length >= 4) {
          return ref.length > 32 ? ref.substring(0, 32) : ref;
        }
      }
    }
    return null;
  }

  /// Parse bank / UPI SMS — never mixes sender address into payment text.
  static ParsedPayment? parseSms(String body, {String? address}) {
    final normalizedBody = _normalize(body);
    if (normalizedBody.isEmpty) {
      return null;
    }

    final strict = _parsePaymentText(normalizedBody, title: null, packageName: null);
    if (strict != null) {
      return strict;
    }

    if (!isPaymentSender(address) && !_looksLikeBankPaymentSms(normalizedBody)) {
      return null;
    }

    return _parseLenientPayment(normalizedBody);
  }

  static bool _looksLikeBankPaymentSms(String text) {
    return RegExp(
      r'dear upi user|dear sbi cardholder|successfully debited with|trf to',
      caseSensitive: false,
    ).hasMatch(text);
  }

  /// Parse payment date embedded in SMS body (e.g. 17Aug26, 22-Jul-26).
  static DateTime? parseEmbeddedDate(String body) {
    final normalized = _normalize(body);

    final onDate = RegExp(
      r'on date (\d{2})([A-Za-z]{3})(\d{2})',
      caseSensitive: false,
    ).firstMatch(normalized);
    if (onDate != null) {
      return _parseDayMonthYear(onDate.group(1)!, onDate.group(2)!, onDate.group(3)!);
    }

    final onDashed = RegExp(
      r'on (\d{2})-([A-Za-z]{3})-(\d{2})',
      caseSensitive: false,
    ).firstMatch(normalized);
    if (onDashed != null) {
      return _parseDayMonthYear(onDashed.group(1)!, onDashed.group(2)!, onDashed.group(3)!);
    }

    return null;
  }

  static DateTime? _parseDayMonthYear(String dayStr, String monthStr, String yearStr) {
    const monthMap = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
      'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    final monthKey = monthStr.toLowerCase().substring(0, 3);
    final month = monthMap[monthKey];
    final day = int.tryParse(dayStr);
    final yearPart = int.tryParse(yearStr);
    if (month == null || day == null || yearPart == null) {
      return null;
    }
    final year = yearPart < 100 ? 2000 + yearPart : yearPart;
    return DateTime(year, month, day);
  }

  static ParsedPayment? parseText(String body, {String? title, String? packageName}) {
    final combined = _normalize('${title ?? ''} ${body}');
    if (combined.isEmpty) {
      return null;
    }

    return _parsePaymentText(combined, title: title, packageName: packageName);
  }

  static ParsedPayment? _parsePaymentText(
    String combined, {
    String? title,
    String? packageName,
  }) {
    if (_shouldSkip(combined)) {
      return null;
    }

    if (isIncomingPayment(combined)) {
      return null;
    }

    if (!isOutgoingPayment(combined)) {
      return null;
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
      reference: _extractReference(combined),
      isExpense: true,
    );
  }

  static ParsedPayment? _parseLenientPayment(String body) {
    if (_shouldSkip(body)) {
      return null;
    }

    if (isIncomingPayment(body)) {
      return null;
    }

    if (!isOutgoingPayment(body)) {
      return null;
    }

    final amount = _extractAmount(body);
    if (amount == null || amount <= 0) {
      return null;
    }

    final merchant = _extractMerchant(body);
    final category = CategoryDetector.detect(merchant, body);

    return ParsedPayment(
      amount: amount,
      merchant: merchant,
      category: category,
      reference: _extractReference(body),
      isExpense: true,
    );
  }

  static bool isPaymentSender(String? address) {
    if (address == null || address.trim().isEmpty) {
      return false;
    }
    return _bankSenderPatterns.any((p) => p.hasMatch(address.trim()));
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
        lower.contains('upi') ||
        lower.contains('wallet');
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
        final groupCount = match.groupCount;
        final merchant = groupCount >= 2 && match.group(2) != null
            ? match.group(2)?.trim() ?? ''
            : match.group(1)?.trim() ?? '';
        if (merchant.isNotEmpty && merchant.length > 2) {
          return _cleanMerchant(merchant);
        }
      }
    }

    if (title != null && title.trim().isNotEmpty) {
      final cleanedTitle = title.trim();
      if (!_looksLikeAmountOnly(cleanedTitle) && !_looksLikeBankSender(cleanedTitle)) {
        return _cleanMerchant(cleanedTitle);
      }
    }

    return 'Unknown merchant';
  }

  static bool _looksLikeAmountOnly(String text) {
    return RegExp(r'^₹?\s*[\d,.]+\s*$').hasMatch(text);
  }

  static bool _looksLikeBankSender(String text) {
    return RegExp(
      r'^(vm-|ax-|jd-|vk-|bp-|icici|hdfc|sbi|axis|kotak|yes bank)',
      caseSensitive: false,
    ).hasMatch(text);
  }

  static String _cleanMerchant(String merchant) {
    var cleaned = merchant;
    if (cleaned.length > 48) {
      cleaned = cleaned.substring(0, 48);
    }
    return cleaned;
  }
}
