import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_settings.dart';
import '../providers/app_state.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _dailyController;
  late TextEditingController _monthlyController;

  @override
  void initState() {
    super.initState();
    final settings = context.read<AppState>().settings;
    _dailyController = TextEditingController(text: settings.dailyBudget.toStringAsFixed(0));
    _monthlyController = TextEditingController(text: settings.monthlyBudget.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _dailyController.dispose();
    _monthlyController.dispose();
    super.dispose();
  }

  Future<void> _saveBudgets() async {
    final daily = double.tryParse(_dailyController.text) ?? 500;
    final monthly = double.tryParse(_monthlyController.text) ?? 15000;
    await context.read<AppState>().updateSettings(
          AppSettings(dailyBudget: daily, monthlyBudget: monthly),
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Budgets updated')),
      );
    }
  }

  Future<void> _addManualTransaction() async {
    final amountController = TextEditingController();
    final merchantController = TextEditingController();
    String selectedCategory = 'Other';

    final appState = context.read<AppState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Add manual transaction'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount (₹)'),
                ),
                TextField(
                  controller: merchantController,
                  decoration: const InputDecoration(labelText: 'Merchant / note'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedCategory,
                  items: const [
                    'Food',
                    'Transport',
                    'Shopping',
                    'Bills',
                    'Entertainment',
                    'Health',
                    'Transfer',
                    'Other',
                  ].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                  onChanged: (value) => setDialogState(() => selectedCategory = value ?? 'Other'),
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Add')),
            ],
          ),
        );
      },
    );

    if (confirmed == true) {
      final amount = double.tryParse(amountController.text) ?? 0;
      if (amount > 0 && merchantController.text.trim().isNotEmpty) {
        await appState.addManual(
              amount: amount,
              merchant: merchantController.text.trim(),
              category: selectedCategory,
            );
      }
    }

    amountController.dispose();
    merchantController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Budgets', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        TextField(
          controller: _dailyController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Daily budget (₹)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _monthlyController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Monthly budget (₹)',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(onPressed: _saveBudgets, child: const Text('Save budgets')),
        const SizedBox(height: 24),
        Text('SMS sync', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        const Text(
          'Grant SMS permission and sync to import UPI debit messages from your inbox. '
          'Only payment-related SMS are parsed; OTPs are ignored.',
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: state.loading ? null : state.syncSms,
          icon: const Icon(Icons.sms),
          label: const Text('Sync SMS now'),
        ),
        const SizedBox(height: 24),
        Text('Manual entry', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _addManualTransaction,
          icon: const Icon(Icons.add),
          label: const Text('Add cash / missed payment'),
        ),
      ],
    );
  }
}
