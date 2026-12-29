import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  private var library: FlutterMethodChannel?

  @IBAction private func searchLibrary(_ sender: NSMenuItem) {
    library?.invokeMethod("search", arguments: nil)
  }

  @IBAction private func showSettings(_ sender: NSMenuItem) {
    library?.invokeMethod("settings", arguments: nil)
  }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    styleMask.insert(.fullSizeContentView)
    titlebarAppearsTransparent = true
    titleVisibility = .hidden
    titlebarSeparatorStyle = .none
    appearance = NSAppearance(named: .darkAqua)
    self.contentViewController = flutterViewController
    contentMinSize = NSSize(width: 400, height: 560)
    let frameName = "BassdrivePlayer"
    if !setFrameUsingName(frameName), let visible = (screen ?? NSScreen.main)?.visibleFrame {
      let width = min(1240, max(contentMinSize.width, visible.width - 48))
      let height = min(780, max(contentMinSize.height, visible.height - 36))
      let initial = NSRect(
        x: (visible.midX - width / 2).rounded(), y: (visible.midY - height / 2).rounded(),
        width: width, height: height)
      setFrame(initial, display: false)
    }
    setFrameAutosaveName(frameName)

    RegisterGeneratedPlugins(registry: flutterViewController)

    library = FlutterMethodChannel(
      name: "io.maido.bassdrive/library",
      binaryMessenger: flutterViewController.engine.binaryMessenger)

    let icons = FlutterMethodChannel(
      name: "io.maido.bassdrive/appIcon",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    icons.setMethodCallHandler { call, result in
      guard call.method == "setIcon" else { return result(FlutterMethodNotImplemented) }
      if call.arguments as? String == "shortwave" {
        guard let image = NSImage(named: "Shortwave") else { return result(false) }
        NSApp.applicationIconImage = image
      } else {
        NSApp.applicationIconImage = nil
      }
      result(true)
    }

    let titleBar = FlutterEventChannel(
      name: "io.maido.bassdrive/titleBarInset",
      binaryMessenger: flutterViewController.engine.binaryMessenger)
    titleBar.setStreamHandler(TitleBarInset(window: self))

    super.awakeFromNib()
  }
}

// Flutter's macOS view metrics omit the area covered by the native title bar.
private final class TitleBarInset: NSObject, FlutterStreamHandler {
  private weak var window: NSWindow?
  private var observation: NSKeyValueObservation?

  init(window: NSWindow) {
    self.window = window
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError? {
    var previous: CGFloat?
    observation = window?.observe(\.contentLayoutRect, options: [.initial, .new]) { window, _ in
      let inset = max(0, window.frame.height - window.contentLayoutRect.maxY)
      if inset != previous {
        previous = inset
        events(Double(inset))
      }
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    observation = nil
    return nil
  }
}
