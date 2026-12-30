import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Локальное хранилище SQLite. Время хранится в UTC (мс с эпохи).
///
/// Дедупликация истории: уникальный ключ `(device_id, source, device_ts)`,
/// где `device_ts` — исходная метка часов датчика. Она не меняется при
/// восстановлении даты (`ts` может быть пересчитан, `time_restored = 1`),
/// поэтому повторная выгрузка не создаёт дубликатов. У live-записей
/// `device_ts` пуст. Live и history не смешиваются: источник есть в каждой
/// строке.
class Storage {
  Storage._(this._db);

  final Database _db;

  static Future<Storage> open({String? path}) async {
    final dbPath = path ?? p.join(await getDatabasesPath(), 'htram.db');
    final db = await openDatabase(
      dbPath,
      version: 2,
      onUpgrade: (db, from, to) async {
        if (from < 2) {
          await db.execute(
            'ALTER TABLE measurements ADD COLUMN device_ts INTEGER',
          );
          await db.execute(
            'ALTER TABLE measurements ADD COLUMN time_restored INTEGER '
            'NOT NULL DEFAULT 0',
          );
          await db.execute(
            "UPDATE measurements SET device_ts = ts / 1000 "
            "WHERE source = 'history'",
          );
          await db.execute('DROP INDEX IF EXISTS ux_measurements');
          await db.execute(_uniqueIndex);
        }
      },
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
            charging INTEGER,
            device_ts INTEGER,
            time_restored INTEGER NOT NULL DEFAULT 0
          )''');
        await db.execute(_uniqueIndex);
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

  /// Ключ настройки: место в памяти датчика, до которого она прочитана.
  static const historyPositionKey = 'history_pos_';

  /// То же условие, что [Measurement.isPlausible].
  static const _plausible =
      '(co2 > 0 AND co2 < 60000 AND temperature > -100 AND humidity <= 100)';

  static const _uniqueIndex =
      'CREATE UNIQUE INDEX ux_measurements '
      'ON measurements(device_id, source, device_ts)';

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

  /// Записывает восстановленные даты истории: `deviceTs` (с) → дата UTC.
  /// Возвращает число изменённых строк.
  Future<int> applyRestoredTimes(
    String deviceId,
    Map<int, DateTime> restored,
  ) async {
    if (restored.isEmpty) return 0;
    return _db.transaction((txn) async {
      var changed = 0;
      for (final e in restored.entries) {
        final ms = e.value.millisecondsSinceEpoch;
        changed += await txn.rawUpdate(
          'UPDATE measurements SET ts = ?, time_restored = 1 '
          "WHERE device_id = ? AND source = 'history' AND device_ts = ? "
          'AND (ts != ? OR time_restored = 0)',
          [ms, deviceId, e.key, ms],
        );
      }
      return changed;
    });
  }

  /// Время самой свежей записи с учётом фильтров.
  Future<DateTime?> latestTime({
    String? deviceId,
    MeasurementSource? source,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (deviceId != null) {
      where.add('device_id = ?');
      args.add(deviceId);
    }
    if (source != null) {
      where.add('source = ?');
      args.add(source.name);
    }
    final r = await _db.rawQuery(
      'SELECT MAX(ts) AS t FROM measurements'
      '${where.isEmpty ? '' : ' WHERE ${where.join(' AND ')}'}',
      args,
    );
    final t = r.first['t'] as int?;
    return t == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(t, isUtc: true);
  }

  Future<List<Measurement>> measurements({
    String? deviceId,
    DateTime? fromUtc,
    DateTime? toUtc,
    MeasurementSource? source,
  }) async {
    final where = <String>[_plausible];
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
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'ts ASC',
    );
    return rows.map(Measurement.fromRow).toList();
  }

  /// Средние значения по корзинам [bucket] начиная с [fromUtc].
  Future<List<SeriesPoint>> series({
    required String deviceId,
    required DateTime fromUtc,
    required Duration bucket,
  }) async {
    final rows = await _db.rawQuery(
      'SELECT AVG(ts) AS t, AVG(co2) AS c, AVG(temperature) AS d, '
      'AVG(humidity) AS h FROM measurements '
      'WHERE device_id = ? AND ts >= ? AND ts <= ? AND $_plausible '
      'GROUP BY ts / ? ORDER BY t',
      [
        deviceId,
        fromUtc.millisecondsSinceEpoch,
        DateTime.now().millisecondsSinceEpoch,
        bucket.inMilliseconds,
      ],
    );
    return [
      for (final r in rows)
        SeriesPoint(
          r['t']! as double,
          r['c']! as double,
          r['d']! as double,
          r['h']! as double,
        ),
    ];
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

  /// Вместе с измерениями забывает и место, до которого прочитана память
  /// датчика, иначе удалённое нельзя было бы загрузить снова.
  Future<void> deleteAllMeasurements() => _db.transaction((txn) async {
    await txn.delete('measurements');
    await txn.delete(
      'settings',
      where: 'key LIKE ?',
      whereArgs: ['$historyPositionKey%'],
    );
  });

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
