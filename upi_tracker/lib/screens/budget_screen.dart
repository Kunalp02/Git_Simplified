import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_state.dart';
import '../utils/formatters.dart';

class BudgetScreen extends StatelessWidget {
  const BudgetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final categories = state.monthByCategory.entries.toList();

    return RefreshIndicator(
      onRefresh: state.refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Monthly overview', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              title: const Text('Total spent this month'),
              trailing: Text(
                formatCurrency(state.monthTotal),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ),
          Card(
            child: ListTile(
              title: const Text('Monthly budget'),
              trailing: Text(
                formatCurrency(state.settings.monthlyBudget),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('By category', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          if (categories.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Category breakdown appears after transactions are imported.'),
            ),
          ...categories.map(
            (entry) => Card(
              child: ListTile(
                title: Text(entry.key),
                trailing: Text(
                  formatCurrency(entry.value),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
