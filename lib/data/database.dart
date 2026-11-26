import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Local-only storage. Nothing leaves the device.
class AppDatabase {
  AppDatabase._(this._db);
  final Database _db;

  static Future<AppDatabase> open() async {
    final path = p.join(await getDatabasesPath(), 'bodyscale.db');
    final db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
        CREATE TABLE profiles (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          sex INTEGER NOT NULL,
          birth_date INTEGER NOT NULL,
          height_cm INTEGER NOT NULL,
          activity INTEGER NOT NULL,
          scale_user_id INTEGER NOT NULL UNIQUE,
          waist_cm REAL,
          thigh_cm REAL,
          circumferences_date INTEGER
        )''');
        await db.execute('''
        CREATE TABLE measurements (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          profile_id INTEGER NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
          taken_at INTEGER NOT NULL,
          weight_kg REAL NOT NULL,
          impedances TEXT NOT NULL,
          source INTEGER NOT NULL,
          reused_impedance INTEGER NOT NULL DEFAULT 0,
          UNIQUE(profile_id, taken_at)
        )''');
        await db.execute('CREATE INDEX idx_meas_profile_time ON measurements(profile_id, taken_at)');
      },
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
    );
    // Remove copies saved by earlier versions (same result resent by the scale).
    await db.execute('''
      DELETE FROM measurements WHERE id IN (
        SELECT b.id FROM measurements a JOIN measurements b
          ON a.profile_id = b.profile_id AND b.taken_at > a.taken_at AND b.taken_at - a.taken_at < 180000
         AND abs(a.weight_kg - b.weight_kg) < 0.06 AND a.impedances = b.impedances)''');
    return AppDatabase._(db);
  }

  // Profiles
  Future<List<Profile>> profiles() async => (await _db.query('profiles', orderBy: 'id')).map(Profile.fromRow).toList();

  Future<Profile> saveProfile(Profile p) async {
    final row = p.toRow()..remove('id');
    if (p.id == null) {
      final id = await _db.insert('profiles', row);
      return p.copyWith(id: id);
    }
    await _db.update('profiles', row, where: 'id = ?', whereArgs: [p.id]);
    return p;
  }

  Future<void> deleteProfile(int id) => _db.delete('profiles', where: 'id = ?', whereArgs: [id]);

  /// Next free scale user id (1-based, unique per profile).
  Future<int> nextScaleUserId() async {
    final r = await _db.rawQuery('SELECT COALESCE(MAX(scale_user_id), 0) + 1 AS n FROM profiles');
    return r.first['n'] as int;
  }

  // Measurements
  Future<List<StoredMeasurement>> measurements(int profileId, {int? limit}) async => (await _db.query(
    'measurements',
    where: 'profile_id = ?',
    whereArgs: [profileId],
    orderBy: 'taken_at DESC',
    limit: limit,
  )).map(StoredMeasurement.fromRow).toList();

  /// Inserts unless an identical record (same profile and timestamp) exists.
  Future<StoredMeasurement> saveMeasurement(StoredMeasurement m) async {
    final row = m.toRow()..remove('id');
    final id = await _db.insert('measurements', row, conflictAlgorithm: ConflictAlgorithm.ignore);
    return StoredMeasurement(
      id: id == 0 ? null : id,
      profileId: m.profileId,
      takenAt: m.takenAt,
      weightKg: m.weightKg,
      impedances: m.impedances,
      source: m.source,
      reusedImpedance: m.reusedImpedance,
    );
  }

  Future<void> deleteMeasurement(int id) => _db.delete('measurements', where: 'id = ?', whereArgs: [id]);
}
