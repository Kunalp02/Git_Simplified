import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telephony/telephony.dart';

import '../models/app_settings.dart';
import '../models/raw_sms_message.dart';
import '../models/sync_result.dart';
import '../models/transaction.dart';
import '../sms_background.dart';
import '../utils/month_range.dart';
import '../utils/payment_dedupe.dart';
import 'active_notification_reader.dart';
import 'database_service.dart';
import 'notification_sync_service.dart';
import 'payment_parser.dart';
import 'sms_inbox_reader.dart';
import 'transaction_importer.dart';

class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  final Telephony _telephony = Telephony.instance;
  final DatabaseService _db = DatabaseService.instance;
  final NotificationSyncService _notifications = NotificationSyncService.instance;
  final ActiveNotificationReader _activeNotifications = ActiveNotificationReader.instance;
  final SmsInboxReader _smsInboxReader = SmsInboxReader.instance;
  final TransactionImporter _importer = TransactionImporter.instance;

  static const _prefsDailyBudgetKey = 'daily_budget';
  static const _prefsMonthlyBudgetKey = 'monthly_budget';
  static const _prefsTrackedMonthKey = 'tracked_month_key';

  bool _smsListenerStarted = false;

  MonthRange get currentMonth => MonthRange.current();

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
    final smsDate = _resolveSmsDate(body: body, rawDateMs: message.date, fallback: now);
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

  DateTime _resolveSmsDate({
    required String body,
    required int? rawDateMs,
    required DateTime fallback,
  }) {
    final month = currentMonth;
    final fromPhone = _normalizeSmsDate(rawDateMs, fallback);
    final embedded = PaymentParser.parseEmbeddedDate(body);
    if (embedded != null && month.contains(embedded)) {
      return DateTime(
        embedded.year,
        embedded.month,
        embedded.day,
        fromPhone.hour,
        fromPhone.minute,
        fromPhone.second,
      );
    }
    return fromPhone;
  }

  String _smsDedupeKey(String body, String address, String? reference) {
    return PaymentDedupe.smsDedupeKey(
      address: address,
      body: body,
      reference: reference,
    );
  }

  Future<void> _prepareCurrentMonthScope(MonthRange month) async {
    final prefs = await SharedPreferences.getInstance();
    final monthKey = '${month.start.year}-${month.start.month}';
    final previousKey = prefs.getString(_prefsTrackedMonthKey);

    if (previousKey != monthKey) {
      await _db.deleteOutsideMonth(month);
      await prefs.setString(_prefsTrackedMonthKey, monthKey);
    } else {
      await _db.deleteOutsideMonth(month);
    }
  }

  Future<bool> _importSmsMessage({
    required String address,
    required String body,
    required DateTime smsDate,
  }) async {
    final month = currentMonth;
    if (!month.contains(smsDate)) {
      return false;
    }

    final parsed = PaymentParser.parseSmsAggressive(body, address: address);
    if (parsed == null) {
      return false;
    }

    final dedupeKey = _smsDedupeKey(body, address, parsed.reference);
    final bodyKey = PaymentDedupe.smsBodyDedupeKey(address: address, body: body);
    final alternateKeys = dedupeKey == bodyKey ? const <String>[] : [bodyKey];

    return await _importer.import(
      parsed: parsed,
      dedupeKey: dedupeKey,
      alternateDedupeKeys: alternateKeys,
      eventDate: smsDate,
      source: 'sms',
      detailText: body,
      month: month,
    );
  }

  Future<List<RawSmsMessage>> _loadSmsMessages(MonthRange month) async {
    final nativeMessages = await _smsInboxReader.fetchInRange(
      since: month.start,
      until: DateTime.now().add(const Duration(days: 1)),
    );
    if (nativeMessages.isNotEmpty) {
      return nativeMessages;
    }

    if (!await hasSmsPermission()) {
      return [];
    }

    final telephonyMessages = await _telephony.getInboxSms(
      columns: [SmsColumn.ADDRESS, SmsColumn.BODY, SmsColumn.DATE],
      filter: SmsFilter.where(SmsColumn.DATE)
          .greaterThanOrEqualTo(month.start.millisecondsSinceEpoch.toString())
          .and(SmsColumn.DATE)
          .lessThan(
            DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch.toString(),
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

  Future<({int scanned, int imported})> syncSms(MonthRange month) async {
    if (!await hasSmsPermission()) {
      return (scanned: 0, imported: 0);
    }

    final messages = await _loadSmsMessages(month);
    int imported = 0;
    final now = DateTime.now();

    for (final message in messages) {
      final smsDate = _resolveSmsDate(body: message.body, rawDateMs: message.dateMs, fallback: now);
      if (await _importSmsMessage(
        address: message.address,
        body: message.body,
        smsDate: smsDate,
      )) {
        imported++;
      }
    }

    return (scanned: messages.length, imported: imported);
  }

  Future<({int scanned, int imported})> syncActiveNotifications(MonthRange month) async {
    if (!await hasNotificationPermission()) {
      return (scanned: 0, imported: 0);
    }

    final notifications = await _activeNotifications.fetchActiveNotifications();
    int imported = 0;
    int scanned = 0;

    for (final notification in notifications) {
      if (!PaymentParser.isPaymentPackage(notification.packageName)) {
        continue;
      }

      scanned++;

      final combined = notification.text.trim().isNotEmpty
          ? '${notification.title} ${notification.text}'.trim()
          : notification.title.trim();
      if (combined.isEmpty) {
        continue;
      }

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

      final dedupeKey = PaymentDedupe.notificationDedupeKey(
        packageName: notification.packageName,
        amount: parsed.amount,
        date: eventDate,
        reference: parsed.reference,
        merchant: parsed.merchant,
      );

      if (await _importer.import(
        parsed: parsed,
        dedupeKey: dedupeKey,
        eventDate: eventDate,
        source: 'notification',
        detailText: combined,
        month: month,
      )) {
        imported++;
      }
    }

    return (scanned: scanned, imported: imported);
  }

  Future<SyncResult> syncAll() async {
    final month = currentMonth;

    if (!await hasSmsPermission()) {
      await requestSmsPermission();
    }

    await _prepareCurrentMonthScope(month);
    await startSmsListener();

    int smsScanned = 0;
    int smsImported = 0;
    int notificationScanned = 0;
    int notificationImported = 0;

    if (await hasNotificationPermission()) {
      await _notifications.startService();
      final notifResult = await syncActiveNotifications(month);
      notificationScanned = notifResult.scanned;
      notificationImported = notifResult.imported;
    }

    if (await hasSmsPermission()) {
      final smsResult = await syncSms(month);
      smsScanned = smsResult.scanned;
      smsImported = smsResult.imported;
    }

    final incomingPurged = await _db.purgeIncomingExpenses(month);
    final duplicatesRemoved = await _db.deduplicateMonth(month);

    return SyncResult(
      monthLabel: month.label,
      smsScanned: smsScanned,
      smsImported: smsImported,
      notificationScanned: notificationScanned,
      notificationImported: notificationImported,
      duplicatesRemoved: duplicatesRemoved + incomingPurged,
    );
  }

  Future<void> clearAllHistory() async {
    await _db.clearAllTransactions();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsTrackedMonthKey);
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
      detailText: 'Manual entry',
      smsDate: smsDate,
      createdAt: now,
      source: 'manual',
      isExpense: true,
    );

    await _db.insertTransaction(transaction);
    return transaction;
  }
}
