import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../utils/formatters.dart';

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

    return Card(
      elevation: 0,
      color: color.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              formatCurrency(amount),
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
            ),
            if (budget != null) ...[
              const SizedBox(height: 8),
              Text(
                'Budget: ${formatCurrency(budget!)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (progress != null) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: progress,
                  backgroundColor: Colors.grey.shade300,
                  color: progress >= 1 ? Colors.red : color,
                ),
              ],
            ],
          ],
        ),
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
    Color bg = Colors.amber.shade100;
    Color fg = Colors.amber.shade900;

    if (dailyPct >= 1) {
      message = 'Daily budget exceeded. Slow down spending today.';
      bg = Colors.red.shade100;
      fg = Colors.red.shade900;
    } else if (monthlyPct >= 1) {
      message = 'Monthly budget exceeded.';
      bg = Colors.red.shade100;
      fg = Colors.red.shade900;
    } else if (dailyPct >= 0.8) {
      message = 'You have used 80% of your daily budget.';
    } else if (monthlyPct >= 0.8) {
      message = 'You have used 80% of your monthly budget.';
    }

    if (message == null) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
    );
  }
}
