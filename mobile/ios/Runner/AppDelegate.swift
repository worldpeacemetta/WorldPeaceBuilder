import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let widgetDefaults = UserDefaults(suiteName: "group.com.worldpeacemetta.macrotracker.widgets")
  private var widgetChannel: FlutterMethodChannel?
  private var pendingWidgetAction: String?

  func receiveWidgetAction(_ action: String) {
    pendingWidgetAction = action
    widgetChannel?.invokeMethod("widgetTapped", arguments: nil)
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "atable/home_widgets", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    widgetChannel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { return result(FlutterMethodNotImplemented) }
      switch call.method {
      case "takeAction":
        let action = self.pendingWidgetAction
        self.pendingWidgetAction = nil
        result(action)
      case "publish":
        guard let data = call.arguments as? [String: Any] else {
          return result(FlutterError(code: "invalid_snapshot", message: "Expected widget data", details: nil))
        }
        self.widgetDefaults?.set(data, forKey: "snapshot")
        self.widgetDefaults?.set(data["language"] as? String, forKey: "language")
        self.reloadWidgets()
        result(nil)
      case "clear":
        self.widgetDefaults?.removeObject(forKey: "snapshot")
        self.reloadWidgets()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func reloadWidgets() {
    if #available(iOS 14.0, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
  }
}
