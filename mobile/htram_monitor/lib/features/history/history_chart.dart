import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../common.dart';
import 'chart_data.dart';
import 'metric.dart';

/// График с масштабом по времени: кнопки, щипок и перетаскивание вбок.
/// Ось показывает весь период [from]…[to], даже если данные есть не везде.
class HistoryChart extends StatefulWidget {
  const HistoryChart({
    super.key,
    required this.data,
    required this.metric,
    required this.from,
    required this.to,
  });

  final List<Measurement> data;
  final Metric metric;
  final DateTime from;
  final DateTime to;

  @override
  State<HistoryChart> createState() => _HistoryChartState();
}

class _HistoryChartState extends State<HistoryChart> {
  static const _minSpan = 10 * 60000.0; // 10 минут
  static const _leftAxis = 44.0;

  /// Видимый участок, мс; null — весь период.
  ({double a, double b})? _view;
  ({double a, double b})? _gestureStart;
  double _gestureFocus = 0;

  double get _min => widget.from.millisecondsSinceEpoch.toDouble();
  double get _max =>
      math.max(widget.to.millisecondsSinceEpoch.toDouble(), _min + _minSpan);
  ({double a, double b}) get _visible => _view ?? (a: _min, b: _max);

  void _show(double a, double span) {
    final s = span.clamp(_minSpan, _max - _min);
    if (s >= _max - _min) {
      setState(() => _view = null);
      return;
    }
    final start = a.clamp(_min, _max - s);
    setState(() => _view = (a: start, b: start + s));
  }

  /// Масштаб вокруг точки [focus] (доля ширины 0…1).
  void _zoom(double factor, {double focus = 0.5}) {
    final v = _visible;
    final span = (v.b - v.a) * factor;
    _show(v.a + (v.b - v.a) * focus - span * focus, span);
  }

  double _fraction(double dx, double width) =>
      ((dx - _leftAxis) / (width - _leftAxis)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final v = _visible;
    final zoomed = _view != null;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _rangeText(context, v),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            IconButton(
              tooltip: l.zoomOut,
              icon: const Icon(Icons.zoom_out),
              onPressed: zoomed ? () => _zoom(2) : null,
            ),
            IconButton(
              tooltip: l.zoomIn,
              icon: const Icon(Icons.zoom_in),
              onPressed: v.b - v.a > _minSpan ? () => _zoom(0.5) : null,
            ),
            IconButton(
              tooltip: l.zoomReset,
              icon: const Icon(Icons.fit_screen_outlined),
              onPressed: zoomed ? () => setState(() => _view = null) : null,
            ),
          ],
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final plot = math.max(1.0, box.maxWidth - _leftAxis);
              return GestureDetector(
                onHorizontalDragUpdate: (d) {
                  final v = _visible;
                  _show(v.a - d.delta.dx / plot * (v.b - v.a), v.b - v.a);
                },
                onScaleStart: (d) {
                  _gestureStart = _visible;
                  _gestureFocus = _fraction(d.localFocalPoint.dx, box.maxWidth);
                },
                onScaleUpdate: (d) {
                  final s = _gestureStart;
                  if (s == null || d.horizontalScale == 1) return;
                  final anchor = s.a + (s.b - s.a) * _gestureFocus;
                  final span = ((s.b - s.a) / d.horizontalScale).clamp(
                    _minSpan,
                    _max - _min,
                  );
                  final f = _fraction(d.localFocalPoint.dx, box.maxWidth);
                  _show(anchor - span * f, span);
                },
                child: _chart(context, v),
              );
            },
          ),
        ),
      ],
    );
  }

  String _rangeText(BuildContext context, ({double a, double b}) v) {
    final a = DateTime.fromMillisecondsSinceEpoch(v.a.round());
    final b = DateTime.fromMillisecondsSinceEpoch(v.b.round());
    final day = DateFormat.MMMd(context.localeName);
    final hm = DateFormat.Hm(context.localeName);
    if (DateUtils.isSameDay(a, b)) {
      return '${day.format(a)}, ${hm.format(a)}–${hm.format(b)}';
    }
    if (v.b - v.a <= const Duration(days: 3).inMilliseconds) {
      return '${day.format(a)}, ${hm.format(a)} – '
          '${day.format(b)}, ${hm.format(b)}';
    }
    final date = a.year == b.year ? day : DateFormat.yMMMd(context.localeName);
    return '${date.format(a)} – ${date.format(b)}';
  }

  Widget _chart(BuildContext context, ({double a, double b}) v) {
    final cs = Theme.of(context).colorScheme;
    final spots = buildSpots(
      widget.data,
      widget.metric.of,
      minX: v.a.round(),
      maxX: v.b.round(),
    );
    // Масштаб значений — по видимому участку, без соседних точек за краем.
    final inside = [
      for (final s in spots)
        if (s.isNotNull() && s.x >= v.a && s.x <= v.b) s.y,
    ];
    if (inside.isEmpty) {
      return Center(child: Text(context.l10n.noMeasurements));
    }
    final axis = valueAxis(inside, minSpan: widget.metric.minSpan);
    final step = timeStep(v.b - v.a);
    // Метки времени привязаны к местной полуночи.
    final midnight = DateUtils.dateOnly(
      DateTime.fromMillisecondsSinceEpoch(v.a.round()),
    );
    final hm = DateFormat.Hm(context.localeName);
    final md = DateFormat.MMMd(context.localeName);
    final label = Theme.of(context).textTheme.labelSmall;
    final line = FlLine(color: cs.outlineVariant, strokeWidth: 0.5);
    final color = widget.metric.color(cs);
    return LineChart(
      LineChartData(
        minX: v.a,
        maxX: v.b,
        minY: axis.min,
        maxY: axis.max,
        baselineX: midnight.millisecondsSinceEpoch.toDouble(),
        clipData: const FlClipData.all(),
        gridData: FlGridData(
          horizontalInterval: axis.step,
          verticalInterval: step,
          getDrawingHorizontalLine: (_) => line,
          getDrawingVerticalLine: (_) => line,
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: _leftAxis,
              interval: axis.step,
              getTitlesWidget: (y, meta) => SideTitleWidget(
                meta: meta,
                child: Text('${y.round()}', style: label),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: step,
              minIncluded: false,
              maxIncluded: false,
              getTitlesWidget: (x, meta) {
                final t = DateTime.fromMillisecondsSinceEpoch(x.round());
                final isDay = t.hour == 0 && t.minute == 0;
                return SideTitleWidget(
                  meta: meta,
                  fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                  child: Text(
                    isDay || step >= 86400000 ? md.format(t) : hm.format(t),
                    style: label,
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => cs.inverseSurface,
            getTooltipItems: (items) => [
              for (final i in items)
                LineTooltipItem(
                  '${i.y.round()} ${widget.metric.unit}\n'
                  '${DateFormat.MMMd(context.localeName).add_Hm().format(DateTime.fromMillisecondsSinceEpoch(i.x.round()))}',
                  TextStyle(color: cs.onInverseSurface),
                ),
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            color: color,
            barWidth: 2,
            dotData: FlDotData(
              // Одиночные точки между разрывами иначе не видны.
              checkToShowDot: (s, bar) {
                final i = bar.spots.indexOf(s);
                bool gap(int k) =>
                    k < 0 || k >= bar.spots.length || bar.spots[k].isNull();
                return gap(i - 1) && gap(i + 1);
              },
              getDotPainter: (_, _, _, _) =>
                  FlDotCirclePainter(radius: 2, color: color, strokeWidth: 0),
            ),
          ),
        ],
      ),
      duration: Duration.zero,
    );
  }
}
