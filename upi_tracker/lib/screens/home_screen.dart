import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../widgets/summary_card.dart';
import '../widgets/transaction_tile.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return RefreshIndicator(
      onRefresh: state.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const BudgetAlertBanner(),
          if (state.loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (state.error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(state.error!, style: const TextStyle(color: Colors.red)),
            ),
          SummaryCard(
            title: 'Today',
            amount: state.todayTotal,
            budget: state.settings.dailyBudget,
            color: Colors.deepPurple,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: SummaryCard(
                  title: 'This week',
                  amount: state.weekTotal,
                  color: Colors.teal,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SummaryCard(
                  title: 'This month',
                  amount: state.monthTotal,
                  budget: state.settings.monthlyBudget,
                  color: Colors.orange,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Recent transactions', style: Theme.of(context).textTheme.titleLarge),
              FilledButton.icon(
                onPressed: state.loading ? null : state.syncSms,
                icon: const Icon(Icons.sync),
                label: Text(state.lastImportedCount > 0
                    ? 'Sync (+${state.lastImportedCount})'
                    : 'Sync SMS'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (state.transactions.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No transactions yet. Tap Sync SMS after granting permission, or add a manual entry.',
                textAlign: TextAlign.center,
              ),
            ),
          ...state.transactions.take(8).map(
                (t) => TransactionTile(transaction: t),
              ),
        ],
      ),
    );
  }
}
