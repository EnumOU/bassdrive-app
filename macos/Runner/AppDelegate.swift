import Cocoa
import FlutterMacOS
import Sparkle

@main
class AppDelegate: FlutterAppDelegate, NSMenuItemValidation {
  @IBOutlet private weak var automaticUpdatesMenuItem: NSMenuItem!
  @IBOutlet private weak var checkForUpdatesMenuItem: NSMenuItem!
  private var updaterController: SPUStandardUpdaterController?

  override func applicationDidFinishLaunching(_ notification: Notification) {
    // Leave updates inactive when no feed is configured.
    guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return }
    let controller = SPUStandardUpdaterController(
      startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    updaterController = controller
    checkForUpdatesMenuItem.target = controller
    checkForUpdatesMenuItem.action = #selector(SPUStandardUpdaterController.checkForUpdates(_:))
    checkForUpdatesMenuItem.isHidden = false
    automaticUpdatesMenuItem.isHidden = false
  }

  @IBAction private func sendFeedback(_ sender: NSMenuItem) {
    NSWorkspace.shared.open(URL(string: "https://enum.ee/feedback.html?app=bassdrive")!)
  }

  @IBAction private func toggleAutomaticUpdates(_ sender: NSMenuItem) {
    guard let updater = updaterController?.updater else { return }
    updater.automaticallyDownloadsUpdates.toggle()
  }

  func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
    guard menuItem === automaticUpdatesMenuItem else { return true }
    guard let updater = updaterController?.updater else { return false }
    menuItem.state = updater.automaticallyDownloadsUpdates ? .on : .off
    return updater.allowsAutomaticUpdates
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
