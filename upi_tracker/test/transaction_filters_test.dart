import 'package:flutter_test/flutter_test.dart';
import 'package:upi_tracker/models/transaction.dart';
import 'package:upi_tracker/utils/transaction_filters.dart';

void main() {
  final now = DateTime.now();
  final transactions = [
    Transaction(
      id: 1,
      amount: 500,
      merchant: 'Swiggy',
      category: 'Food',
      smsDate: now,
      createdAt: now,
      source: 'sms',
    ),
    Transaction(
      id: 2,
      amount: 120,
      merchant: 'Uber',
      category: 'Transport',
      smsDate: now.subtract(const Duration(days: 2)),
      createdAt: now,
      source: 'notification',
    ),
    Transaction(
      id: 3,
      amount: 80,
      merchant: 'Amazon',
      category: 'Shopping',
      smsDate: now.subtract(const Duration(days: 10)),
      createdAt: now,
      source: 'manual',
    ),
  ];

  test('filters by category and sorts by amount', () {
    final result = TransactionFilters.apply(
      transactions,
      TransactionListQuery(
        categories: {'Food'},
        sort: TransactionSortOption.amountHigh,
      ),
    );

    expect(result.length, 1);
    expect(result.first.merchant, 'Swiggy');
  });

  test('filters by source', () {
    final result = TransactionFilters.apply(
      transactions,
      const TransactionListQuery(sources: {'manual'}),
    );

    expect(result.length, 1);
    expect(result.first.merchant, 'Amazon');
  });
}
