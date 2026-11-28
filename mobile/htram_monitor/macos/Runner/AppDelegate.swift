import Cocoa
import FlutterMacOS
import WidgetKit

@main
class AppDelegate: FlutterAppDelegate {
  // Закрытие окна не завершает приложение: соединение с датчиком,
  // строка меню и обновление виджета продолжают работать.
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationShouldHandleReopen(
    _ sender: NSApplication, hasVisibleWindows flag: Bool
  ) -> Bool {
    if !flag { HtramStatus.shared.showMainWindow() }
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}

/// Строка меню и передача данных виджету через App Group.
/// Данные приходят из Dart по каналу `htram/desktop` (метод `update`).
final class HtramStatus: NSObject, NSMenuDelegate {
  static let shared = HtramStatus()

  private var item: NSStatusItem?
  private var snapshot: [String: Any] = [:]
  private var timer: Timer?
  private var lastReload = Date.distantPast
  private var lastReloadKey = ""
  private weak var window: NSWindow?

  private var group: String {
    Bundle.main.object(forInfoDictionaryKey: "HTRAMAppGroup") as? String ?? ""
  }

  private var defaults: UserDefaults? { UserDefaults(suiteName: group) }

  func attach(messenger: FlutterBinaryMessenger, window: NSWindow) {
    self.window = window
    let channel = FlutterMethodChannel(name: "htram/desktop", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "update":
        if let m = call.arguments as? [String: Any] { self?.update(m) }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let it = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    menu.delegate = self
    it.menu = menu
    item = it

    if let data = defaults?.data(forKey: "snapshot"),
      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    {
      snapshot = obj
    }
    render()
    // Пересчёт признака устаревания, даже если новых данных нет.
    timer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
      self?.render()
    }
  }

  func showMainWindow() {
    NSApp.activate(ignoringOtherApps: true)
    window?.makeKeyAndOrderFront(nil)
  }

  // MARK: - Данные

  private func update(_ m: [String: Any]) {
    snapshot = m
    if let data = try? JSONSerialization.data(withJSONObject: m) {
      defaults?.set(data, forKey: "snapshot")
    }
    render()
    reloadWidgetIfNeeded()
  }

  /// Не чаще раза в минуту, кроме значимых изменений (CO₂ ±25 ppm,
  /// температура, влажность, связь).
  private func reloadWidgetIfNeeded() {
    let co2 = (int("co2") ?? 0) / 25
    let key = "\(co2)|\(int("temp") ?? 0)|\(int("hum") ?? 0)|\(isStale)"
    if key != lastReloadKey || Date().timeIntervalSince(lastReload) > 60 {
      lastReloadKey = key
      lastReload = Date()
      WidgetCenter.shared.reloadAllTimelines()
    }
  }

  private func int(_ k: String) -> Int? { (snapshot[k] as? NSNumber)?.intValue }

  private var date: Date? {
    (snapshot["ts"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) }
  }

  private var isStale: Bool {
    guard let d = date, (snapshot["connected"] as? Bool) == true else { return true }
    return Date().timeIntervalSince(d) > 300
  }

  private var ru: Bool {
    ((snapshot["lang"] as? String) ?? String(Locale.preferredLanguages.first?.prefix(2) ?? "en")) == "ru"
  }

  // MARK: - Строка меню

  private func color(for co2: Int) -> NSColor {
    switch co2 {
    case ..<800: return NSColor(red: 0.18, green: 0.83, blue: 0.48, alpha: 1)
    case ..<1200: return NSColor(red: 0.97, green: 0.79, blue: 0.28, alpha: 1)
    default: return NSColor(red: 1.0, green: 0.54, blue: 0.0, alpha: 1)
    }
  }

  private func render() {
    guard let button = item?.button else { return }
    let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .medium)
    let title = NSMutableAttributedString()
    if let co2 = int("co2") {
      let stale = isStale
      title.append(
        NSAttributedString(
          string: stale ? "○ " : "● ",
          attributes: [
            .foregroundColor: stale ? NSColor.secondaryLabelColor : color(for: co2), .font: font,
          ]))
      title.append(
        NSAttributedString(
          string: "\(co2)",
          attributes: [
            .foregroundColor: stale ? NSColor.secondaryLabelColor : NSColor.labelColor,
            .font: font,
          ]))
    } else {
      title.append(NSAttributedString(string: "CO₂ —", attributes: [.font: font]))
    }
    button.attributedTitle = title
    button.toolTip = "HTRAM Monitor"
  }

  /// Пороги — как в lib/features/levels.dart.
  private func humidityWord(_ h: Int) -> String {
    switch h {
    case ..<30: return ru ? "очень сухо" : "very dry"
    case 30..<40: return ru ? "сухо" : "dry"
    case 40...60: return ru ? "комфортно" : "comfortable"
    case 61...70: return ru ? "влажно" : "humid"
    default: return ru ? "очень влажно" : "very humid"
    }
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    func info(_ s: String) {
      let i = NSMenuItem(title: s, action: nil, keyEquivalent: "")
      i.isEnabled = false
      menu.addItem(i)
    }
    if let co2 = int("co2") {
      info("CO₂: \(co2) ppm")
      if let t = int("temp") { info((ru ? "Температура: " : "Temperature: ") + "\(t) °C") }
      if let h = int("hum") {
        info((ru ? "Влажность: " : "Humidity: ") + "\(h) % · " + humidityWord(h))
      }
      if let b = int("battery") {
        let charging = (snapshot["charging"] as? Bool) == true
        info((ru ? "Батарея: " : "Battery: ") + "\(b)/4" + (charging ? " ⚡" : ""))
      }
      menu.addItem(.separator())
      if let d = date {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: ru ? "ru" : "en")
        let rel = f.localizedString(for: d, relativeTo: Date())
        info((ru ? "Обновлено " : "Updated ") + rel + (isStale ? (ru ? " · нет связи" : " · offline") : ""))
      }
      if let dev = snapshot["device"] as? String, !dev.isEmpty { info(dev) }
    } else {
      info(ru ? "Нет данных — подключите датчик" : "No data — connect the sensor")
    }
    menu.addItem(.separator())
    let open = NSMenuItem(
      title: ru ? "Открыть HTRAM Monitor" : "Open HTRAM Monitor",
      action: #selector(openApp), keyEquivalent: "o")
    open.target = self
    menu.addItem(open)
    let quit = NSMenuItem(
      title: ru ? "Завершить" : "Quit", action: #selector(NSApplication.terminate(_:)),
      keyEquivalent: "q")
    menu.addItem(quit)
  }

  @objc private func openApp() { showMainWindow() }
}
