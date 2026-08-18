import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telephony/telephony.dart';

import '../models/app_settings.dart';
import '../models/transaction.dart';
import 'database_service.dart';
import 'notification_sync_service.dart';
import 'payment_parser.dart';

class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  final Telephony _telephony = Telephony.instance;
  final DatabaseService _db = DatabaseService.instance;
  final NotificationSyncService _notifications = NotificationSyncService.instance;

  static const _prefsDailyBudgetKey = 'daily_budget';
  static const _prefsMonthlyBudgetKey = 'monthly_budget';
  static const _prefsLastSmsSyncKey = 'last_sms_sync_ms';

  Future<bool> requestSmsPermission() async {
    final status = await Permission.sms.request();
    return status.isGranted;
  }

  Future<bool> hasSmsPermission() async {
    return await Permission.sms.isGranted;
  }

  Future<bool> hasNotificationPermission() => _notifications.hasPermission();

  Future<void> openNotificationSettings() => _notifications.openPermissionSettings();

  Future<void> startNotificationListener({Future<void> Function()? onImported}) async {
    await _notifications.startListening(onImported: onImported);
  }

  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      dailyBudget: prefs.getDouble(_prefsDailyBudgetKey) ?? 500,
      monthlyBudget: prefs.getDouble(_prefsMonthlyBudgetKey) ?? 15000,
    );
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_prefsDailyBudgetKey, settings.dailyBudget);
    await prefs.setDouble(_prefsMonthlyBudgetKey, settings.monthlyBudget);
  }

  Future<int> syncSms({int lookbackDays = 90}) async {
    if (!await hasSmsPermission()) {
      return 0;
    }

    final prefs = await SharedPreferences.getInstance();
    final lastSyncMs = prefs.getInt(_prefsLastSmsSyncKey);
    final now = DateTime.now();

    final start = lastSyncMs != null
        ? DateTime.fromMillisecondsSinceEpoch(lastSyncMs)
        : now.subtract(Duration(days: lookbackDays));

    final messages = await _telephony.getInboxSms(
      columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE],
      filter: SmsFilter.where(SmsColumn.DATE).greaterThan(
        start.millisecondsSinceEpoch.toString(),
      ),
      sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.ASC)],
    );

    int imported = 0;

    for (final message in messages) {
      final body = message.body ?? '';
      if (body.isEmpty) {
        continue;
      }

      final dedupeKey = 'sms:$body';
      if (await _db.existsByDedupeKey(dedupeKey)) {
        continue;
      }

      final parsed = PaymentParser.parseText(body);
      if (parsed == null) {
        continue;
      }

      final smsDate = message.date != null
          ? DateTime.fromMillisecondsSinceEpoch(message.date!)
          : now;

      if (await _db.existsNearDuplicate(parsed.amount, smsDate)) {
        continue;
      }

      final transaction = Transaction(
        amount: parsed.amount,
        merchant: parsed.merchant,
        category: parsed.category,
        rawSms: dedupeKey,
        smsDate: smsDate,
        createdAt: now,
        source: 'sms',
        isExpense: parsed.isExpense,
      );

      final id = await _db.insertTransaction(transaction);
      if (id > 0) {
        imported++;
      }
    }

    await prefs.setInt(_prefsLastSmsSyncKey, now.millisecondsSinceEpoch);
    return imported;
  }

  /// Primary sync: notification listener + optional SMS backfill.
  Future<int> syncAll({int smsLookbackDays = 90}) async {
    int imported = 0;

    if (await hasNotificationPermission()) {
      await _notifications.startService();
    }

    if (await hasSmsPermission()) {
      imported += await syncSms(lookbackDays: smsLookbackDays);
    }

    return imported;
  }

  Future<void> clearAllHistory() async {
    await _db.clearAllTransactions();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsLastSmsSyncKey);
  }

  Future<Transaction> addManualTransaction({
    required double amount,
    required String merchant,
    required String category,
    DateTime? date,
  }) async {
    final now = DateTime.now();
    final smsDate = date ?? now;
    final dedupeKey = 'manual:${now.millisecondsSinceEpoch}:$amount:$merchant';

    final transaction = Transaction(
      amount: amount,
      merchant: merchant,
      category: category,
      rawSms: dedupeKey,
      smsDate: smsDate,
      createdAt: now,
      source: 'manual',
      isExpense: true,
    );

    await _db.insertTransaction(transaction);
    return transaction;
  }
}
