/// Восстановление дат записей истории, сделанных до синхронизации часов.
///
/// Наблюдение на реальном датчике: без синхронизации часы стартуют
/// с 2021-01-01 00:00 UTC, записи пишутся раз в ~60 с независимо от часов,
/// а после синхронизации метки времени скачком переходят к реальному времени.
///
/// Если в журнале (в порядке адресов) за серией «несинхронизированных»
/// записей сразу следует запись с правдоподобным временем, сдвиг часов
/// оценивается как `first_synced - interval - last_unsynced`, и вся серия
/// (до предыдущего скачка назад, то есть перезапуска) сдвигается на него.
/// Точность — порядка одного интервала записи. Серии, за которыми нет
/// синхронизированной записи, не трогаются.
library;

/// Метки раньше этой границы считаются показаниями несинхронизированных часов.
const int unsyncedBefore = 1640995200; // 2022-01-01T00:00:00Z

/// Возвращает для каждой записи исправленную метку (секунды UTC) или `null`,
/// если метку исправить нельзя или не нужно.
List<int?> restoreTimes(
  List<int> deviceTs, {
  int intervalSeconds = 60,
  int? nowUtcSeconds,
}) {
  final now =
      nowUtcSeconds ?? DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
  bool unsynced(int t) => t < unsyncedBefore;
  bool plausible(int t) => t >= unsyncedBefore && t <= now + 86400;

  final out = List<int?>.filled(deviceTs.length, null);
  var i = 0;
  while (i < deviceTs.length) {
    if (!unsynced(deviceTs[i])) {
      i++;
      continue;
    }
    // Серия несинхронизированных записей без скачков назад.
    final start = i;
    while (i + 1 < deviceTs.length &&
        unsynced(deviceTs[i + 1]) &&
        deviceTs[i + 1] >= deviceTs[i]) {
      i++;
    }
    final end = i;
    final next = end + 1;
    if (next < deviceTs.length && plausible(deviceTs[next])) {
      final offset = deviceTs[next] - intervalSeconds - deviceTs[end];
      if (offset > 0) {
        for (var k = start; k <= end; k++) {
          out[k] = deviceTs[k] + offset;
        }
      }
    }
    i = end + 1;
  }
  return out;
}
