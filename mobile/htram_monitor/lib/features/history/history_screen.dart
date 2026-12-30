import 'dart:async';
import 'dart:io';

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
import 'history_chart.dart';
import 'metric.dart';

enum Period { day, week, month, all }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, this.deviceId, this.metric = Metric.co2});

  /// Если задан — показываются только измерения этого датчика.
  final String? deviceId;

  /// Показатель, открытый первым.
  final Metric metric;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  Period _period = Period.day;
  late Metric _metric = widget.metric;
  MeasurementSource? _source;
  List<Measurement> _data = const [];
  bool _loading = true;

  /// Последняя запись вне выбранного периода (для подсказки).
  DateTime? _latest;
  HistoryOutcome? _lastOutcome;

  /// Границы оси времени для загруженных данных.
  DateTime _axisFrom = DateTime.now(), _axisTo = DateTime.now();
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    // Live-показания продолжают приходить, пока экран открыт.
    _refresh = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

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

  Future<void> _load({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) setState(() => _loading = true);
    final period = _period;
    final source = _source;
    final from = _from;
    final now = DateTime.now();
    final list = await AppScope.of(context).storage
        .measurements(deviceId: widget.deviceId, fromUtc: from, source: source);
    DateTime? latest;
    if (list.isEmpty && _period != Period.all && mounted) {
      latest = await AppScope.of(context).storage
          .latestTime(deviceId: widget.deviceId, source: _source);
    }
    // Пока шёл запрос, выбрали другой период или источник.
    if (mounted && period == _period && source == _source) {
      setState(() {
        _axisFrom = from ?? list.firstOrNull?.timeUtc ?? now;
        _axisTo = from == null ? list.lastOrNull?.timeUtc ?? now : now;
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
            height: 320,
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
                : HistoryChart(
                    key: ValueKey((_period, _source)),
                    data: _data,
                    metric: _metric,
                    from: _axisFrom,
                    to: _axisTo,
                  ),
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
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _load(silent: _data.isNotEmpty),
                );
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
