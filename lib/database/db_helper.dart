import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DBHelper {
  static final DBHelper instance = DBHelper._init();
  static Database? _database;

  DBHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('ncc_attendance.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);
    return await openDatabase(path, version: 2,
        onCreate: _createDB, onUpgrade: _upgradeDB);
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE cadets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        roll_no TEXT NOT NULL UNIQUE,
        platoon TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE attendance (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        cadet_id INTEGER NOT NULL,
        date TEXT NOT NULL,
        class_type TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        selfie_path TEXT,
        FOREIGN KEY (cadet_id) REFERENCES cadets(id)
      )
    ''');

    await _insertSampleCadets(db);
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
          'ALTER TABLE attendance ADD COLUMN selfie_path TEXT');
    }
  }

  Future _insertSampleCadets(Database db) async {
    final cadets = [
      {'name': 'Cadet Arjun Sharma', 'roll_no': 'NCC001', 'platoon': 'A'},
      {'name': 'Cadet Priya Singh', 'roll_no': 'NCC002', 'platoon': 'A'},
      {'name': 'Cadet Rahul Verma', 'roll_no': 'NCC003', 'platoon': 'B'},
      {'name': 'Cadet Sneha Gupta', 'roll_no': 'NCC004', 'platoon': 'B'},
      {'name': 'Cadet Amit Kumar', 'roll_no': 'NCC005', 'platoon': 'A'},
    ];
    for (final cadet in cadets) {
      await db.insert('cadets', cadet);
    }
  }

  Future<List<Map<String, dynamic>>> getAllCadets() async {
    final db = await database;
    return await db.query('cadets', orderBy: 'name ASC');
  }

  Future<int> addCadet(String name, String rollNo, String platoon) async {
    final db = await database;
    return await db.insert('cadets', {
      'name': name,
      'roll_no': rollNo,
      'platoon': platoon,
    });
  }

  Future<int> deleteCadet(int id) async {
    final db = await database;
    await db.delete('attendance', where: 'cadet_id = ?', whereArgs: [id]);
    return await db.delete('cadets', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> saveAttendance(
    List<int> presentCadetIds,
    String date,
    String classType,
  ) async {
    final db = await database;
    await db.delete(
      'attendance',
      where: 'date = ? AND class_type = ?',
      whereArgs: [date, classType],
    );
    final timestamp = DateTime.now().toIso8601String();
    for (final id in presentCadetIds) {
      await db.insert('attendance', {
        'cadet_id': id,
        'date': date,
        'class_type': classType,
        'timestamp': timestamp,
        'selfie_path': null,
      });
    }
  }

  Future<void> saveAttendanceWithSelfies(
    Map<int, String?> cadetSelfieMap,
    String date,
    String classType,
  ) async {
    final db = await database;
    await db.delete(
      'attendance',
      where: 'date = ? AND class_type = ?',
      whereArgs: [date, classType],
    );
    final timestamp = DateTime.now().toIso8601String();
    for (final entry in cadetSelfieMap.entries) {
      await db.insert('attendance', {
        'cadet_id': entry.key,
        'date': date,
        'class_type': classType,
        'timestamp': timestamp,
        'selfie_path': entry.value,
      });
    }
  }

  Future<void> updateSelfiePath(
      int cadetId, String date, String classType, String path) async {
    final db = await database;
    await db.update(
      'attendance',
      {'selfie_path': path},
      where: 'cadet_id = ? AND date = ? AND class_type = ?',
      whereArgs: [cadetId, date, classType],
    );
  }

  Future<List<Map<String, dynamic>>> getAttendanceByDate(String date) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT c.name, c.roll_no, c.platoon, a.class_type,
             a.timestamp, a.selfie_path, a.cadet_id
      FROM attendance a
      JOIN cadets c ON a.cadet_id = c.id
      WHERE a.date = ?
      ORDER BY a.class_type, c.name
    ''', [date]);
  }

  Future<List<Map<String, dynamic>>> getAttendancePercent() async {
    final db = await database;
    final total = await db.rawQuery(
      'SELECT COUNT(*) as count FROM attendance GROUP BY date, class_type',
    );
    final totalSessions = total.length;
    if (totalSessions == 0) return [];

    return await db.rawQuery('''
      SELECT
        c.name,
        c.roll_no,
        COUNT(a.id) as present,
        ROUND(COUNT(a.id) * 100.0 / ?, 1) as percentage
      FROM cadets c
      LEFT JOIN attendance a ON c.id = a.cadet_id
      GROUP BY c.id
      ORDER BY percentage DESC
    ''', [totalSessions]);
  }

  Future<List<Map<String, dynamic>>> getPresentCadetIds(
    String date,
    String classType,
  ) async {
    final db = await database;
    return await db.query(
      'attendance',
      columns: ['cadet_id', 'selfie_path'],
      where: 'date = ? AND class_type = ?',
      whereArgs: [date, classType],
    );
  }

  Future<Map<String, dynamic>> importCadetsFromCSV(
      List<List<dynamic>> rows) async {
    int added = 0;
    int skipped = 0;
    final db = await database;

    for (int i = 1; i < rows.length; i++) {
      final row = rows[i];
      if (row.length < 2) continue;

      final name = row[0].toString().trim();
      final rollNo = row[1].toString().trim();
      final platoon = row.length >= 3 ? row[2].toString().trim() : '';

      if (name.isEmpty || rollNo.isEmpty) continue;

      try {
        await db.insert('cadets', {
          'name': name,
          'roll_no': rollNo,
          'platoon': platoon,
        });
        added++;
      } catch (e) {
        skipped++;
      }
    }
    return {'added': added, 'skipped': skipped};
  }

  Future<void> closeDB() async {
    final db = await database;
    db.close();
  }
}