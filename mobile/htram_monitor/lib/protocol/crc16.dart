/// CRC-16/BUYPASS: полином 0x8005, initial 0, без отражения, big-endian.
///
/// Справочные реализации (web/app.js, air_monitor.py) содержат таблицу с
/// опечаткой в индексах 68–71 (0x0178… вместо 0x0198…). С ней датчик молча
/// игнорирует часть команд, в том числе чтение истории с адреса 0x201C00,
/// поэтому выгрузка обрывалась на 896 записях. Здесь таблица вычисляется;
/// проверено на реальном датчике 2026-12-30.
library;

final List<int> _table = List<int>.generate(256, (i) {
  var c = i << 8;
  for (var k = 0; k < 8; k++) {
    c = (c & 0x8000) != 0 ? (c << 1) ^ 0x8005 : c << 1;
  }
  return c & 0xFFFF;
}, growable: false);

int crc16(List<int> data) {
  var crc = 0;
  for (final b in data) {
    crc = ((crc << 8) ^ _table[((crc >> 8) ^ b) & 0xFF]) & 0xFFFF;
  }
  return crc;
}
