class Transaction {
  final int? id;
  final double amount;
  final String merchant;
  final String category;
  final String rawSms;
  final String detailText;
  final String? reference;
  final DateTime smsDate;
  final DateTime createdAt;
  final String source;
  final bool isExpense;

  const Transaction({
    this.id,
    required this.amount,
    required this.merchant,
    required this.category,
    this.rawSms = '',
    this.detailText = '',
    this.reference,
    required this.smsDate,
    required this.createdAt,
    this.source = 'sms',
    this.isExpense = true,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'amount': amount,
      'merchant': merchant,
      'category': category,
      'raw_sms': rawSms,
      'detail_text': detailText,
      'reference': reference,
      'sms_date': smsDate.millisecondsSinceEpoch,
      'created_at': createdAt.millisecondsSinceEpoch,
      'source': source,
      'is_expense': isExpense ? 1 : 0,
    };
  }

  factory Transaction.fromMap(Map<String, dynamic> map) {
    return Transaction(
      id: map['id'] as int?,
      amount: (map['amount'] as num).toDouble(),
      merchant: map['merchant'] as String,
      category: map['category'] as String,
      rawSms: map['raw_sms'] as String? ?? '',
      detailText: map['detail_text'] as String? ?? '',
      reference: map['reference'] as String?,
      smsDate: DateTime.fromMillisecondsSinceEpoch(map['sms_date'] as int),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      source: map['source'] as String? ?? 'sms',
      isExpense: (map['is_expense'] as int? ?? 1) == 1,
    );
  }
}
