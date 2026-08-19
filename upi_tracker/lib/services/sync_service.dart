import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telephony/telephony.dart';

import '../models/app_settings.dart';
import '../models/raw_sms_message.dart';
import '../models/sync_result.dart';
import '../models/transaction.dart';
import '../sms_background.dart';
import 'active_notification_reader.dart';
import 'database_service.dart';
import 'notification_sync_service.dart';
import 'payment_parser.dart';
import 'sms_inbox_reader.dart';

class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  final Telephony _telephony = Telephony.instance;
  final DatabaseService _db = DatabaseService.instance;
  final NotificationSyncService _notifications = NotificationSyncService.instance;
  final ActiveNotificationReader _activeNotifications = ActiveNotificationReader.instance;
  final SmsInboxReader _smsInboxReader = SmsInboxReader.instance;

  static const _prefsDailyBudgetKey = 'daily_budget';
  static const _prefsMonthlyBudgetKey = 'monthly_budget';
  static const _prefsLastSmsSyncKey = 'last_sms_sync_ms';

  bool _smsListenerStarted = false;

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

  Future<void> startSmsListener({Future<void> Function()? onImported}) async {
    if (_smsListenerStarted || !await hasSmsPermission()) {
      return;
    }

    _telephony.listenIncomingSms(
      onNewMessage: (message) async {
        final imported = await handleIncomingSms(message);
        if (imported && onImported != null) {
          await onImported();
        }
      },
      onBackgroundMessage: smsBackgroundMessageHandler,
      listenInBackground: true,
    );
    _smsListenerStarted = true;
  }

  Future<bool> handleIncomingSms(SmsMessage message) async {
    final body = message.body ?? '';
    if (body.isEmpty) {
      return false;
    }

    final now = DateTime.now();
    final smsDate = _normalizeSmsDate(message.date, now);
    return await _importSmsMessage(
      address: message.address ?? '',
      body: body,
      smsDate: smsDate,
    );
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

  DateTime _normalizeSmsDate(int? raw, DateTime fallback) {
    if (raw == null) {
      return fallback;
    }
    final ms = raw < 1000000000000 ? raw * 1000 : raw;
    return DateTime.fromMillisecondsSinceEpoch(ms);
  }

  String _smsDedupeKey(String body, DateTime smsDate, String address) {
    return 'sms:$address:${smsDate.millisecondsSinceEpoch}:$body';
  }

  Future<bool> _importParsedPayment({
    required ParsedPayment parsed,
    required String dedupeKey,
    required DateTime eventDate,
    required String source,
  }) async {
    if (await _db.existsByDedupeKey(dedupeKey)) {
      return false;
    }

    if (await _db.existsCrossSourceDuplicate(parsed.amount, eventDate, source)) {
      return false;
    }

    final now = DateTime.now();
    final transaction = Transaction(
      amount: parsed.amount,
      merchant: parsed.merchant,
      category: parsed.category,
      rawSms: dedupeKey,
      smsDate: eventDate,
      createdAt: now,
      source: source,
      isExpense: parsed.isExpense,
    );

    final id = await _db.insertTransaction(transaction);
    return id > 0;
  }

  Future<bool> _importSmsMessage({
    required String address,
    required String body,
    required DateTime smsDate,
  }) async {
    final dedupeKey = _smsDedupeKey(body, smsDate, address);
    if (await _db.existsByDedupeKey(dedupeKey)) {
      return false;
    }

    final parsed = PaymentParser.parseSms(body, address: address);
    if (parsed == null) {
      return false;
    }

    return await _importParsedPayment(
      parsed: parsed,
      dedupeKey: dedupeKey,
      eventDate: smsDate,
      source: 'sms',
    );
  }

  Future<List<RawSmsMessage>> _loadSmsMessages(DateTime since) async {
    final nativeMessages = await _smsInboxReader.fetchSince(since);
    if (nativeMessages.isNotEmpty) {
      return nativeMessages;
    }

    if (!await hasSmsPermission()) {
      return [];
    }

    final telephonyMessages = await _telephony.getInboxSms(
      columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE],
      filter: SmsFilter.where(SmsColumn.DATE).greaterThanOrEqualTo(
        since.millisecondsSinceEpoch.toString(),
      ),
      sortOrder: [OrderBy(SmsColumn.DATE, sort: Sort.ASC)],
    );

    return telephonyMessages
        .map((message) => RawSmsMessage(
              address: message.address ?? '',
              body: message.body ?? '',
              dateMs: message.date ?? 0,
            ))
        .where((m) => m.body.isNotEmpty)
        .toList();
  }

  Future<({int scanned, int imported})> syncSms({
    int lookbackDays = 90,
  }) async {
    if (!await hasSmsPermission()) {
      return (scanned: 0, imported: 0);
    }

    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final start = now.subtract(Duration(days: lookbackDays));

    final messages = await _loadSmsMessages(start);
    int imported = 0;

    for (final message in messages) {
      final smsDate = _normalizeSmsDate(message.dateMs, now);
      if (await _importSmsMessage(
        address: message.address,
        body: message.body,
        smsDate: smsDate,
      )) {
        imported++;
      }
    }

    await prefs.setInt(_prefsLastSmsSyncKey, now.millisecondsSinceEpoch);
    return (scanned: messages.length, imported: imported);
  }

  Future<({int scanned, int imported})> syncActiveNotifications() async {
    if (!await hasNotificationPermission()) {
      return (scanned: 0, imported: 0);
    }

    final notifications = await _activeNotifications.fetchActiveNotifications();
    int imported = 0;

    for (final notification in notifications) {
      if (!notification.isPaymentRelated) {
        continue;
      }

      final dedupeKey = notification.id.isNotEmpty
          ? 'notif:${notification.id}'
          : 'notif:${notification.packageName}:${notification.title}:${notification.text}:${notification.postTimeMs}';

      final parsed = PaymentParser.parseText(
        notification.text,
        title: notification.title,
        packageName: notification.packageName,
      );

      if (parsed == null) {
        continue;
      }

      final eventDate = notification.postTimeMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(notification.postTimeMs)
          : DateTime.now();

      if (await _importParsedPayment(
        parsed: parsed,
        dedupeKey: dedupeKey,
        eventDate: eventDate,
        source: 'notification',
      )) {
        imported++;
      }
    }

    return (scanned: notifications.length, imported: imported);
  }

  Future<SyncResult> syncAll({int smsLookbackDays = 90}) async {
    if (!await hasSmsPermission()) {
      await requestSmsPermission();
    }

    await startSmsListener();

    int smsScanned = 0;
    int smsImported = 0;
    int notificationScanned = 0;
    int notificationImported = 0;

    if (await hasNotificationPermission()) {
      await _notifications.startService();
      final notifResult = await syncActiveNotifications();
      notificationScanned = notifResult.scanned;
      notificationImported = notifResult.imported;
    }

    if (await hasSmsPermission()) {
      final smsResult = await syncSms(lookbackDays: smsLookbackDays);
      smsScanned = smsResult.scanned;
      smsImported = smsResult.imported;
    }

    return SyncResult(
      smsScanned: smsScanned,
      smsImported: smsImported,
      notificationScanned: notificationScanned,
      notificationImported: notificationImported,
    );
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
