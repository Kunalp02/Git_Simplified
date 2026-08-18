import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';
import '../widgets/screen_layout.dart';
import '../widgets/transaction_tile.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final bottomPad = AppLayout.scrollBottomPadding(context);
    final filtered = state.transactions.where((t) {
      if (_search.trim().isEmpty) return true;
      final q = _search.toLowerCase();
      return t.merchant.toLowerCase().contains(q) ||
          t.category.toLowerCase().contains(q) ||
          t.rawSms.toLowerCase().contains(q);
    }).toList();

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: state.refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: AppLayout.headerPadding(context),
              child: ScreenHeader(
                title: 'All transactions',
                subtitle: '${state.transactions.length} payments tracked',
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
                onChanged: (value) => setState(() => _search = value),
                decoration: InputDecoration(
                  hintText: 'Search merchant, category…',
                  prefixIcon: const Icon(Icons.search_rounded, color: AppColors.textMuted),
                  suffixIcon: _search.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() => _search = ''),
                        )
                      : null,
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
                  title: _search.isEmpty ? 'No transactions' : 'No matches',
                  message: _search.isEmpty
                      ? 'Enable notifications or sync to import payments.'
                      : 'Try a different search term.',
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
