import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart' hide Transaction;

import '../models/transaction.dart';
import '../utils/month_range.dart';
import '../utils/payment_dedupe.dart';
import 'payment_parser.dart';

class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) {
      return _db!;
    }
    _db = await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'upi_tracker.db');

    return openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await _createSchema(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE transactions ADD COLUMN detail_text TEXT NOT NULL DEFAULT \'\'',
          );
          await db.execute('ALTER TABLE transactions ADD COLUMN reference TEXT');
        }
      },
    );
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount REAL NOT NULL,
        merchant TEXT NOT NULL,
        category TEXT NOT NULL,
        raw_sms TEXT NOT NULL,
        detail_text TEXT NOT NULL DEFAULT '',
        reference TEXT,
        sms_date INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        source TEXT NOT NULL,
        is_expense INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE UNIQUE INDEX idx_raw_sms ON transactions(raw_sms)',
    );
  }

  Future<bool> existsByDedupeKey(String key) async {
    final db = await database;
    final rows = await db.query(
      'transactions',
      where: 'raw_sms = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<bool> existsBySmsBody(String body) async {
    final normalized = PaymentDedupe.normalizeSmsBody(body);
    if (normalized.isEmpty) {
      return false;
    }
    final db = await database;
    final rows = await db.query(
      'transactions',
      where: 'source = ?',
      whereArgs: ['sms'],
    );
    for (final row in rows) {
      final existing = row['detail_text'] as String? ?? '';
      if (PaymentDedupe.normalizeSmsBody(existing) == normalized) {
        return true;
      }
    }
    return false;
  }

  /// Detects the same real payment (any source, any prior sync).
  Future<bool> existsSimilarPayment({
    required double amount,
    required DateTime date,
    String? merchant,
    String? reference,
    String? source,
    String? detailText,
    Duration window = const Duration(hours: 26),
  }) async {
    final db = await database;
    final candidate = Transaction(
      amount: amount,
      merchant: merchant ?? '',
      category: '',
      rawSms: '',
      detailText: detailText ?? '',
      reference: reference,
      smsDate: date,
      createdAt: date,
      source: source ?? '',
      isExpense: true,
    );

    final ref = reference?.trim();
    if (ref != null && ref.isNotEmpty) {
      final refRows = await db.query(
        'transactions',
        where: 'reference = ?',
        whereArgs: [ref],
        limit: 1,
      );
      if (refRows.isNotEmpty) {
        return true;
      }
    }

    final start = date.millisecondsSinceEpoch - window.inMilliseconds;
    final end = date.millisecondsSinceEpoch + window.inMilliseconds;
    final nearRows = await db.query(
      'transactions',
      where: 'amount = ? AND sms_date >= ? AND sms_date <= ?',
      whereArgs: [amount, start, end],
    );
    for (final row in nearRows) {
      if (PaymentDedupe.areDuplicates(candidate, Transaction.fromMap(row))) {
        return true;
      }
    }

    return false;
  }

  /// Removes duplicate rows for the month, keeping the richest single record per payment.
  Future<int> deduplicateMonth(MonthRange range) async {
    var transactions = await getTransactions(
      start: range.start,
      end: range.endExclusive,
      orderBy: 'sms_date ASC',
    );

    int removed = 0;
    final groups = <String, List<Transaction>>{};
    for (final transaction in transactions) {
      final key = PaymentDedupe.groupKey(transaction);
      groups.putIfAbsent(key, () => []).add(transaction);
    }

    for (final group in groups.values) {
      if (group.length <= 1) {
        continue;
      }
      group.sort((a, b) => PaymentDedupe.keeperScore(b).compareTo(PaymentDedupe.keeperScore(a)));
      final keeper = group.first;
      for (final duplicate in group.skip(1)) {
        if (duplicate.id != null && duplicate.id != keeper.id) {
          await deleteTransaction(duplicate.id!);
          removed++;
        }
      }
    }

    transactions = await getTransactions(
      start: range.start,
      end: range.endExclusive,
      orderBy: 'sms_date ASC',
    );

    final toDelete = <int>{};
    for (var i = 0; i < transactions.length; i++) {
      for (var j = i + 1; j < transactions.length; j++) {
        if (toDelete.contains(i) || toDelete.contains(j)) {
          continue;
        }
        final left = transactions[i];
        final right = transactions[j];
        if (PaymentDedupe.areDuplicates(left, right)) {
          final dropIndex =
              PaymentDedupe.keeperScore(left) >= PaymentDedupe.keeperScore(right) ? j : i;
          toDelete.add(dropIndex);
        }
      }
    }

    for (final index in toDelete) {
      final id = transactions[index].id;
      if (id != null) {
        await deleteTransaction(id);
        removed++;
      }
    }

    return removed;
  }

  /// Removes rows that are incoming money (receiver side) wrongly stored as expenses.
  Future<int> purgeIncomingExpenses(MonthRange range) async {
    final transactions = await getTransactions(
      start: range.start,
      end: range.endExclusive,
    );

    int removed = 0;
    for (final transaction in transactions) {
      final detail = transaction.detailText;
      final shouldRemove = !transaction.isExpense ||
          PaymentParser.isIncomingPayment(detail) ||
          !PaymentParser.isOutgoingPayment(detail);

      if (shouldRemove && transaction.id != null) {
        await deleteTransaction(transaction.id!);
        removed++;
      }
    }

    return removed;
  }

  Future<void> deleteOutsideMonth(MonthRange range) async {
    final db = await database;
    await db.delete(
      'transactions',
      where: 'sms_date < ? OR sms_date >= ?',
      whereArgs: [range.start.millisecondsSinceEpoch, range.endExclusive.millisecondsSinceEpoch],
    );
  }

  Future<void> clearAllTransactions() async {
    final db = await database;
    await db.delete('transactions');
  }

  Future<int> insertTransaction(Transaction transaction) async {
    final db = await database;
    return db.insert(
      'transactions',
      transaction.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<Transaction>> getTransactions({
    DateTime? start,
    DateTime? end,
    String? search,
    String? orderBy = 'sms_date DESC',
  }) async {
    final db = await database;
    final where = <String>[];
    final args = <Object>[];

    if (start != null) {
      where.add('sms_date >= ?');
      args.add(start.millisecondsSinceEpoch);
    }
    if (end != null) {
      where.add('sms_date < ?');
      args.add(end.millisecondsSinceEpoch);
    }
    if (search != null && search.trim().isNotEmpty) {
      where.add(
        '(merchant LIKE ? OR category LIKE ? OR detail_text LIKE ? OR reference LIKE ? OR raw_sms LIKE ?)',
      );
      final q = '%${search.trim()}%';
      args.addAll([q, q, q, q, q]);
    }

    final rows = await db.query(
      'transactions',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: orderBy,
    );

    return rows.map(Transaction.fromMap).toList();
  }

  Future<double> sumBetween(DateTime start, DateTime end) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT SUM(amount) as total FROM transactions WHERE is_expense = 1 AND sms_date >= ? AND sms_date < ?',
      [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
    );
    final total = result.first['total'];
    if (total == null) {
      return 0;
    }
    return (total as num).toDouble();
  }

  Future<Map<String, double>> categoryTotalsBetween(
    DateTime start,
    DateTime end,
  ) async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT category, SUM(amount) as total FROM transactions WHERE is_expense = 1 AND sms_date >= ? AND sms_date < ? GROUP BY category ORDER BY total DESC',
      [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
    );

    final map = <String, double>{};
    for (final row in rows) {
      map[row['category'] as String] = (row['total'] as num).toDouble();
    }
    return map;
  }

  Future<int> deleteTransaction(int id) async {
    final db = await database;
    return db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }
}
