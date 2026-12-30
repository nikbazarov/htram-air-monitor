import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../common.dart';
import 'chart_data.dart';
import 'metric.dart';

/// Мини-график за последние сутки: ось времени всегда полная, пропуски
/// остаются пустыми. Подпись даёт масштаб: наименьшее и наибольшее значение.
class Sparkline extends StatelessWidget {
  const Sparkline({
    super.key,
    required this.points,
    required this.metric,
    this.height = 40,
  });

  static const period = Duration(hours: 24);
  static const bucket = Duration(minutes: 10);

  final List<SeriesPoint> points;
  final Metric metric;
  final double height;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final values = [for (final p in points) metric.ofPoint(p)];
    var caption = l.period24h;
    if (values.isNotEmpty) {
      final sorted = [...values]..sort();
      final lo = sorted.first.round(), hi = sorted.last.round();
      caption += lo == hi ? ' · $lo' : ' · $lo–$hi';
      caption += ' ${metric.unit}';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: height,
          child: CustomPaint(
            painter: _SparkPainter(
              points: points,
              values: values,
              metric: metric,
              color: metric.color(cs),
              baseline: cs.outlineVariant,
              now: DateTime.now().millisecondsSinceEpoch,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({
    required this.points,
    required this.values,
    required this.metric,
    required this.color,
    required this.baseline,
    required this.now,
  });

  final List<SeriesPoint> points;
  final List<double> values;
  final Metric metric;
  final Color color;
  final Color baseline;
  final int now;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(0, size.height),
      Offset(size.width, size.height),
      Paint()
        ..color = baseline
        ..strokeWidth = 1,
    );
    if (points.isEmpty) return;
    final axis = valueAxis(values, minSpan: metric.minSpan);
    final periodMs = Sparkline.period.inMilliseconds;
    // Поле в 2 px, чтобы линия и точка не обрезались краем.
    Offset at(int i) => Offset(
      2 + (points[i].ms - (now - periodMs)) / periodMs * (size.width - 4),
      size.height -
          2 -
          (values[i] - axis.min) / (axis.max - axis.min) * (size.height - 4),
    );
    final maxGap = Sparkline.bucket.inMilliseconds * 2.5;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    var start = 0;
    for (var i = 1; i <= points.length; i++) {
      if (i < points.length && points[i].ms - points[i - 1].ms <= maxGap) {
        continue;
      }
      final path = Path()..moveTo(at(start).dx, at(start).dy);
      for (var k = start + 1; k < i; k++) {
        path.lineTo(at(k).dx, at(k).dy);
      }
      if (i - start == 1) {
        canvas.drawCircle(at(start), 1.5, Paint()..color = color);
      } else {
        canvas.drawPath(path, line);
      }
      start = i;
    }
    canvas.drawCircle(at(points.length - 1), 2.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.points != points || old.color != color || old.metric != metric;
}
