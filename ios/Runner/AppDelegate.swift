import Flutter
import UIKit
import ActivityKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let workoutNotificationPrefix = "strider.workout.saved."
  private var coachAudio: StriderCoachAudio?
  private var striderLocationChannel: FlutterMethodChannel?
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let notifications = UNUserNotificationCenter.current()
    if notifications.delegate == nil { notifications.delegate = self }
    StriderWatchBridge.shared.activate()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if notification.request.identifier.hasPrefix(workoutNotificationPrefix) {
      completionHandler([.banner, .list])
      return
    }
    super.userNotificationCenter(center, willPresent: notification, withCompletionHandler: completionHandler)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let voiceRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "StriderCoachAudio") {
      coachAudio = StriderCoachAudio(voiceRegistrar.messenger())
    }
    if let watchRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "StriderWatch") {
      StriderWatchBridge.shared.attach(watchRegistrar.messenger())
    }
    if let notifications = engineBridge.pluginRegistry.registrar(forPlugin: "StriderWorkoutNotification") {
      let channel = FlutterMethodChannel(
        name: "strider/social_push",
        binaryMessenger: notifications.messenger()
      )
      let prefix = workoutNotificationPrefix
      channel.setMethodCallHandler { call, result in
        guard call.method == "workoutSaved" else { result(FlutterMethodNotImplemented); return }
        guard let data = call.arguments as? [String: Any],
              let id = data["id"] as? String, !id.isEmpty,
              let title = data["title"] as? String, !title.isEmpty,
              let body = data["body"] as? String, !body.isEmpty else {
          result(FlutterError(code: "invalid", message: "Invalid workout notification", details: nil))
          return
        }
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
          guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            DispatchQueue.main.async { result(nil) }
            return
          }
          let content = UNMutableNotificationContent()
          content.title = title
          content.body = body
          let request = UNNotificationRequest(identifier: prefix + id, content: content, trigger: nil)
          center.add(request) { error in
            DispatchQueue.main.async {
              result(error.map { FlutterError(code: "notification_failed", message: $0.localizedDescription, details: nil) })
            }
          }
        }
      }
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
