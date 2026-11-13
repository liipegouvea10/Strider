import Flutter
import UIKit
import ActivityKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var striderLocationChannel: FlutterMethodChannel?
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "StriderLocationPermissions") {
      let channel = FlutterMethodChannel(name: "strider/location_permissions", binaryMessenger: registrar.messenger())
      striderLocationChannel = channel
      channel.setMethodCallHandler { call, result in
        if call.method == "updateRun" {
          if #available(iOS 16.2, *) {
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { result(false); return }
            let text = (call.arguments as? [String: Any])?["text"] as? String ?? "Corrida em andamento"
            Task {
              let content = ActivityContent(state: StriderRunAttributes.ContentState(text: text), staleDate: Date().addingTimeInterval(60))
              if let activity = Activity<StriderRunAttributes>.activities.first { await activity.update(content) }
              else if UIApplication.shared.applicationState == .active { _ = try? Activity.request(attributes: StriderRunAttributes(), content: content, pushType: nil) }
            }
          }
          result(nil); return
        }
        if call.method == "endRun" {
          if #available(iOS 16.2, *) { Task { for activity in Activity<StriderRunAttributes>.activities { await activity.end(nil, dismissalPolicy: .immediate) } } }
          result(nil); return
        }
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

@available(iOS 16.1, *)
struct StriderRunAttributes: ActivityAttributes {
 struct ContentState: Codable, Hashable { var text: String }
}
