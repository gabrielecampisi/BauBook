import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let stickers = FlutterMethodChannel(
      name: "it.baubook.app/stickers",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    stickers.setMethodCallHandler { call, result in
      guard call.method == "addPack" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let url = URL(string: "whatsapp://stickerPack"),
            UIApplication.shared.canOpenURL(url) else {
        result("unavailable")
        return
      }
      guard let json = call.arguments as? String,
            let data = json.data(using: .utf8) else {
        result("failed")
        return
      }
      UIPasteboard.general.setItems(
        [["net.whatsapp.third-party.sticker-pack": data]],
        options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(60)]
      )
      UIApplication.shared.open(url, options: [:]) { opened in
        result(opened ? "opened" : "failed")
      }
    }
  }
}
