import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/sync_result.dart';
import '../models/transaction.dart';
import '../services/database_service.dart';
import '../services/sync_service.dart';
import '../utils/month_range.dart';

class AppState extends ChangeNotifier {
  final DatabaseService _db = DatabaseService.instance;
  final SyncService _sync = SyncService.instance;

  bool loading = false;
  String? error;
  String? syncMessage;
  int lastImportedCount = 0;
  SyncResult? lastSyncResult;
  bool notificationAccessGranted = false;
  bool smsPermissionGranted = false;
  AppSettings settings = const AppSettings();
  List<Transaction> transactions = [];
  double todayTotal = 0;
  double weekTotal = 0;
  double monthTotal = 0;
  Map<String, double> monthByCategory = {};
  MonthRange monthRange = MonthRange.current();

  Timer? _importRefreshTimer;
  bool _importRefreshPending = false;

  Future<void> initialize() async {
    settings = await _sync.loadSettings();
    monthRange = MonthRange.current();
    await _refreshPermissionStatus();

    await _sync.startNotificationListener(
      onImported: _scheduleImportRefresh,
    );

    await _sync.startSmsListener(
      onImported: _scheduleImportRefresh,
    );

    if (notificationAccessGranted || smsPermissionGranted) {
      try {
        final result = await _sync.syncAll();
        _applySyncResult(result);
      } catch (e) {
        error = e.toString();
      }
    }

    await refresh();
  }

  Future<void> _scheduleImportRefresh() async {
    _importRefreshPending = true;
    _importRefreshTimer?.cancel();
    _importRefreshTimer = Timer(const Duration(milliseconds: 600), () async {
      if (!_importRefreshPending) {
        return;
      }
      _importRefreshPending = false;
      await _db.purgeIncomingExpenses(MonthRange.current());
      await _db.deduplicateMonth(MonthRange.current());
      await refresh(silent: true);
    });
  }

  void _applySyncResult(SyncResult result) {
    lastSyncResult = result;
    lastImportedCount = result.totalImported;
    syncMessage = _formatSyncMessage(result);
  }

  String _formatSyncMessage(SyncResult result) {
    final month = result.monthLabel.isNotEmpty ? result.monthLabel : monthRange.label;
    final duplicateNote = result.duplicatesRemoved > 0
        ? ' Removed ${result.duplicatesRemoved} duplicate(s).'
        : '';

    if (result.totalImported > 0) {
      return '$month: imported ${result.totalImported} payment(s) '
          '(${result.notificationImported} notifications, ${result.smsImported} SMS). '
          'Scanned ${result.smsScanned} SMS this month.$duplicateNote';
    }

    if (result.duplicatesRemoved > 0) {
      return '$month: removed ${result.duplicatesRemoved} duplicate payment(s).';
    }

    if (result.smsScanned > 0 || result.notificationScanned > 0) {
      return '$month: scanned ${result.smsScanned} SMS and ${result.notificationScanned} notifications. '
          'No new payments found (already imported or not recognized).';
    }

    return '$month: grant notification access and SMS permission, then sync again.';
  }

  Future<void> _refreshPermissionStatus() async {
    notificationAccessGranted = await _sync.hasNotificationPermission();
    smsPermissionGranted = await _sync.hasSmsPermission();
  }

  Future<void> refresh({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      notifyListeners();
    }

    try {
      monthRange = MonthRange.current();
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      final startOfWeek = startOfDay.subtract(Duration(days: now.weekday - 1));

      transactions = await _db.getTransactions(
        start: monthRange.start,
        end: monthRange.endExclusive,
        orderBy: 'sms_date DESC',
      );
      todayTotal = await _db.sumBetween(startOfDay, startOfDay.add(const Duration(days: 1)));
      weekTotal = await _db.sumBetween(startOfWeek, startOfWeek.add(const Duration(days: 7)));
      monthTotal = await _db.sumBetween(monthRange.start, monthRange.endExclusive);
      monthByCategory = await _db.categoryTotalsBetween(monthRange.start, monthRange.endExclusive);
    } catch (e) {
      error = e.toString();
    }

    if (!silent) {
      loading = false;
      notifyListeners();
    } else {
      notifyListeners();
    }
  }

  Future<void> refreshTrackingStatus() async {
    await _refreshPermissionStatus();
    if (notificationAccessGranted) {
      await _sync.startNotificationListener(onImported: _scheduleImportRefresh);
    }
    notifyListeners();
  }

  Future<void> syncCurrentMonth({bool silent = false}) async {
    if (!silent) {
      loading = true;
      error = null;
      syncMessage = null;
      notifyListeners();
    }

    try {
      await _refreshPermissionStatus();

      if (!notificationAccessGranted && !smsPermissionGranted) {
        final smsGranted = await _sync.requestSmsPermission();
        smsPermissionGranted = smsGranted;
        await _refreshPermissionStatus();
      }

      if (!notificationAccessGranted && !smsPermissionGranted) {
        error = 'Enable Notification Access (recommended) or SMS permission in Settings.';
        if (!silent) {
          loading = false;
          notifyListeners();
        }
        return;
      }

      final result = await _sync.syncAll();
      _applySyncResult(result);
      await refresh(silent: silent);
    } catch (e) {
      error = e.toString();
      if (!silent) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> requestNotificationAccess() async {
    await _sync.openNotificationSettings();
    await Future<void>.delayed(const Duration(seconds: 1));
    await _refreshPermissionStatus();
    if (notificationAccessGranted) {
      await _sync.startNotificationListener(onImported: _scheduleImportRefresh);
      await syncCurrentMonth();
    }
    notifyListeners();
  }

  Future<void> requestSmsPermission() async {
    await _sync.requestSmsPermission();
    await _refreshPermissionStatus();
    notifyListeners();
  }

  Future<void> syncAll() => syncCurrentMonth();

  Future<void> clearAllHistory() async {
    loading = true;
    error = null;
    syncMessage = null;
    notifyListeners();

    try {
      await _sync.clearAllHistory();
      lastImportedCount = 0;
      lastSyncResult = null;
      await refresh();
    } catch (e) {
      error = e.toString();
      loading = false;
      notifyListeners();
    }
  }

  Future<void> updateSettings(AppSettings newSettings) async {
    settings = newSettings;
    await _sync.saveSettings(newSettings);
    notifyListeners();
  }

  Future<void> addManual({
    required double amount,
    required String merchant,
    required String category,
  }) async {
    await _sync.addManualTransaction(
      amount: amount,
      merchant: merchant,
      category: category,
    );
    await refresh();
  }

  Future<void> deleteTransaction(int id) async {
    await _db.deleteTransaction(id);
    await refresh();
  }
}
