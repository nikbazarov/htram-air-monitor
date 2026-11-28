import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../app.dart';
import '../../data/csv_export.dart';
import '../../data/models.dart';
import '../common.dart';
import '../device/device_controller.dart';
import 'chart_data.dart';

enum Period { day, week, month, all }

enum Metric { co2, temperature, humidity }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, this.deviceId});

  /// Если задан — показываются только измерения этого датчика.
  final String? deviceId;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Period _period = Period.day;
  Metric _metric = Metric.co2;
  MeasurementSource? _source;
  List<Measurement> _data = const [];
  bool _loading = true;

  /// Последняя запись вне выбранного периода (для подсказки).
  DateTime? _latest;
  HistoryOutcome? _lastOutcome;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  DateTime? get _from => switch (_period) {
    Period.day => DateTime.now().toUtc().subtract(const Duration(days: 1)),
    Period.week => DateTime.now().toUtc().subtract(const Duration(days: 7)),
    Period.month => DateTime.now().toUtc().subtract(const Duration(days: 30)),
    Period.all => null,
  };

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await AppScope.of(context).storage.measurements(
      deviceId: widget.deviceId,
      fromUtc: _from,
      source: _source,
    );
    DateTime? latest;
    if (list.isEmpty && _period != Period.all && mounted) {
      latest = await AppScope.of(context).storage
          .latestTime(deviceId: widget.deviceId, source: _source);
    }
    if (mounted) {
      setState(() {
        _data = list;
        _latest = latest;
        _loading = false;
      });
    }
  }

  Future<void> _export() async {
    final l = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    if (_data.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(l.exportEmpty)));
      return;
    }
    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now().toUtc());
    final file = File(p.join(dir.path, 'htram_${stamp}Z.csv'));
    await file.writeAsString(measurementsToCsv(_data));
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: 'HTRAM ${l.historyTitle}',
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final d = AppScope.of(context).device;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.historyTitle),
        actions: [
          IconButton(
            tooltip: l.exportCsv,
            icon: const Icon(Icons.ios_share),
            onPressed: _export,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<Period>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: Period.day, label: Text(l.period24h)),
              ButtonSegment(value: Period.week, label: Text(l.period7d)),
              ButtonSegment(value: Period.month, label: Text(l.period30d)),
              ButtonSegment(value: Period.all, label: Text(l.periodAll)),
            ],
            selected: {_period},
            onSelectionChanged: (s) {
              _period = s.first;
              _load();
            },
          ),
          const SizedBox(height: 12),
          SegmentedButton<Metric>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: Metric.co2, label: Text(l.co2)),
              ButtonSegment(
                value: Metric.temperature,
                label: Text(l.temperature),
              ),
              ButtonSegment(value: Metric.humidity, label: Text(l.humidity)),
            ],
            selected: {_metric},
            onSelectionChanged: (s) => setState(() => _metric = s.first),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final (src, label) in [
                (null, l.sourceAll),
                (MeasurementSource.live, l.sourceLive),
                (MeasurementSource.history, l.sourceHistory),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _source == src,
                  onSelected: (_) {
                    _source = src;
                    _load();
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 260,
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _data.isEmpty
                ? _EmptyPeriod(
                    latest: _latest,
                    onShowAll: () {
                      _period = Period.all;
                      _load();
                    },
                  )
                : _Chart(data: _data, metric: _metric),
          ),
          const SizedBox(height: 8),
          Text(
            [
              l.recordsCount(_data.length),
              if (_data.any((m) => m.timeRestored))
                '${_data.where((m) => m.timeRestored).length} — ${l.restoredMark}',
            ].join(' · '),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 24),
          ListenableBuilder(
            listenable: d,
            builder: (context, _) {
              final h = d.history;
              // Перезагрузить график после завершения выгрузки.
              if (h != null && !h.isRunning && h.outcome != _lastOutcome) {
                _lastOutcome = h.outcome;
                WidgetsBinding.instance.addPostFrameCallback((_) => _load());
              } else if (h != null && h.isRunning) {
                _lastOutcome = HistoryOutcome.running;
              }
              return _DownloadPanel(d: d);
            },
          ),
        ],
      ),
    );
  }
}

class _DownloadPanel extends StatelessWidget {
  const _DownloadPanel({required this.d});
  final DeviceController d;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final h = d.history;
    final running = h?.isRunning ?? false;
    String? status;
    if (h != null) {
      status = switch (h.outcome) {
        HistoryOutcome.running => l.historyRunning(h.blocks + 1, h.received),
        HistoryOutcome.complete => l.historyComplete(h.received, h.added),
        HistoryOutcome.cancelled => l.historyIncomplete(
          l.reasonCancelled,
          h.received,
          h.added,
        ),
        HistoryOutcome.timeout => l.historyIncomplete(
          l.reasonTimeout,
          h.received,
          h.added,
        ),
        HistoryOutcome.failed => l.historyIncomplete(
          l.reasonFailed,
          h.received,
          h.added,
        ),
        HistoryOutcome.disconnected => l.historyIncomplete(
          l.reasonDisconnected,
          h.received,
          h.added,
        ),
      };
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!d.isConnected && !running)
              Text(l.downloadNeedsConnection)
            else if (running)
              OutlinedButton.icon(
                onPressed: d.cancelHistory,
                icon: const Icon(Icons.close),
                label: Text(l.cancel),
              )
            else
              FilledButton.icon(
                onPressed: d.downloadHistory,
                icon: const Icon(Icons.download),
                label: Text(l.downloadHistory),
              ),
            if (running) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (status != null) ...[
              const SizedBox(height: 8),
              Text(status, textAlign: TextAlign.center),
            ],
            if (h != null && !running && h.restored > 0) ...[
              const SizedBox(height: 8),
              Text(l.historyRestored(h.restored), textAlign: TextAlign.center),
            ],
            const SizedBox(height: 8),
            Text(
              l.historyDatesNote,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({required this.data, required this.metric});
  final List<Measurement> data;
  final Metric metric;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final spots = buildSpots(
      data,
      (m) => switch (metric) {
        Metric.co2 => m.co2.toDouble(),
        Metric.temperature => m.temperature.toDouble(),
        Metric.humidity => m.humidity.toDouble(),
      },
    );
    final real = spots.where((s) => s.isNotNull()).toList();
    if (real.isEmpty) return const SizedBox.shrink();
    final minX = real.first.x, maxX = real.last.x;
    final span = Duration(milliseconds: (maxX - minX).round());
    final fmt = span.inHours <= 36
        ? DateFormat.Hm(context.localeName)
        : DateFormat.Md(context.localeName);
    final color = switch (metric) {
      Metric.co2 => cs.primary,
      Metric.temperature => Colors.deepOrange,
      Metric.humidity => Colors.blue,
    };
    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX == minX ? minX + 60000 : maxX,
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: cs.outlineVariant, strokeWidth: 0.5),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: true, reservedSize: 44),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: ((maxX - minX) / 4).clamp(60000, double.infinity),
              getTitlesWidget: (v, meta) {
                if (v == meta.min || v == meta.max) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    fmt.format(DateTime.fromMillisecondsSinceEpoch(v.round())),
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipItems: (items) => [
              for (final i in items)
                LineTooltipItem(
                  '${i.y.round()}\n${DateFormat.Md(context.localeName).add_Hm().format(DateTime.fromMillisecondsSinceEpoch(i.x.round()))}',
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
            dotData: FlDotData(show: real.length < 3),
            belowBarData: BarAreaData(
              show: true,
              color: color.withValues(alpha: 0.12),
            ),
          ),
        ],
      ),
      duration: Duration.zero,
    );
  }
}

class _EmptyPeriod extends StatelessWidget {
  const _EmptyPeriod({required this.latest, required this.onShowAll});
  final DateTime? latest;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final t = latest;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            t == null
                ? l.noMeasurements
                : l.emptyPeriodLatest(formatLocalDateTime(context, t)),
            textAlign: TextAlign.center,
          ),
          if (t != null) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: onShowAll, child: Text(l.showAll)),
          ],
        ],
      ),
    );
  }
}
