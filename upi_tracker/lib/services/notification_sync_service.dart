import 'dart:async';

import 'package:smart_notification_listener/smart_notification_listener.dart';

import '../models/transaction.dart';
import 'database_service.dart';
import 'payment_parser.dart';

typedef OnTransactionImported = Future<void> Function();

class NotificationSyncService {
  NotificationSyncService._();
  static final NotificationSyncService instance = NotificationSyncService._();

  final SmartNotificationListener _listener = SmartNotificationListener();
  final DatabaseService _db = DatabaseService.instance;

  StreamSubscription<SmartNotification>? _subscription;
  Timer? _healthTimer;
  OnTransactionImported? _onImported;

  bool isListening = false;

  Future<bool> hasPermission() => _listener.hasPermission();

  Future<void> openPermissionSettings() => _listener.openNotificationSettings();

  Future<bool> startService() async {
    await _listener.startNotificationService();
    return await _listener.forceReconnect();
  }

  Future<void> startListening({OnTransactionImported? onImported}) async {
    _onImported = onImported;
    _subscription?.cancel();
    _subscription = _listener.notifications.listen(_handleNotification);
    isListening = true;
    _startHealthMonitor();
    if (await hasPermission()) {
      await startService();
    }
  }

  void _startHealthMonitor() {
    _healthTimer?.cancel();
    int checks = 0;
    _healthTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
      checks++;
      if (checks > 15) {
        timer.cancel();
        return;
      }
      final permitted = await hasPermission();
      if (permitted) {
        await _listener.forceReconnect();
      }
    });
  }

  String _dedupeKey(SmartNotification event) {
    if (event.id.isNotEmpty) {
      return 'notif:${event.id}';
    }
    final receivedAt = event.receivedAt.trim();
    return 'notif:${event.packageName}:${event.title}:${event.text}:$receivedAt';
  }

  String _combinedNotificationText(SmartNotification event) {
    final title = event.title.trim();
    final text = event.text.trim();
    if (title.isEmpty) {
      return text;
    }
    if (text.isEmpty) {
      return title;
    }
    if (title == text) {
      return title;
    }
    return '$title $text';
  }

  Future<void> _handleNotification(SmartNotification event) async {
    if (event.packageName == 'connected' || event.packageName == 'disconnected') {
      return;
    }

    if (event.packageName.isEmpty) {
      return;
    }

    final combined = _combinedNotificationText(event);
    if (combined.isEmpty) {
      return;
    }

    final dedupeKey = _dedupeKey(event);
    if (await _db.existsByDedupeKey(dedupeKey)) {
      return;
    }

    final parsed = PaymentParser.parseText(
      combined,
      title: event.title,
      packageName: event.packageName,
    );

    if (parsed == null) {
      return;
    }

    final eventDate = _parseEventDate(event.receivedAt);
    if (await _db.existsNearDuplicate(parsed.amount, eventDate, merchant: parsed.merchant)) {
      return;
    }

    final now = DateTime.now();

    final transaction = Transaction(
      amount: parsed.amount,
      merchant: parsed.merchant,
      category: parsed.category,
      rawSms: dedupeKey,
      smsDate: eventDate,
      createdAt: now,
      source: 'notification',
      isExpense: parsed.isExpense,
    );

    final id = await _db.insertTransaction(transaction);
    if (id > 0 && _onImported != null) {
      await _onImported!();
    }
  }

  DateTime _parseEventDate(String receivedAt) {
    if (receivedAt.isEmpty) {
      return DateTime.now();
    }
    final parsed = DateTime.tryParse(receivedAt);
    if (parsed != null) {
      return parsed;
    }

    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2}):(\d{2})$').firstMatch(receivedAt);
    if (match != null) {
      return DateTime(
        int.parse(match.group(1)!),
        int.parse(match.group(2)!),
        int.parse(match.group(3)!),
        int.parse(match.group(4)!),
        int.parse(match.group(5)!),
        int.parse(match.group(6)!),
      );
    }

    return DateTime.now();
  }

  Future<void> dispose() async {
    _healthTimer?.cancel();
    await _subscription?.cancel();
    _subscription = null;
    isListening = false;
  }
}
