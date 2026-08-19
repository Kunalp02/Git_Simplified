import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/sync_result.dart';
import '../models/transaction.dart';
import '../services/database_service.dart';
import '../services/sync_service.dart';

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

  Future<void> initialize() async {
    settings = await _sync.loadSettings();
    await _refreshPermissionStatus();

    await _sync.startNotificationListener(
      onImported: () => refresh(silent: true),
    );

    await _sync.startSmsListener(
      onImported: () => refresh(silent: true),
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

  void _applySyncResult(SyncResult result) {
    lastSyncResult = result;
    lastImportedCount = result.totalImported;
    syncMessage = _formatSyncMessage(result);
  }

  String _formatSyncMessage(SyncResult result) {
    if (result.totalImported > 0) {
      return 'Imported ${result.totalImported} payment(s): '
          '${result.notificationImported} from notifications, ${result.smsImported} from SMS.';
    }

    if (result.smsScanned > 0 || result.notificationScanned > 0) {
      return 'Sync complete. Scanned ${result.notificationScanned} notifications and '
          '${result.smsScanned} SMS — no new payments found (already imported or not recognized).';
    }

    return 'Sync complete. Grant notification access or SMS permission if nothing was scanned.';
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
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      final startOfWeek = startOfDay.subtract(Duration(days: now.weekday - 1));
      final endOfWeek = startOfWeek.add(const Duration(days: 7));
      final startOfMonth = DateTime(now.year, now.month, 1);
      final startOfNextMonth = DateTime(now.year, now.month + 1, 1);

      transactions = await _db.getTransactions();
      todayTotal = await _db.sumBetween(startOfDay, startOfDay.add(const Duration(days: 1)));
      weekTotal = await _db.sumBetween(startOfWeek, endOfWeek);
      monthTotal = await _db.sumBetween(startOfMonth, startOfNextMonth);
      monthByCategory = await _db.categoryTotalsBetween(startOfMonth, startOfNextMonth);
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
      await _sync.startNotificationListener(onImported: () => refresh(silent: true));
    }
    notifyListeners();
  }

  Future<void> requestNotificationAccess() async {
    await _sync.openNotificationSettings();
    await Future<void>.delayed(const Duration(seconds: 1));
    await _refreshPermissionStatus();
    if (notificationAccessGranted) {
      await _sync.startNotificationListener(onImported: () => refresh(silent: true));
      await syncAll();
    }
    notifyListeners();
  }

  Future<void> requestSmsPermission() async {
    await _sync.requestSmsPermission();
    await _refreshPermissionStatus();
    notifyListeners();
  }

  Future<void> syncAll() async {
    loading = true;
    error = null;
    syncMessage = null;
    notifyListeners();

    try {
      await _refreshPermissionStatus();

      if (!notificationAccessGranted && !smsPermissionGranted) {
        final smsGranted = await _sync.requestSmsPermission();
        smsPermissionGranted = smsGranted;
        await _refreshPermissionStatus();
      }

      if (!notificationAccessGranted && !smsPermissionGranted) {
        error = 'Enable Notification Access (recommended) or SMS permission in Settings.';
        loading = false;
        notifyListeners();
        return;
      }

      final result = await _sync.syncAll();
      _applySyncResult(result);
      await refresh();
    } catch (e) {
      error = e.toString();
      loading = false;
      notifyListeners();
    }
  }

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
