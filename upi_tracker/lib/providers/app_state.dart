import 'package:flutter/foundation.dart';

import '../models/app_settings.dart';
import '../models/transaction.dart';
import '../services/database_service.dart';
import '../services/sms_sync_service.dart';

class AppState extends ChangeNotifier {
  final DatabaseService _db = DatabaseService.instance;
  final SmsSyncService _sync = SmsSyncService.instance;

  bool loading = false;
  String? error;
  int lastImportedCount = 0;
  AppSettings settings = const AppSettings();
  List<Transaction> transactions = [];
  double todayTotal = 0;
  double weekTotal = 0;
  double monthTotal = 0;
  Map<String, double> monthByCategory = {};

  Future<void> initialize() async {
    settings = await _sync.loadSettings();
    if (await _sync.hasSmsPermission()) {
      try {
        lastImportedCount = await _sync.syncSms();
      } catch (e) {
        error = e.toString();
      }
    }
    await refresh();
  }

  Future<void> refresh() async {
    loading = true;
    error = null;
    notifyListeners();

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

    loading = false;
    notifyListeners();
  }

  Future<void> syncSms() async {
    loading = true;
    error = null;
    notifyListeners();

    try {
      final granted = await _sync.requestSmsPermission();
      if (!granted) {
        error = 'SMS permission is required to auto-track UPI payments.';
        loading = false;
        notifyListeners();
        return;
      }

      lastImportedCount = await _sync.syncSms();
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
