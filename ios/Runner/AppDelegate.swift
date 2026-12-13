import Flutter
import CoreLocation
import UIKit
import WidgetKit
import UserNotifications
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let locator = VetLocator()
  private let backupFolder = BackupFolderPicker()
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let widgetChannel = FlutterMethodChannel(name: "it.baubook.app/widgets", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    WidgetLinkRouter.shared.channel = widgetChannel
    widgetChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "takeAction": result(WidgetLinkRouter.shared.take())
      case "publish":
        guard let value = call.arguments as? String, value.utf8.count < 500000,
              FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.it.baubook.app.widgets") != nil,
              let defaults = UserDefaults(suiteName: "group.it.baubook.app.widgets") else {
          result(false); return
        }
        defaults.set(value, forKey: "snapshot")
        WidgetCenter.shared.reloadAllTimelines()
        result(true)
      default: result(FlutterMethodNotImplemented)
      }
    }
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
    let backup = FlutterMethodChannel(
      name: "it.baubook.app/backup_folder",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    backup.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "choose": self?.backupFolder.choose(result)
      case "write": BackupFolderPicker.write(call.arguments, result: result)
      default: result(FlutterMethodNotImplemented)
      }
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


// The system file provider grants access to the folder selected by the user.
// A bookmark stays on this device only; it is never exported in the backup.
private final class BackupFolderPicker: NSObject, UIDocumentPickerDelegate {
  private var pending: FlutterResult?

  func choose(_ result: @escaping FlutterResult) {
    guard pending == nil,
          let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
          var presenter = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
      result(FlutterError(code: "folder_unavailable", message: nil, details: nil))
      return
    }
    while let next = presenter.presentedViewController { presenter = next }
    pending = result
    let picker = UIDocumentPickerViewController(forOpeningContentTypes: [.folder], asCopy: false)
    picker.delegate = self
    picker.allowsMultipleSelection = false
    presenter.present(picker, animated: true)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let callback = pending
    pending = nil
    callback?(nil)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let callback = pending
    pending = nil
    guard let url = urls.first else { callback?(nil); return }
    let access = url.startAccessingSecurityScopedResource()
    defer { if access { url.stopAccessingSecurityScopedResource() } }
    do {
      let bookmark = try url.bookmarkData(options: .minimalBookmark,
        includingResourceValuesForKeys: nil, relativeTo: nil)
      callback?("ios-bookmark:" + bookmark.base64EncodedString() + "|" + url.lastPathComponent)
    } catch {
      callback?(FlutterError(code: "folder_access", message: nil, details: nil))
    }
  }

  static func write(_ arguments: Any?, result: @escaping FlutterResult) {
    guard let args = arguments as? [String: Any],
          let encoded = args["bookmark"] as? String,
          let data = Data(base64Encoded: encoded),
          let name = args["name"] as? String,
          name.range(of: #"^baubook_auto_[0-9_]+\.json$"#, options: .regularExpression) != nil,
          let bytes = args["bytes"] as? FlutterStandardTypedData,
          let keep = args["keep"] as? Int else {
      result(FlutterError(code: "folder_arguments", message: nil, details: nil))
      return
    }
    DispatchQueue.global(qos: .utility).async {
      do {
        var stale = false
        let folder = try URL(resolvingBookmarkData: data, options: [],
          relativeTo: nil, bookmarkDataIsStale: &stale)
        guard !stale, folder.startAccessingSecurityScopedResource() else {
          throw CocoaError(.fileWriteNoPermission)
        }
        defer { folder.stopAccessingSecurityScopedResource() }
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordinationError: NSError?
        var operationError: Error?
        coordinator.coordinate(writingItemAt: folder, options: [], error: &coordinationError) { directory in
          do {
            let target = directory.appendingPathComponent(name)
            try bytes.data.write(to: target, options: .atomic)
            let files = try FileManager.default.contentsOfDirectory(at: directory,
                includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])
              .filter {
                $0.lastPathComponent.range(of: #"^baubook_auto_[0-9_]+\.json$"#, options: .regularExpression) != nil &&
                (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
              }
              .sorted { $0.lastPathComponent > $1.lastPathComponent }
            for old in files.dropFirst(max(1, keep)) {
              try? FileManager.default.removeItem(at: old)
            }
          } catch { operationError = error }
        }
        if let error = coordinationError { throw error }
        if let error = operationError { throw error }
        DispatchQueue.main.async { result(true) }
      } catch {
        DispatchQueue.main.async {
          result(FlutterError(code: "folder_write", message: nil, details: nil))
        }
      }
    }
  }
}

final class WidgetLinkRouter {
  static let shared = WidgetLinkRouter()
  var channel: FlutterMethodChannel?
  private var ready = false
  private var pending: [String: String]?
  func take() -> [String: String]? {
    ready = true
    defer { pending = nil }
    return pending
  }
  func handle(_ url: URL) {
    guard url.scheme == "baubook-widget", url.host == "open",
          let action = url.pathComponents.last,
          ["deadlines", "therapy", "animals", "weight", "meal", "expense", "note", "settings"].contains(action) else { return }
    var value = ["action": action]
    if let animal = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "animal" })?.value {
      value["animal"] = animal
    }
    if ready, let channel = channel { channel.invokeMethod("openAction", arguments: value) }
    else { pending = value }
  }
}
