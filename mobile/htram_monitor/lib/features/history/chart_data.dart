import 'package:fl_chart/fl_chart.dart';

import '../../data/models.dart';

/// Готовит точки графика: прореживает до [maxPoints] усреднением по
/// временным корзинам и вставляет разрывы там, где данных не было дольше
/// [gap]. Пропуски связи не заполняются вымышленными значениями.
List<FlSpot> buildSpots(
  List<Measurement> data,
  double Function(Measurement) value, {
  int maxPoints = 800,
  Duration gap = const Duration(minutes: 5),
}) {
  if (data.isEmpty) return const [];
  final first = data.first.timeUtc.millisecondsSinceEpoch;
  final last = data.last.timeUtc.millisecondsSinceEpoch;
  final span = last - first;
  final bucketMs = span <= 0 ? 1 : (span / maxPoints).ceil();
  final gapMs = gap.inMilliseconds > bucketMs * 2
      ? gap.inMilliseconds
      : bucketMs * 2;

  final out = <FlSpot>[];
  int? prevX;
  var bucket = -1;
  var sumX = 0.0, sumY = 0.0;
  var n = 0;

  void flush() {
    if (n == 0) return;
    final x = sumX / n;
    if (prevX != null && x - prevX! > gapMs) out.add(FlSpot.nullSpot);
    out.add(FlSpot(x, sumY / n));
    prevX = x.round();
    sumX = sumY = 0;
    n = 0;
  }

  for (final m in data) {
    final t = m.timeUtc.millisecondsSinceEpoch;
    final b = (t - first) ~/ bucketMs;
    if (b != bucket) {
      flush();
      bucket = b;
    }
    sumX += t;
    sumY += value(m);
    n++;
  }
  flush();
  return out;
}
