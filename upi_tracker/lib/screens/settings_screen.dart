import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_settings.dart';
import '../providers/app_state.dart';
import '../theme/app_colors.dart';
import '../widgets/common_widgets.dart';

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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Add payment'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Amount (₹)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: merchantController,
                  decoration: const InputDecoration(labelText: 'Merchant / note'),
                ),
                const SizedBox(height: 8),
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

  Future<void> _confirmClearHistory(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Clear all history?'),
        content: const Text(
          'This permanently deletes every transaction on this device. Budget settings are kept. This cannot be undone.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear everything'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final appState = context.read<AppState>();
      await appState.clearAllHistory();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All transaction history cleared')),
        );
      }
    }
  }

  Widget _settingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? iconColor,
  }) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (iconColor ?? AppColors.primary).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor ?? AppColors.primary, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Text(
          'Settings',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Budgets, sync & manual entry',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
        ),
        const SizedBox(height: 20),
        SectionHeader(title: 'Budget limits'),
        const SizedBox(height: 12),
        GlassCard(
          child: Column(
            children: [
              TextField(
                controller: _dailyController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Daily budget (₹)',
                  prefixIcon: Icon(Icons.today_rounded),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _monthlyController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Monthly budget (₹)',
                  prefixIcon: Icon(Icons.calendar_month_rounded),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saveBudgets,
                  child: const Text('Save budgets'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        SectionHeader(title: 'Tracking sources'),
        const SizedBox(height: 12),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _PermissionRow(
                icon: Icons.notifications_active_rounded,
                label: 'Notification access',
                enabled: state.notificationAccessGranted,
                recommended: true,
              ),
              const Divider(height: 20),
              _PermissionRow(
                icon: Icons.sms_rounded,
                label: 'SMS permission',
                enabled: state.smsPermissionGranted,
              ),
              const SizedBox(height: 12),
              Text(
                'Notifications from GPay, PhonePe, Paytm are the primary source. SMS is used as backup for bank messages.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _settingsTile(
          icon: Icons.notifications_active_rounded,
          title: 'Enable notification access',
          subtitle: 'Required for automatic UPI tracking (recommended)',
          iconColor: AppColors.primary,
          onTap: state.requestNotificationAccess,
        ),
        const SizedBox(height: 10),
        _settingsTile(
          icon: Icons.sync_rounded,
          title: 'Sync now',
          subtitle: 'Refresh from notifications + SMS inbox',
          iconColor: const Color(0xFF8B5CF6),
          onTap: state.loading ? () {} : state.syncAll,
        ),
        const SizedBox(height: 10),
        _settingsTile(
          icon: Icons.add_card_rounded,
          title: 'Add manual payment',
          subtitle: 'Cash or missed UPI entry',
          iconColor: AppColors.accent,
          onTap: _addManualTransaction,
        ),
        const SizedBox(height: 24),
        SectionHeader(title: 'Data'),
        const SizedBox(height: 12),
        _settingsTile(
          icon: Icons.delete_forever_rounded,
          title: 'Clear all history',
          subtitle: 'Erase every transaction and start fresh',
          iconColor: AppColors.danger,
          onTap: () => _confirmClearHistory(context),
        ),
        const SizedBox(height: 24),
        GlassCard(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(Icons.shield_outlined, color: AppColors.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Data stays on your device. We parse payment notifications and SMS only — OTPs and promos are ignored.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool enabled;
  final bool recommended;

  const _PermissionRow({
    required this.icon,
    required this.label,
    required this.enabled,
    this.recommended = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: enabled ? AppColors.accent : AppColors.textMuted, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
              if (recommended)
                Text(
                  'Recommended',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(color: AppColors.primary),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: enabled ? AppColors.accentSoft : AppColors.dangerSoft,
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            enabled ? 'On' : 'Off',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: enabled ? const Color(0xFF047857) : AppColors.danger,
            ),
          ),
        ),
      ],
    );
  }
}
