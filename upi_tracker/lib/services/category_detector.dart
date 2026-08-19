class CategoryDetector {
  static const Map<String, List<String>> _rules = {
    'Food': [
      'swiggy', 'zomato', 'dominos', 'mcdonald', 'kfc', 'cafe', 'restaurant',
      'food', 'biryani', 'pizza', 'tea', 'chai', 'dhaba', 'eatery',
    ],
    'Transport': [
      'uber', 'ola', 'rapido', 'metro', 'petrol', 'fuel', 'parking', 'irctc',
      'redbus', 'fastag', 'toll',
    ],
    'Shopping': [
      'amazon', 'flipkart', 'myntra', 'meesho', 'ajio', 'nykaa', 'store',
      'mart', 'shop', 'mall',
    ],
    'Bills': [
      'electricity', 'water', 'gas', 'broadband', 'wifi', 'recharge', 'bill',
      'dth', 'postpaid', 'prepaid', 'jio', 'airtel', 'vi ',
    ],
    'Entertainment': [
      'netflix', 'spotify', 'prime video', 'hotstar', 'youtube', 'cinema',
      'bookmyshow', 'gaming',
    ],
    'Health': [
      'pharmacy', 'medical', 'hospital', 'clinic', 'apollo', '1mg', 'pharmeasy',
    ],
    'Transfer': [
      'transfer', 'sent to', 'paid to', 'upi to', 'p2p',
    ],
  };

  static String detect(String merchant, String smsBody) {
    final text = '${merchant.toLowerCase()} ${smsBody.toLowerCase()}';

    for (final entry in _rules.entries) {
      for (final keyword in entry.value) {
        if (text.contains(keyword)) {
          return entry.key;
        }
      }
    }

    return 'Other';
  }
}
