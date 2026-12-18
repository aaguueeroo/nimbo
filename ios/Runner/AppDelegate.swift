import AlarmKit
import AppIntents
import Flutter
import SwiftUI
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    AlarmBridge.register(messenger: engineBridge.applicationRegistrar.messenger())
  }
}

/// AlarmKit needs a metadata type; these alarms carry none.
struct WakeMetadata: AlarmMetadata {}

/// The "I'm awake" button on the ringing screen: cancels every alarm left.
struct AwakeIntent: LiveActivityIntent {
  static let title: LocalizedStringResource = "I'm awake"

  func perform() async throws -> some IntentResult {
    AlarmBridge.cancelAll()
    return .result()
  }
}

/// The Dart side is lib/platform/alarm_scheduler.dart.
enum AlarmBridge {
  private static var channel: FlutterMethodChannel?

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "nimbo/alarms", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      Task { @MainActor in
        await handle(call, result: result)
      }
    }
    self.channel = channel
  }

  @MainActor
  private static func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) async {
    switch call.method {
    case "requestPermission":
      result(await requestPermission())
    case "schedule":
      guard let args = call.arguments as? [String: Any],
        let times = args["times"] as? [NSNumber],
        let title = args["title"] as? String,
        let stop = args["stop"] as? String,
        let awake = args["awake"] as? String
      else {
        result(FlutterError(code: "arguments", message: "Bad arguments", details: nil))
        return
      }
      do {
        try await schedule(
          dates: times.map { Date(timeIntervalSince1970: $0.doubleValue / 1000) },
          title: title, stop: stop, awake: awake)
        result(nil)
      } catch AlarmManager.AlarmError.maximumLimitReached {
        cancelAll()
        result(FlutterError(code: "limit", message: "Too many alarms", details: nil))
      } catch {
        cancelAll()
        result(FlutterError(code: "failed", message: error.localizedDescription, details: nil))
      }
    case "cancelAll":
      cancelAll()
      result(nil)
    case "pendingCount":
      result((try? AlarmManager.shared.alarms.count) ?? 0)
    case "isRinging":
      let alarms = (try? AlarmManager.shared.alarms) ?? []
      result(alarms.contains { $0.state == .alerting })
    case "openSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        await UIApplication.shared.open(url)
      }
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private static func requestPermission() async -> Bool {
    switch AlarmManager.shared.authorizationState {
    case .authorized:
      return true
    case .denied:
      return false
    case .notDetermined:
      return (try? await AlarmManager.shared.requestAuthorization()) == .authorized
    @unknown default:
      return false
    }
  }

  private static func schedule(dates: [Date], title: String, stop: String, awake: String)
    async throws
  {
    cancelAll()
    let alert = AlarmPresentation.Alert(
      title: LocalizedStringResource(String.LocalizationValue(title)),
      stopButton: AlarmButton(
        text: LocalizedStringResource(String.LocalizationValue(stop)),
        textColor: .white,
        systemImageName: "stop.circle"),
      secondaryButton: AlarmButton(
        text: LocalizedStringResource(String.LocalizationValue(awake)),
        textColor: .white,
        systemImageName: "sun.max.fill"),
      secondaryButtonBehavior: .custom)
    let attributes = AlarmAttributes<WakeMetadata>(
      presentation: AlarmPresentation(alert: alert),
      tintColor: Color(red: 0.43, green: 0.55, blue: 1.0))

    for date in dates where date > Date() {
      _ = try await AlarmManager.shared.schedule(
        id: UUID(),
        configuration: .alarm(
          schedule: .fixed(date),
          attributes: attributes,
          secondaryIntent: AwakeIntent()))
    }
  }

  static func cancelAll() {
    guard let alarms = try? AlarmManager.shared.alarms else { return }
    for alarm in alarms {
      try? AlarmManager.shared.cancel(id: alarm.id)
    }
  }
}
