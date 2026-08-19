import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';
import '../widgets/screen_layout.dart';
import '../widgets/stat_widgets.dart';
import '../widgets/summary_card.dart';
import '../widgets/transaction_tile.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final bottomPad = AppLayout.scrollBottomPadding(context);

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
                title: 'UPI Tracker',
                subtitle: '${state.monthRange.label} · current month only',
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppLayout.horizontal,
                AppLayout.gapMd,
                AppLayout.horizontal,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BudgetAlertBanner(),
                  if (state.error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppLayout.gapSm),
                      child: GlassCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.error_outline, color: AppColors.danger, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                state.error!,
                                style: const TextStyle(
                                  color: AppColors.danger,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (state.syncMessage != null && state.error == null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppLayout.gapSm),
                      child: GlassCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.info_outline, color: AppColors.primary, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                state.syncMessage!,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  HeroSpendCard(
                    todayTotal: state.todayTotal,
                    dailyBudget: state.settings.dailyBudget,
                    loading: state.loading,
                    importedCount: state.lastImportedCount,
                    onSync: state.syncAll,
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppLayout.horizontal,
                AppLayout.gapMd,
                AppLayout.horizontal,
                0,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: StatChip(
                      label: 'This week',
                      amount: state.weekTotal,
                      icon: Icons.calendar_view_week_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: AppLayout.gapSm),
                  Expanded(
                    child: StatChip(
                      label: 'This month',
                      amount: state.monthTotal,
                      icon: Icons.calendar_month_rounded,
                      color: const Color(0xFF8B5CF6),
                      budget: state.settings.monthlyBudget,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                AppLayout.horizontal,
                AppLayout.gapLg,
                AppLayout.horizontal,
                AppLayout.gapSm,
              ),
              child: const SectionHeader(title: 'Recent activity'),
            ),
          ),
          if (state.transactions.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: AppLayout.horizontal),
                child: const EmptyState(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'No transactions yet',
                  message: 'Enable notification access in Settings, or add a manual payment.',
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
                    final transaction = state.transactions[index];
                    return TransactionTile(
                      transaction: transaction,
                      index: index,
                    );
                  },
                  childCount: state.transactions.take(8).length,
                ),
              ),
            ),
          if (state.transactions.isEmpty)
            SliverToBoxAdapter(child: SizedBox(height: bottomPad)),
        ],
      ),
    );
  }
}
