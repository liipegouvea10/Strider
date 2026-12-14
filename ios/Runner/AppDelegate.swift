import Flutter
import UIKit
import ActivityKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var coachAudio: StriderCoachAudio?
  private var striderLocationChannel: FlutterMethodChannel?
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    StriderWatchBridge.shared.activate()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let voiceRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "StriderCoachAudio") {
      coachAudio = StriderCoachAudio(voiceRegistrar.messenger())
    }
    if let watchRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "StriderWatch") {
      StriderWatchBridge.shared.attach(watchRegistrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "StriderLocationPermissions") {
      let channel = FlutterMethodChannel(name: "strider/location_permissions", binaryMessenger: registrar.messenger())
      striderLocationChannel = channel
      channel.setMethodCallHandler { call, result in
        if call.method == "updateRun" {
          guard #available(iOS 16.2, *), ActivityAuthorizationInfo().areActivitiesEnabled,
                let data = call.arguments as? [String: Any], let runID = data["runId"] as? String else { result(nil); return }
          let seconds = max(0, (data["seconds"] as? NSNumber)?.intValue ?? 0)
          let distance = max(0, (data["distanceKm"] as? NSNumber)?.doubleValue ?? 0)
          let paused = data["paused"] as? Bool ?? false
          let state = StriderRunAttributes.ContentState(
            seconds: seconds,
            distanceKm: distance,
            pace: data["pace"] as? String,
            paused: paused,
            timerStart: Date().addingTimeInterval(-Double(seconds))
          )
          Task { @MainActor in
            let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(120))
            if let activity = Activity<StriderRunAttributes>.activities.first(where: { $0.attributes.runID == runID }) {
              await activity.update(content)
            } else if UIApplication.shared.applicationState == .active {
              for stale in Activity<StriderRunAttributes>.activities { await stale.end(nil, dismissalPolicy: .immediate) }
              do { _ = try Activity.request(attributes: StriderRunAttributes(runID: runID), content: content, pushType: nil) }
              catch { /* GPS must continue when Live Activities are unavailable. */ }
            }
            result(nil)
          }
          return
        }
        if call.method == "endRun" {
          let runID = (call.arguments as? [String: Any])?["runId"] as? String
          Task { @MainActor in
            if #available(iOS 16.2, *) {
              for activity in Activity<StriderRunAttributes>.activities where activity.attributes.runID == runID {
                await activity.end(nil, dismissalPolicy: .immediate)
              }
            }
            result(nil)
          }
          return
        }
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
