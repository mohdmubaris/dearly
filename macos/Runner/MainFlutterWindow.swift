import Cocoa
import FlutterMacOS
import WidgetKit

class MainFlutterWindow: NSWindow {
  private let appGroup = "group.app.dearly.dearly"

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    self.title = "Dearly"

    RegisterGeneratedPlugins(registry: flutterViewController)
    registerWidgetChannel(flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  private func registerWidgetChannel(_ messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "app.dearly/widgets", binaryMessenger: messenger)
    channel.setMethodCallHandler { [appGroup] call, result in
      switch call.method {
      case "update":
        if let values = call.arguments as? [String: Any], let defaults = UserDefaults(suiteName: appGroup) {
          for (key, value) in values {
            if let text = value as? String {
              defaults.set(text, forKey: key)
            } else {
              defaults.removeObject(forKey: key)
            }
          }
          WidgetCenter.shared.reloadAllTimelines()
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
