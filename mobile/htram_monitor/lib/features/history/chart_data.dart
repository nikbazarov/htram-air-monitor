import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';

import '../../data/models.dart';

/// Готовит точки графика: прореживает до [maxPoints] усреднением по
/// временным корзинам и вставляет разрывы там, где данных не было дольше
/// [gap]. Пропуски связи не заполняются вымышленными значениями.
///
/// Если заданы [minX] и [maxX] (мс), берётся только этот участок и по одной
/// соседней точке с каждой стороны, чтобы линия доходила до края. Корзины
/// считаются от видимого участка: при увеличении проявляются подробности.
List<FlSpot> buildSpots(
  List<Measurement> data,
  double Function(Measurement) value, {
  int? minX,
  int? maxX,
  int maxPoints = 400,
  Duration gap = const Duration(minutes: 5),
}) {
  if (data.isEmpty) return const [];
  int ms(int i) => data[i].timeUtc.millisecondsSinceEpoch;
  int lowerBound(int t) {
    var lo = 0, hi = data.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      ms(mid) < t ? lo = mid + 1 : hi = mid;
    }
    return lo;
  }

  final start = minX == null ? 0 : math.max(0, lowerBound(minX) - 1);
  final end = maxX == null
      ? data.length
      : math.min(data.length, lowerBound(maxX + 1) + 1);
  if (start >= end) return const [];

  final first = minX ?? ms(start);
  final span = (maxX ?? ms(end - 1)) - first;
  final bucketMs = span <= 0 ? 1 : (span / maxPoints).ceil();
  final gapMs = math.max(gap.inMilliseconds, bucketMs * 2);

  final out = <FlSpot>[];
  double? prevX;
  int? bucket;
  var sumX = 0.0, sumY = 0.0;
  var n = 0;

  void flush() {
    if (n == 0) return;
    final x = sumX / n;
    if (prevX != null && x - prevX! > gapMs) out.add(FlSpot.nullSpot);
    out.add(FlSpot(x, sumY / n));
    prevX = x;
    sumX = sumY = 0;
    n = 0;
  }

  for (var i = start; i < end; i++) {
    final t = ms(i);
    final b = ((t - first) / bucketMs).floor();
    if (b != bucket) {
      flush();
      bucket = b;
    }
    sumX += t;
    sumY += value(data[i]);
    n++;
  }
  flush();
  return out;
}

/// Ось значений: круглые границы и шаг.
typedef ValueAxis = ({double min, double max, double step});

/// Подбирает ось под данные. [minSpan] не даёт растянуть на всю высоту
/// колебание в один шаг датчика (CO₂ он округляет до 50 ppm).
ValueAxis valueAxis(Iterable<double> values, {required double minSpan}) {
  var lo = values.reduce(math.min), hi = values.reduce(math.max);
  if (hi - lo < minSpan) {
    final mid = (lo + hi) / 2;
    lo = mid - minSpan / 2;
    hi = mid + minSpan / 2;
  }
  final raw = (hi - lo) / 4;
  final pow10 = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = math.max(
    1.0,
    [1, 2, 5, 10].map((k) => k * pow10).firstWhere((s) => s >= raw * 0.999),
  );
  return (
    min: (lo / step).floor() * step,
    max: (hi / step).ceil() * step,
    step: step,
  );
}

const _minute = 60000;
const _hour = 60 * _minute;
const _day = 24 * _hour;

/// Шаг подписей времени (мс), чтобы на участке было не больше шести меток.
double timeStep(num spanMs) {
  const steps = [
    _minute, 2 * _minute, 5 * _minute, 10 * _minute, 15 * _minute, //
    30 * _minute, _hour, 2 * _hour, 3 * _hour, 6 * _hour, 12 * _hour,
    _day, 2 * _day, 7 * _day, 14 * _day, 30 * _day, 90 * _day, 365 * _day,
  ];
  return steps
      .firstWhere((s) => spanMs / s <= 6, orElse: () => steps.last)
      .toDouble();
}
