import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
    self.title = "HTRAM Monitor"
    // Окно только скрывается: Flutter-движок и BLE продолжают работать.
    self.isReleasedWhenClosed = false
    HtramStatus.shared.attach(
      messenger: flutterViewController.engine.binaryMessenger, window: self)
  }
}
