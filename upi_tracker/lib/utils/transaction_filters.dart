import '../models/transaction.dart';

enum TransactionSortOption {
  dateNewest,
  dateOldest,
  amountHigh,
  amountLow,
}

enum TransactionDateFilter {
  all,
  today,
  week,
  month,
}

class TransactionListQuery {
  final String search;
  final TransactionSortOption sort;
  final TransactionDateFilter dateFilter;
  final Set<String> categories;
  final Set<String> sources;
  final double? minAmount;
  final double? maxAmount;

  const TransactionListQuery({
    this.search = '',
    this.sort = TransactionSortOption.dateNewest,
    this.dateFilter = TransactionDateFilter.all,
    this.categories = const {},
    this.sources = const {},
    this.minAmount,
    this.maxAmount,
  });

  TransactionListQuery copyWith({
    String? search,
    TransactionSortOption? sort,
    TransactionDateFilter? dateFilter,
    Set<String>? categories,
    Set<String>? sources,
    double? minAmount,
    double? maxAmount,
    bool clearMinAmount = false,
    bool clearMaxAmount = false,
  }) {
    return TransactionListQuery(
      search: search ?? this.search,
      sort: sort ?? this.sort,
      dateFilter: dateFilter ?? this.dateFilter,
      categories: categories ?? this.categories,
      sources: sources ?? this.sources,
      minAmount: clearMinAmount ? null : (minAmount ?? this.minAmount),
      maxAmount: clearMaxAmount ? null : (maxAmount ?? this.maxAmount),
    );
  }

  bool get hasActiveFilters =>
      dateFilter != TransactionDateFilter.all ||
      categories.isNotEmpty ||
      sources.isNotEmpty ||
      minAmount != null ||
      maxAmount != null;

  int get activeFilterCount {
    var count = 0;
    if (dateFilter != TransactionDateFilter.all) count++;
    if (categories.isNotEmpty) count++;
    if (sources.isNotEmpty) count++;
    if (minAmount != null || maxAmount != null) count++;
    return count;
  }
}

class TransactionFilters {
  static const categories = [
    'Food',
    'Transport',
    'Shopping',
    'Bills',
    'Entertainment',
    'Health',
    'Transfer',
    'Other',
  ];

  static const sources = ['sms', 'notification', 'manual'];

  static List<Transaction> apply(
    List<Transaction> transactions,
    TransactionListQuery query,
  ) {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final startOfWeek = startOfDay.subtract(Duration(days: now.weekday - 1));
    final startOfMonth = DateTime(now.year, now.month, 1);

    var result = transactions.where((transaction) {
      if (query.search.trim().isNotEmpty) {
        final q = query.search.trim().toLowerCase();
        final matchesSearch = transaction.merchant.toLowerCase().contains(q) ||
            transaction.category.toLowerCase().contains(q) ||
            transaction.source.toLowerCase().contains(q) ||
            transaction.rawSms.toLowerCase().contains(q);
        if (!matchesSearch) return false;
      }

      switch (query.dateFilter) {
        case TransactionDateFilter.today:
          if (transaction.smsDate.isBefore(startOfDay)) return false;
        case TransactionDateFilter.week:
          if (transaction.smsDate.isBefore(startOfWeek)) return false;
        case TransactionDateFilter.month:
          if (transaction.smsDate.isBefore(startOfMonth)) return false;
        case TransactionDateFilter.all:
          break;
      }

      if (query.categories.isNotEmpty && !query.categories.contains(transaction.category)) {
        return false;
      }

      if (query.sources.isNotEmpty && !query.sources.contains(transaction.source)) {
        return false;
      }

      if (query.minAmount != null && transaction.amount < query.minAmount!) {
        return false;
      }

      if (query.maxAmount != null && transaction.amount > query.maxAmount!) {
        return false;
      }

      return true;
    }).toList();

    switch (query.sort) {
      case TransactionSortOption.dateNewest:
        result.sort((a, b) => b.smsDate.compareTo(a.smsDate));
      case TransactionSortOption.dateOldest:
        result.sort((a, b) => a.smsDate.compareTo(b.smsDate));
      case TransactionSortOption.amountHigh:
        result.sort((a, b) => b.amount.compareTo(a.amount));
      case TransactionSortOption.amountLow:
        result.sort((a, b) => a.amount.compareTo(b.amount));
    }

    return result;
  }

  static String sortLabel(TransactionSortOption sort) {
    switch (sort) {
      case TransactionSortOption.dateNewest:
        return 'Date · newest';
      case TransactionSortOption.dateOldest:
        return 'Date · oldest';
      case TransactionSortOption.amountHigh:
        return 'Amount · high to low';
      case TransactionSortOption.amountLow:
        return 'Amount · low to high';
    }
  }

  static String dateFilterLabel(TransactionDateFilter filter) {
    switch (filter) {
      case TransactionDateFilter.all:
        return 'All time';
      case TransactionDateFilter.today:
        return 'Today';
      case TransactionDateFilter.week:
        return 'This week';
      case TransactionDateFilter.month:
        return 'This month';
    }
  }

  static String sourceLabel(String source) {
    switch (source) {
      case 'sms':
        return 'SMS';
      case 'notification':
        return 'Notification';
      case 'manual':
        return 'Manual';
      default:
        return source;
    }
  }
}
