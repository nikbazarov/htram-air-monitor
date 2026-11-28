import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Локальное хранилище SQLite. Время хранится в UTC (мс с эпохи).
///
/// Дедупликация: уникальный ключ `(device_id, source, ts)`. Для истории
/// метка времени записи датчика уникальна в пределах устройства, поэтому
/// повторная выгрузка не создаёт дубликатов. Live и history не смешиваются:
/// источник — часть ключа и есть в каждой строке.
class Storage {
  Storage._(this._db);

  final Database _db;

  static Future<Storage> open({String? path}) async {
    final dbPath = path ?? p.join(await getDatabasesPath(), 'htram.db');
    final db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE measurements (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            device_id TEXT NOT NULL,
            ts INTEGER NOT NULL,
            source TEXT NOT NULL,
            co2 INTEGER NOT NULL,
            temperature INTEGER NOT NULL,
            humidity INTEGER NOT NULL,
            battery INTEGER,
            charging INTEGER
          )''');
        await db.execute(
          'CREATE UNIQUE INDEX ux_measurements '
          'ON measurements(device_id, source, ts)',
        );
        await db.execute('CREATE INDEX ix_measurements_ts ON measurements(ts)');
        await db.execute('''
          CREATE TABLE devices (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            alias TEXT,
            last_connected INTEGER
          )''');
        await db.execute(
          'CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT)',
        );
      },
    );
    return Storage._(db);
  }

  Future<void> close() => _db.close();

  // ---- measurements ----

  Future<void> insertLive(Measurement m) => _db.insert(
    'measurements',
    m.toRow(),
    conflictAlgorithm: ConflictAlgorithm.ignore,
  );

  /// Возвращает число действительно новых записей.
  Future<int> insertHistory(List<Measurement> list) async {
    if (list.isEmpty) return 0;
    return _db.transaction((txn) async {
      var added = 0;
      for (final m in list) {
        final id = await txn.insert(
          'measurements',
          m.toRow(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
        if (id > 0) added++;
      }
      return added;
    });
  }

  Future<List<Measurement>> measurements({
    String? deviceId,
    DateTime? fromUtc,
    DateTime? toUtc,
    MeasurementSource? source,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (deviceId != null) {
      where.add('device_id = ?');
      args.add(deviceId);
    }
    if (fromUtc != null) {
      where.add('ts >= ?');
      args.add(fromUtc.millisecondsSinceEpoch);
    }
    if (toUtc != null) {
      where.add('ts <= ?');
      args.add(toUtc.millisecondsSinceEpoch);
    }
    if (source != null) {
      where.add('source = ?');
      args.add(source.name);
    }
    final rows = await _db.query(
      'measurements',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args,
      orderBy: 'ts ASC',
    );
    return rows.map(Measurement.fromRow).toList();
  }

  Future<({int live, int history})> counts() async {
    final rows = await _db.rawQuery(
      'SELECT source, COUNT(*) AS c FROM measurements GROUP BY source',
    );
    var live = 0, history = 0;
    for (final r in rows) {
      if (r['source'] == 'live') live = r['c']! as int;
      if (r['source'] == 'history') history = r['c']! as int;
    }
    return (live: live, history: history);
  }

  Future<void> deleteAllMeasurements() => _db.delete('measurements');

  // ---- devices ----

  Future<void> upsertDevice(String id, String name) async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final n = await _db.update(
      'devices',
      {'name': name, 'last_connected': now},
      where: 'id = ?',
      whereArgs: [id],
    );
    if (n == 0) {
      await _db.insert('devices', {
        'id': id,
        'name': name,
        'last_connected': now,
      });
    }
  }

  Future<void> setDeviceAlias(String id, String? alias) =>
      _db.update('devices', {'alias': alias}, where: 'id = ?', whereArgs: [id]);

  Future<void> deleteDevice(String id) =>
      _db.delete('devices', where: 'id = ?', whereArgs: [id]);

  Future<List<SavedDevice>> devices() async {
    final rows = await _db.query('devices', orderBy: 'last_connected DESC');
    return [
      for (final r in rows)
        SavedDevice(
          id: r['id']! as String,
          name: r['name']! as String,
          alias: r['alias'] as String?,
          lastConnectedUtc: r['last_connected'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(
                  r['last_connected']! as int,
                  isUtc: true,
                ),
        ),
    ];
  }

  // ---- settings ----

  Future<String?> getSetting(String key) async {
    final r = await _db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return r.isEmpty ? null : r.first['value'] as String?;
  }

  Future<void> setSetting(String key, String? value) => _db.insert('settings', {
    'key': key,
    'value': value,
  }, conflictAlgorithm: ConflictAlgorithm.replace);
}
