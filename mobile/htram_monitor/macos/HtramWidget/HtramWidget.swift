import SwiftUI
import WidgetKit

// Снимок, который основное приложение кладёт в общий App Group
// (UserDefaults, ключ "snapshot"). Поля совпадают с DesktopBridge в Dart.
struct Snapshot: Codable {
  var co2: Int?
  var temp: Int?
  var hum: Int?
  var battery: Int?
  var charging: Bool?
  /// Время последнего ответа датчика, секунды Unix.
  var ts: Double?
  var device: String?
  var connected: Bool?
  var lang: String?
  /// CO₂ за последние часы, равные интервалы; -1 — нет данных.
  var spark: [Int]?
  var sparkHours: Double?

  /// Момент, для которого рисуется запись таймлайна (не кодируется
  /// приложением; nil — текущее время).
  var refDate: Date?

  var date: Date? { ts.map { Date(timeIntervalSince1970: $0) } }

  /// Нет свежего ответа: приложение не подключено или молчит дольше 5 мин.
  var isStale: Bool {
    guard let d = date, connected == true else { return true }
    return (refDate ?? Date()).timeIntervalSince(d) > 300
  }

  /// Сколько прошло с ответа датчика, с точностью до минуты.
  func ago(_ l: L10n) -> String {
    guard let d = date else { return l.noData }
    let minutes = Int((refDate ?? Date()).timeIntervalSince(d) / 60)
    if minutes < 1 { return l.justNow }
    let f = RelativeDateTimeFormatter()
    f.locale = Locale(identifier: l.ru ? "ru" : "en")
    f.unitsStyle = .short
    return f.localizedString(fromTimeInterval: -Double(minutes * 60))
  }

  static let sample = Snapshot(
    co2: 820, temp: 22, hum: 45, battery: 3, charging: false,
    ts: Date().timeIntervalSince1970, device: "HTRAM", connected: true, lang: nil,
    spark: [610, 640, 700, 760, 800, 840, 870, 900, 880, 850, 830, 820], sparkHours: 3)
}

enum Shared {
  static var group: String {
    Bundle.main.object(forInfoDictionaryKey: "HTRAMAppGroup") as? String ?? ""
  }

  static func load() -> Snapshot? {
    guard let data = UserDefaults(suiteName: group)?.data(forKey: "snapshot") else {
      return nil
    }
    return try? JSONDecoder().decode(Snapshot.self, from: data)
  }
}

struct L10n {
  let ru: Bool
  init(_ s: Snapshot?) {
    ru = (s?.lang ?? Locale.current.language.languageCode?.identifier ?? "en") == "ru"
  }
  var noData: String { ru ? "Нет данных" : "No data" }
  var hint: String {
    ru ? "Откройте HTRAM Monitor и подключите датчик" : "Open HTRAM Monitor and connect the sensor"
  }
  var temp: String { ru ? "Температура" : "Temperature" }
  var hum: String { ru ? "Влажность" : "Humidity" }
  var battery: String { ru ? "Батарея" : "Battery" }
  var stale: String { ru ? "нет связи" : "offline" }
  var justNow: String { ru ? "только что" : "just now" }
  func hours(_ h: Double) -> String { ru ? "\(Int(h)) ч" : "\(Int(h)) h" }
  var description: String {
    ru ? "CO₂, температура и влажность с датчика HTRAM" : "CO₂, temperature and humidity from the HTRAM sensor"
  }
}

func co2Color(_ v: Int) -> Color {
  switch v {
  case ..<800: return Color(red: 0.18, green: 0.83, blue: 0.48)
  case ..<1200: return Color(red: 0.97, green: 0.79, blue: 0.28)
  default: return Color(red: 1.0, green: 0.54, blue: 0.0)
  }
}

/// Влажность: комфорт 40–60 %, пограничные 30–40 и 60–70 %, иначе плохо.
/// Те же пороги, что в lib/features/levels.dart.
func humColor(_ h: Int) -> Color {
  switch h {
  case 40...60: return Color(red: 0.18, green: 0.83, blue: 0.48)
  case 30..<40, 61...70: return Color(red: 0.97, green: 0.79, blue: 0.28)
  default: return Color(red: 1.0, green: 0.54, blue: 0.0)
  }
}

let ringGradient = AngularGradient(
  colors: [
    Color(red: 0.18, green: 0.83, blue: 0.48),
    Color(red: 0.97, green: 0.79, blue: 0.28),
    Color(red: 1.0, green: 0.54, blue: 0.0),
  ],
  center: .center, startAngle: .degrees(0), endAngle: .degrees(270))

// MARK: - Timeline

struct Entry: TimelineEntry {
  let date: Date
  let snap: Snapshot?
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Entry { Entry(date: .now, snap: .sample) }

  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
    completion(Entry(date: .now, snap: context.isPreview ? (Shared.load() ?? .sample) : Shared.load()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    // Приложение само просит перерисовку при новых данных. Чтобы подпись
    // «N мин назад» и признак устаревания шли без пробуждения расширения,
    // заранее готовим записи на каждую минуту на 30 минут вперёд
    // (вместо посекундного Text(.relative)).
    let snap = Shared.load()
    let start = Calendar.current.dateInterval(of: .minute, for: .now)?.start ?? .now
    var entries: [Entry] = []
    for m in 0..<30 {
      let date = m == 0 ? Date.now : start.addingTimeInterval(Double(m) * 60)
      var s = snap
      s?.refDate = date
      entries.append(Entry(date: date, snap: s))
    }
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

// MARK: - Views

struct Ring: View {
  let co2: Int?
  let stale: Bool
  var lineWidth: CGFloat = 9

  var body: some View {
    let p = co2.map { min(max(Double($0 - 400) / 1600.0, 0.02), 1) } ?? 0
    ZStack {
      Circle()
        .trim(from: 0, to: 0.75)
        .stroke(Color.white.opacity(0.12), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
      Circle()
        .trim(from: 0, to: 0.75 * p)
        .stroke(ringGradient, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        .opacity(stale ? 0.4 : 1)
    }
    .rotationEffect(.degrees(135))
  }
}

struct Co2Block: View {
  let snap: Snapshot?
  var big: CGFloat = 30

  var body: some View {
    let stale = snap?.isStale ?? true
    ZStack {
      Ring(co2: snap?.co2, stale: stale)
      VStack(spacing: 0) {
        Text(snap?.co2.map(String.init) ?? "—")
          .font(.system(size: big, weight: .semibold, design: .rounded))
          .monospacedDigit()
          .minimumScaleFactor(0.6)
          .foregroundStyle(stale ? .secondary : .primary)
        Text("ppm").font(.caption2).foregroundStyle(.secondary)
      }
      .padding(.horizontal, 10)
    }
  }
}

struct Updated: View {
  let snap: Snapshot?
  let l: L10n

  var body: some View {
    HStack(spacing: 3) {
      if let s = snap, s.date != nil {
        Image(systemName: s.isStale ? "wifi.slash" : "clock")
        Text(s.ago(l))
      } else {
        Text(l.noData)
      }
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
    .lineLimit(1)
  }
}

struct Sparkline: View {
  let values: [Int]

  var body: some View {
    GeometryReader { geo in
      let pts = values.enumerated().filter { $0.element >= 0 }
      let vs = pts.map(\.element)
      let lo = Double((vs.min() ?? 400) - 50)
      let hi = Double((vs.max() ?? 1000) + 50)
      let n = max(values.count - 1, 1)
      let toPoint = { (i: Int, v: Int) -> CGPoint in
        CGPoint(
          x: geo.size.width * CGFloat(i) / CGFloat(n),
          y: geo.size.height * (1 - CGFloat((Double(v) - lo) / max(hi - lo, 1))))
      }
      Path { path in
        var prev: Int?
        for (i, v) in pts {
          let pt = toPoint(i, v)
          // Разрыв, если между точками нет данных.
          if let p = prev, i == p + 1 { path.addLine(to: pt) } else { path.move(to: pt) }
          prev = i
        }
      }
      .stroke(
        LinearGradient(
          colors: [Color(red: 0.18, green: 0.83, blue: 0.48), Color(red: 1.0, green: 0.54, blue: 0.0)],
          startPoint: .bottom, endPoint: .top),
        style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    }
  }
}

struct Metric: View {
  let icon: String
  let value: String
  var tint: Color? = nil

  var body: some View {
    HStack(spacing: 4) {
      Image(systemName: icon).frame(width: 14).foregroundStyle(tint ?? .secondary)
      Text(value).monospacedDigit().foregroundStyle(tint ?? .primary)
    }
    .font(.callout)
  }
}

struct WidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: Entry

  var body: some View {
    let s = entry.snap
    let l = L10n(s)
    Group {
      if s?.co2 == nil {
        VStack(spacing: 6) {
          Image(systemName: "sensor.fill").font(.title2).foregroundStyle(.orange)
          Text(l.hint).font(.caption).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
      } else if family == .systemSmall {
        VStack(spacing: 6) {
          HStack {
            Text("CO₂").font(.caption.weight(.semibold))
            Spacer()
            if let h = s?.hum {
              HStack(spacing: 2) {
                Image(systemName: "humidity")
                Text("\(h)%").monospacedDigit()
              }
              .font(.caption2)
              .foregroundStyle((s?.isStale ?? true) ? Color.secondary : humColor(h))
            }
            if s?.charging == true { Image(systemName: "bolt.fill").font(.caption2).foregroundStyle(.yellow) }
          }
          Co2Block(snap: s)
          Updated(snap: s, l: l)
        }
      } else {
        HStack(spacing: 14) {
          VStack(spacing: 6) {
            Co2Block(snap: s, big: 28)
            Updated(snap: s, l: l)
          }
          .frame(maxWidth: 120)
          VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
              Metric(icon: "thermometer.medium", value: s?.temp.map { "\($0)°" } ?? "—")
              Metric(
                icon: "humidity", value: s?.hum.map { "\($0)%" } ?? "—",
                tint: (s?.isStale ?? true) ? nil : s?.hum.map(humColor))
              Metric(
                icon: s?.charging == true ? "battery.100.bolt" : "battery.75",
                value: s?.battery.map { "\($0)/4" } ?? "—")
            }
            if let spark = s?.spark, spark.contains(where: { $0 >= 0 }) {
              Sparkline(values: spark).frame(maxHeight: .infinity)
              HStack {
                Text(l.hours(s?.sparkHours ?? 3))
                Spacer()
                Text(s?.device ?? "")
              }
              .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
            } else {
              Spacer()
              Text(s?.device ?? "").font(.caption2).foregroundStyle(.secondary)
            }
          }
        }
      }
    }
    .containerBackground(for: .widget) {
      LinearGradient(
        colors: [Color(red: 0.16, green: 0.19, blue: 0.25), Color(red: 0.07, green: 0.08, blue: 0.10)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    }
    .environment(\.colorScheme, .dark)
  }
}

struct HtramWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "HtramWidget", provider: Provider()) { entry in
      WidgetView(entry: entry)
    }
    .configurationDisplayName("HTRAM CO₂")
    .description(L10n(nil).description)
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

@main
struct HtramWidgetBundle: WidgetBundle {
  var body: some Widget { HtramWidget() }
}

// MARK: - Превью для холста Xcode (Editor → Canvas)

#Preview("Small", as: .systemSmall) {
  HtramWidget()
} timeline: {
  Entry(date: .now, snap: .sample)
  Entry(date: .now, snap: nil)
}

#Preview("Medium", as: .systemMedium) {
  HtramWidget()
} timeline: {
  Entry(date: .now, snap: .sample)
  Entry(
    date: .now,
    snap: Snapshot(
      co2: 1350, temp: 24, hum: 27, battery: 1, charging: true,
      ts: Date().addingTimeInterval(-900).timeIntervalSince1970, device: "HTRAM",
      connected: false, lang: "ru", spark: Snapshot.sample.spark, sparkHours: 3))
}
