import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../data/models.dart';
import '../common.dart';
import '../levels.dart';
import '../history/history_screen.dart';
import '../history/metric.dart';
import '../history/sparkline.dart';
import '../settings/settings_screen.dart';
import 'alarm_sound_tile.dart';
import 'device_controller.dart';

class MonitorScreen extends StatefulWidget {
  const MonitorScreen({super.key});

  @override
  State<MonitorScreen> createState() => _MonitorScreenState();
}

class _MonitorScreenState extends State<MonitorScreen> {
  late final Timer _ticker;
  List<SeriesPoint> _series = const [];
  DateTime? _seriesAt;
  HistoryOutcome? _seriesOutcome;

  @override
  void initState() {
    super.initState();
    // Обновление «N с назад» и признака устаревания.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      _refreshSeries();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refreshSeries();
  }

  /// Данные мини-графиков: раз в минуту и сразу после загрузки истории.
  Future<void> _refreshSeries() async {
    final scope = AppScope.of(context);
    final id = scope.device.deviceId;
    final outcome = scope.device.history?.outcome;
    final now = DateTime.now();
    final loaded = _seriesAt;
    if (id == null ||
        (loaded != null &&
            now.difference(loaded) < const Duration(minutes: 1) &&
            (outcome == _seriesOutcome || outcome == HistoryOutcome.running))) {
      return;
    }
    _seriesAt = now;
    _seriesOutcome = outcome;
    final points = await scope.storage.series(
      deviceId: id,
      fromUtc: now.toUtc().subtract(Sparkline.period),
      bucket: Sparkline.bucket,
    );
    if (mounted) setState(() => _series = points);
  }

  void _openHistory(Metric metric) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => HistoryScreen(
        deviceId: AppScope.of(context).device.deviceId,
        metric: metric,
      ),
    ),
  );

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final d = AppScope.of(context).device;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) {
        final m = d.latest;
        final stale = d.isStale;
        return Scaffold(
          appBar: AppBar(
            title: Text(d.deviceName ?? l.monitorTitle),
            actions: [
              IconButton(
                tooltip: l.historyTitle,
                icon: const Icon(Icons.show_chart),
                onPressed: () => _openHistory(Metric.co2),
              ),
              // Открывается поверх монитора: связь с датчиком сохраняется,
              // иначе настройки самого датчика были бы недоступны.
              IconButton(
                tooltip: l.settingsTitle,
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SettingsScreen(),
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _StatusRow(d: d, stale: stale),
              const SizedBox(height: 12),
              if (d.state == ConnState.error && d.error != null) ...[
                ErrorBanner(
                  text: errorText(l, d.error!),
                  actions: [
                    TextButton(
                      onPressed: () =>
                          d.connect(d.deviceId!, d.deviceName ?? ''),
                      child: Text(l.reconnect),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              Opacity(
                opacity: stale && m != null ? 0.55 : 1,
                child: Column(
                  children: [
                    _Co2Card(
                      co2: m?.co2,
                      series: _series,
                      onTap: () => _openHistory(Metric.co2),
                    ),
                    const SizedBox(height: 12),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _ValueCard(
                              metric: Metric.temperature,
                              series: _series,
                              onTap: () => _openHistory(Metric.temperature),
                              icon: Icons.thermostat,
                              label: l.temperature,
                              value: m?.temperature.toString(),
                              unit: '°C',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ValueCard(
                              metric: Metric.humidity,
                              series: _series,
                              onTap: () => _openHistory(Metric.humidity),
                              icon: Icons.water_drop_outlined,
                              label: l.humidity,
                              value: m?.humidity.toString(),
                              unit: '%',
                              accent: m == null
                                  ? null
                                  : humidityColor(humidityLevel(m.humidity)),
                              caption: m == null
                                  ? null
                                  : humidityText(l, humidityLevel(m.humidity)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _BatteryCard(level: m?.battery, charging: m?.charging),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Card(clipBehavior: Clip.antiAlias, child: AlarmSoundTile(d)),
              const SizedBox(height: 16),
              if (d.lastResponseAt != null)
                Text(
                  l.lastResponse(
                    '${formatLocalTime(context, d.lastResponseAt!)} · '
                    '${l.secondsAgo(DateTime.now().difference(d.lastResponseAt!).inSeconds)}',
                  ),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              const SizedBox(height: 4),
              Text(
                switch (d.timeSync) {
                  TimeSyncState.confirmed => l.timeSyncConfirmed,
                  TimeSyncState.sent => l.timeSyncSent,
                  TimeSyncState.notSent => '',
                },
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.bluetooth_disabled),
                label: Text(l.disconnect),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.d, required this.stale});
  final DeviceController d;
  final bool stale;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final (Color color, String text) = switch (d.state) {
      ConnState.connected when stale && d.latest != null => (
        cs.tertiary,
        l.staleData,
      ),
      ConnState.connected => (Colors.green, l.stateConnected),
      ConnState.error => (cs.error, l.stateError),
      _ => (cs.outline, stateText(l, d)),
    };
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
        if (d.state == ConnState.reconnecting ||
            d.state == ConnState.connecting ||
            d.state == ConnState.initializing)
          const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
      ],
    );
  }
}

class _Co2Card extends StatelessWidget {
  const _Co2Card({
    required this.co2,
    required this.series,
    required this.onTap,
  });
  final int? co2;
  final List<SeriesPoint> series;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    // Пороги — ориентиры из исходного веб-интерфейса, не медицинская оценка.
    final (Color c, String label) = switch (co2) {
      null => (cs.outline, l.noData),
      < 800 => (const Color(0xFF2E9E5B), l.co2Good),
      < 1200 => (const Color(0xFFE0A800), l.co2Moderate),
      _ => (cs.error, l.co2High),
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border(left: BorderSide(color: c, width: 6)),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.air),
                  const SizedBox(width: 8),
                  Text(l.co2, style: Theme.of(context).textTheme.titleMedium),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    co2?.toString() ?? '—',
                    style: Theme.of(context).textTheme.displayLarge
                        ?.copyWith(fontWeight: FontWeight.w300),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    l.unitPpm,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
              Text(label, style: TextStyle(color: c)),
              const SizedBox(height: 12),
              Sparkline(points: series, metric: Metric.co2, height: 56),
            ],
          ),
        ),
      ),
    );
  }
}

class _ValueCard extends StatelessWidget {
  const _ValueCard({
    required this.metric,
    required this.series,
    required this.onTap,
    required this.icon,
    required this.label,
    required this.value,
    required this.unit,
    this.accent,
    this.caption,
  });

  final Metric metric;
  final List<SeriesPoint> series;
  final VoidCallback onTap;
  final IconData icon;
  final String label;
  final String? value;
  final String unit;

  /// Цвет оценки (полоса слева и подпись); null — без оценки.
  final Color? accent;
  final String? caption;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Container(
        decoration: accent == null
            ? null
            : BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border(left: BorderSide(color: accent!, width: 6)),
              ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20),
                const SizedBox(width: 6),
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value ?? '—',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(width: 4),
                Text(unit),
              ],
            ),
            if (caption != null)
              Text(
                caption!,
                style: TextStyle(color: accent),
                overflow: TextOverflow.ellipsis,
              ),
            // Графики соседних карточек стоят на одной линии.
            const Spacer(),
            const SizedBox(height: 12),
            Sparkline(points: series, metric: metric),
          ],
        ),
      ),
    ),
  );
}

class _BatteryCard extends StatelessWidget {
  const _BatteryCard({required this.level, required this.charging});
  final int? level;
  final bool? charging;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cs = Theme.of(context).colorScheme;
    final lv = level?.clamp(0, 4);
    final color = lv == null
        ? cs.outline
        : lv <= 1
        ? cs.error
        : lv == 2
        ? const Color(0xFFE0A800)
        : const Color(0xFF2E9E5B);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              charging == true
                  ? Icons.battery_charging_full
                  : Icons.battery_std,
            ),
            const SizedBox(width: 8),
            Text(l.battery),
            const SizedBox(width: 16),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: lv == null ? 0 : lv / 4,
                  minHeight: 10,
                  color: color,
                  backgroundColor: cs.surfaceContainerHighest,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(lv == null ? '—' : '$lv/4'),
            if (charging == true) ...[
              const SizedBox(width: 12),
              Chip(
                avatar: const Icon(Icons.bolt, size: 16),
                label: Text(l.charging),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
