import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../theme/app_colors.dart';
import '../utils/transaction_filters.dart';
import '../widgets/common_widgets.dart';
import '../widgets/screen_layout.dart';
import '../widgets/transaction_tile.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  TransactionListQuery _query = const TransactionListQuery();

  Future<void> _openSortSheet() async {
    final selected = await showModalBottomSheet<TransactionSortOption>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                child: Text(
                  'Sort by',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              ...TransactionSortOption.values.map((option) {
                return RadioListTile<TransactionSortOption>(
                  value: option,
                  groupValue: _query.sort,
                  title: Text(TransactionFilters.sortLabel(option)),
                  onChanged: (value) => Navigator.pop(context, value),
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );

    if (selected != null) {
      setState(() => _query = _query.copyWith(sort: selected));
    }
  }

  Future<void> _openFilterSheet() async {
    final draft = await showModalBottomSheet<TransactionListQuery>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _FilterSheet(initial: _query),
    );

    if (draft != null) {
      setState(() => _query = draft);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final bottomPad = AppLayout.scrollBottomPadding(context);
    final filtered = TransactionFilters.apply(state.transactions, _query);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        await state.syncAll();
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: AppLayout.headerPadding(context),
              child: ScreenHeader(
                title: 'All transactions',
                subtitle: '${filtered.length} shown · ${state.transactions.length} total',
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppLayout.horizontal,
                AppLayout.gapMd,
                AppLayout.horizontal,
                AppLayout.gapSm,
              ),
              child: TextField(
                onChanged: (value) => setState(() => _query = _query.copyWith(search: value)),
                decoration: InputDecoration(
                  hintText: 'Search merchant, category, source…',
                  prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textMuted),
                  suffixIcon: _query.search.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() => _query = _query.copyWith(search: '')),
                        )
                      : null,
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppLayout.horizontal,
                0,
                AppLayout.horizontal,
                AppLayout.gapSm,
              ),
              child: Row(
                children: [
                  _ToolbarChip(
                    icon: Icons.sort_rounded,
                    label: TransactionFilters.sortLabel(_query.sort),
                    onTap: _openSortSheet,
                  ),
                  const SizedBox(width: 8),
                  _ToolbarChip(
                    icon: Icons.filter_list_rounded,
                    label: _query.hasActiveFilters
                        ? 'Filters (${_query.activeFilterCount})'
                        : 'Filters',
                    highlighted: _query.hasActiveFilters,
                    onTap: _openFilterSheet,
                  ),
                  if (_query.hasActiveFilters) ...[
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () => setState(
                        () => _query = TransactionListQuery(
                          search: _query.search,
                          sort: _query.sort,
                        ),
                      ),
                      child: const Text('Clear'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppLayout.horizontal,
                0,
                AppLayout.horizontal,
                AppLayout.gapSm,
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: TransactionDateFilter.values.map((filter) {
                    final selected = _query.dateFilter == filter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(TransactionFilters.dateFilterLabel(filter)),
                        selected: selected,
                        onSelected: (_) => setState(
                          () => _query = _query.copyWith(dateFilter: filter),
                        ),
                        selectedColor: AppColors.primary.withValues(alpha: 0.14),
                        checkmarkColor: AppColors.primary,
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
          if (filtered.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: AppLayout.horizontal),
                child: EmptyState(
                  icon: Icons.receipt_long_rounded,
                  title: _query.search.isEmpty && !_query.hasActiveFilters
                      ? 'No transactions'
                      : 'No matches',
                  message: _query.search.isEmpty && !_query.hasActiveFilters
                      ? 'Enable notifications or sync to import payments.'
                      : 'Try different filters or search terms.',
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppLayout.horizontal,
                0,
                AppLayout.horizontal,
                bottomPad,
              ),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final transaction = filtered[index];
                    return TransactionTile(
                      transaction: transaction,
                      index: index,
                      onDelete: transaction.id == null
                          ? null
                          : () => state.deleteTransaction(transaction.id!),
                    );
                  },
                  childCount: filtered.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ToolbarChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;

  const _ToolbarChip({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: highlighted ? AppColors.primary.withValues(alpha: 0.1) : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: highlighted ? AppColors.primary.withValues(alpha: 0.35) : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: highlighted ? AppColors.primary : AppColors.textSecondary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: highlighted ? AppColors.primary : AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  final TransactionListQuery initial;

  const _FilterSheet({required this.initial});

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late Set<String> _categories;
  late Set<String> _sources;
  late TextEditingController _minController;
  late TextEditingController _maxController;

  @override
  void initState() {
    super.initState();
    _categories = Set<String>.from(widget.initial.categories);
    _sources = Set<String>.from(widget.initial.sources);
    _minController = TextEditingController(
      text: widget.initial.minAmount?.toStringAsFixed(0) ?? '',
    );
    _maxController = TextEditingController(
      text: widget.initial.maxAmount?.toStringAsFixed(0) ?? '',
    );
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottomInset + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Filter transactions',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          Text('Category', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: TransactionFilters.categories.map((category) {
              final selected = _categories.contains(category);
              return FilterChip(
                label: Text(category),
                selected: selected,
                onSelected: (value) {
                  setState(() {
                    if (value) {
                      _categories.add(category);
                    } else {
                      _categories.remove(category);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text('Source', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: TransactionFilters.sources.map((source) {
              final selected = _sources.contains(source);
              return FilterChip(
                label: Text(TransactionFilters.sourceLabel(source)),
                selected: selected,
                onSelected: (value) {
                  setState(() {
                    if (value) {
                      _sources.add(source);
                    } else {
                      _sources.remove(source);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          Text('Amount range (₹)', style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _minController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Min'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _maxController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Max'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(
                    context,
                    const TransactionListQuery(),
                  ),
                  child: const Text('Reset'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () {
                    final min = double.tryParse(_minController.text);
                    final max = double.tryParse(_maxController.text);
                    Navigator.pop(
                      context,
                      widget.initial.copyWith(
                        categories: _categories,
                        sources: _sources,
                        minAmount: min,
                        maxAmount: max,
                        clearMinAmount: _minController.text.trim().isEmpty,
                        clearMaxAmount: _maxController.text.trim().isEmpty,
                      ),
                    );
                  },
                  child: const Text('Apply'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
