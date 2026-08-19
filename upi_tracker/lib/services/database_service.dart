import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart' hide Transaction;

import '../models/transaction.dart';
import '../utils/month_range.dart';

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

  /// Prevents the same real payment from SMS + notification appearing twice.
  Future<bool> existsPaymentDuplicate(
    double amount,
    DateTime date,
    {required String importingSource,
    String? merchant,
    Duration window = const Duration(minutes: 10),
  }) async {
    final db = await database;
    final start = date.millisecondsSinceEpoch - window.inMilliseconds;
    final end = date.millisecondsSinceEpoch + window.inMilliseconds;

    final rows = await db.query(
      'transactions',
      where: 'amount = ? AND sms_date >= ? AND sms_date <= ? AND source != ?',
      whereArgs: [amount, start, end, importingSource],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      return true;
    }

    if (merchant != null &&
        merchant.trim().isNotEmpty &&
        merchant != 'Unknown merchant') {
      final merchantRows = await db.query(
        'transactions',
        where: 'amount = ? AND merchant = ? AND sms_date >= ? AND sms_date <= ?',
        whereArgs: [amount, merchant, start, end],
        limit: 1,
      );
      return merchantRows.isNotEmpty;
    }

    return false;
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
