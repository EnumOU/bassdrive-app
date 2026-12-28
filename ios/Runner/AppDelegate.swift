import StoreKit
import Flutter
import UIKit
import AVFoundation
import CarPlay

@main
@objc class AppDelegate: FlutterAppDelegate {
  // A car scene can be connected before the phone has a window.
  private(set) var engine: FlutterEngine?
  private(set) var library: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // On a physical phone a debug build launched without a debugger can fail
    // to create an engine. Registering plugins then passes nil to Swift.
    let candidate: FlutterEngine? = FlutterEngine(
      name: "bassdrive", project: nil, allowHeadlessExecution: true)
    guard let candidate, candidate.run() else {
      return super.application(application, didFinishLaunchingWithOptions: launchOptions)
    }
    engine = candidate
    let audioSession = AVAudioSession.sharedInstance()
    do {
      // just_audio activates the session on play. Browsing in CarPlay
      // must leave other apps' audio running.
      try audioSession.setCategory(.playback, mode: .default, options: [.allowAirPlay])
    } catch {
      print("Failed to set up audio session")
    }
    GeneratedPluginRegistrant.register(with: candidate)
    let tipID = "enum.tips.bassdrive"
    Task {
      for await update in Transaction.updates {
        if case .verified(let transaction) = update, transaction.productID == tipID {
          await transaction.finish()
        }
      }
    }
    let tips = FlutterMethodChannel(name: "enum.player/tips",
                                    binaryMessenger: candidate.binaryMessenger)
    tips.setMethodCallHandler { call, result in
      Task { @MainActor in
        do {
          guard let product = try await Product.products(for: [tipID]).first,
                product.type == .consumable else { return result(nil) }
          if call.method == "price" { return result(product.displayPrice) }
          guard call.method == "buy" else { return result(FlutterMethodNotImplemented) }
          guard call.arguments as? String == product.displayPrice else { return result("failed") }
          switch try await product.purchase() {
          case .success(.verified(let transaction)) where transaction.productID == tipID:
            await transaction.finish()
            result("verified")
          case .pending: result("pending")
          case .userCancelled: result("cancelled")
          default: result("failed")
          }
        } catch { result(call.method == "price" ? nil : "failed") }
      }
    }
    let icons = FlutterMethodChannel(name: "io.maido.bassdrive/appIcon",
                                     binaryMessenger: candidate.binaryMessenger)
    icons.setMethodCallHandler { call, result in
      guard call.method == "setIcon" else { return result(FlutterMethodNotImplemented) }
      let name: String? = call.arguments as? String == "shortwave" ? "Shortwave" : nil
      let app = UIApplication.shared
      if app.alternateIconName == name { return result(true) }
      guard app.supportsAlternateIcons else { return result(false) }
      app.setAlternateIconName(name) { error in
        DispatchQueue.main.async { result(error == nil) }
      }
    }
    library = FlutterMethodChannel(name: "io.maido.bassdrive/car",
                                   binaryMessenger: candidate.binaryMessenger)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}

class PhoneSceneDelegate: FlutterSceneDelegate {
  override func stateRestorationActivity(for scene: UIScene) -> NSUserActivity? {
    // An upgrade may reconnect an older, unnamed scene. Flutter passes the
    // configuration name to NSUserActivity, which requires a nonempty type.
    guard let name = scene.session.configuration.name, !name.isEmpty else { return nil }
    return super.stateRestorationActivity(for: scene)
  }

  override func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
                      options connectionOptions: UIScene.ConnectionOptions) {
    guard let scene = scene as? UIWindowScene,
          let app = UIApplication.shared.delegate as? AppDelegate else { return }
    let phone = UIWindow(windowScene: scene)
    if let engine = app.engine {
      phone.rootViewController = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
    } else {
      let controller = UIViewController()
      let message = UILabel()
      message.backgroundColor = .systemBackground
      message.textAlignment = .center
      message.numberOfLines = 0
      #if DEBUG
      message.text = "Launch this debug build from Xcode or flutter run.\n\nFor Home Screen playback, install a release build."
      #else
      message.text = "Bassdrive couldn’t start. Please close the app and try again."
      #endif
      controller.view = message
      phone.rootViewController = controller
    }
    window = phone
    phone.makeKeyAndVisible()
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }
}

@available(iOS 14.0, *)
class CarSceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
  private weak var controller: CPInterfaceController?
  private var library: FlutterMethodChannel? {
    (UIApplication.shared.delegate as? AppDelegate)?.library
  }

  func templateApplicationScene(_ scene: CPTemplateApplicationScene,
                                didConnect interfaceController: CPInterfaceController) {
    controller = interfaceController
    let root = CPListTemplate(title: "Bassdrive", sections: [])
    interfaceController.setRootTemplate(root, animated: false, completion: nil)
    guard library != nil else {
      root.emptyViewTitleVariants = ["Bassdrive couldn’t start"]
      return
    }
    populate(root, id: "carplay")
  }

  func templateApplicationScene(_ scene: CPTemplateApplicationScene,
                                didDisconnectInterfaceController interfaceController: CPInterfaceController) {
    controller = nil
  }

  private func populate(_ list: CPListTemplate, id: String) {
    list.emptyViewTitleVariants = ["Loading…"]
    list.updateSections([])
    library?.invokeMethod("browse", arguments: id) { [weak self, weak list, weak controller] result in
      guard let self, let list, let controller, self.controller === controller else { return }
      let rows = result as? [[String: Any]]
      guard let rows, !rows.isEmpty else {
        let title = rows == nil ? "Couldn’t load list" : "Nothing available"
        let retry = CPListItem(text: title, detailText: "Tap to reload")
        retry.handler = { [weak self, weak list] _, done in
          if let list { self?.populate(list, id: id) }
          done()
        }
        list.updateSections([CPListSection(items: [retry])])
        return
      }
      self.showPage(rows, in: list, offset: 0)
    }
  }

  // Root → Archive → day → show → Now Playing uses all five templates.
  // Change pages on the same template, even on cars with short lists.
  func showPage(_ rows: [[String: Any]], in list: CPListTemplate, offset: Int) {
    let count = max(1, min(50, CPListTemplate.maximumItemCount))
    let end = min(offset + count, rows.count)
    func pageButton(_ title: String, _ start: Int) -> CPBarButton {
      CPBarButton(title: title) { [weak self, weak list] _ in
        if let list { self?.showPage(rows, in: list, offset: start) }
      }
    }
    var buttons: [CPBarButton] = []
    if offset > 0 { buttons.append(pageButton("Prev", max(0, offset - count))) }
    if end < rows.count { buttons.append(pageButton("Next", end)) }
    list.trailingNavigationBarButtons = buttons
    let items = rows[offset..<end].compactMap { row -> CPListItem? in
      guard let key = row["id"] as? String, let title = row["title"] as? String else { return nil }
      let item = CPListItem(text: title, detailText: row["artist"] as? String)
      if row["playable"] as? Bool != true { item.accessoryType = .disclosureIndicator }
      item.handler = { [weak self, weak list] _, done in
        guard let self, let controller = self.controller, let library = self.library,
              let list, controller.topTemplate === list else { done(); return }
        if row["playable"] as? Bool == true {
          library.invokeMethod("play", arguments: key) { [weak self] success in
            defer { done() }
            guard self?.controller === controller, controller.topTemplate === list else { return }
            if success as? Bool == true {
              controller.pushTemplate(CPNowPlayingTemplate.shared, animated: true, completion: nil)
            } else {
              let alert = CPAlertTemplate(titleVariants: ["Playback unavailable. Try again."],
                actions: [CPAlertAction(title: "OK", style: .default) { _ in
                  controller.dismissTemplate(animated: true, completion: nil)
                }])
              controller.presentTemplate(alert, animated: true, completion: nil)
            }
          }
        } else {
          let child = CPListTemplate(title: title, sections: [])
          controller.pushTemplate(child, animated: true, completion: nil)
          self.populate(child, id: key)
          done()
        }
      }
      return item
    }
    list.updateSections([CPListSection(items: items)])
  }
}
