import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'stat_widgets.dart';

class SummaryCard extends StatelessWidget {
  final String title;
  final double amount;
  final double? budget;
  final Color color;

  const SummaryCard({
    super.key,
    required this.title,
    required this.amount,
    this.budget,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final progress = budget != null && budget! > 0 ? (amount / budget!).clamp(0.0, 1.0) : null;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 8),
          AnimatedAmount(
            amount: amount,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
          ),
          if (budget != null) ...[
            const SizedBox(height: 8),
            Text(
              'Budget ${formatCurrency(budget!)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
            ),
            if (progress != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: color.withValues(alpha: 0.15),
                  color: progress >= 1 ? AppColors.danger : color,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class BudgetAlertBanner extends StatelessWidget {
  const BudgetAlertBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final dailyPct = state.settings.dailyBudget > 0
        ? state.todayTotal / state.settings.dailyBudget
        : 0;
    final monthlyPct = state.settings.monthlyBudget > 0
        ? state.monthTotal / state.settings.monthlyBudget
        : 0;

    String? message;
    Color bg = AppColors.warningSoft;
    Color fg = const Color(0xFFB45309);
    IconData icon = Icons.info_outline_rounded;

    if (dailyPct >= 1) {
      message = 'Daily budget exceeded — pause before the next swipe.';
      bg = AppColors.dangerSoft;
      fg = AppColors.danger;
      icon = Icons.warning_amber_rounded;
    } else if (monthlyPct >= 1) {
      message = 'Monthly budget exceeded. Review your spending plan.';
      bg = AppColors.dangerSoft;
      fg = AppColors.danger;
      icon = Icons.warning_amber_rounded;
    } else if (dailyPct >= 0.8) {
      message = '80% of today\'s budget used. You\'re close to the limit.';
    } else if (monthlyPct >= 0.8) {
      message = '80% of this month\'s budget used.';
    }

    if (message == null) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fg.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: fg, fontWeight: FontWeight.w600, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class HeroSpendCard extends StatelessWidget {
  final double todayTotal;
  final double dailyBudget;
  final VoidCallback? onSync;
  final bool loading;
  final int importedCount;

  const HeroSpendCard({
    super.key,
    required this.todayTotal,
    required this.dailyBudget,
    this.onSync,
    this.loading = false,
    this.importedCount = 0,
  });

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
      decoration: AppTheme.gradientCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greeting(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.82),
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Today\'s spend',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
              ),
              BudgetRing(spent: todayTotal, budget: dailyBudget),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedAmount(
            amount: todayTotal,
            style: Theme.of(context).textTheme.displaySmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Daily budget ${formatCurrency(dailyBudget)}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.78),
                ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: loading ? null : onSync,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                disabledBackgroundColor: Colors.white.withValues(alpha: 0.5),
              ),
              icon: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded, size: 20),
              label: Text(
                importedCount > 0 ? 'Sync now (+$importedCount)' : 'Sync now',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
