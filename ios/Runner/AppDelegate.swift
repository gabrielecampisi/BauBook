import Flutter
import CoreLocation
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let locator = VetLocator()
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let location = FlutterMethodChannel(name: "it.baubook.app/location", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    location.setMethodCallHandler { [weak self] call, result in
      guard call.method == "current" else { result(FlutterMethodNotImplemented); return }
      self?.locator.start(result)
    }
    let device = FlutterMethodChannel(
      name: "it.baubook.app/device",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    device.setMethodCallHandler { call, result in
      guard call.method == "isPhone" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(UIDevice.current.userInterfaceIdiom == .phone)
    }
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

private final class VetLocator: NSObject, CLLocationManagerDelegate {
  private let manager = CLLocationManager()
  private var result: FlutterResult?
  private var requestId = UUID()
  override init() { super.init(); manager.delegate = self; manager.desiredAccuracy = kCLLocationAccuracyKilometer }
  func start(_ callback: @escaping FlutterResult) {
    guard result == nil else { callback(FlutterError(code: "location_busy", message: nil, details: nil)); return }
    guard CLLocationManager.locationServicesEnabled() else { callback(FlutterError(code: "location_disabled", message: nil, details: nil)); return }
    result = callback
    requestId = UUID()
    let id = requestId
    if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
    else { request() }
    DispatchQueue.main.asyncAfter(deadline: .now() + 25) { [weak self] in if self?.requestId == id { self?.finish(nil, code: "location_timeout") } }
  }
  private func request() {
    switch manager.authorizationStatus {
    case .authorizedAlways, .authorizedWhenInUse: manager.requestLocation()
    case .denied, .restricted: finish(nil, code: "permission_denied")
    default: break
    }
  }
  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { if result != nil { request() } }
  func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) { finish(locations.last) }
  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) { finish(nil) }
  private func finish(_ location: CLLocation?, code: String = "location_unavailable") {
    guard let callback = result else { return }
    result = nil
    if let location { callback([location.coordinate.latitude, location.coordinate.longitude]) }
    else { callback(FlutterError(code: code, message: nil, details: nil)) }
  }
}
