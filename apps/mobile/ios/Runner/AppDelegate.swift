import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let complete = UNNotificationAction(
      identifier: "HEPET_COMPLETE",
      title: "已完成",
      options: [.foreground]
    )
    let snooze = UNNotificationAction(
      identifier: "HEPET_SNOOZE",
      title: "稍后提醒",
      options: [.foreground]
    )
    let careTaskCategory = UNNotificationCategory(
      identifier: "HEPET_CARE_TASK",
      actions: [complete, snooze],
      intentIdentifiers: [],
      options: []
    )
    let openConfirmation = UNNotificationAction(
      identifier: "HEPET_COMPLETE",
      title: "打开确认",
      options: [.foreground]
    )
    let highRiskCategory = UNNotificationCategory(
      identifier: "HEPET_HIGH_RISK_TASK",
      actions: [openConfirmation, snooze],
      intentIdentifiers: [],
      options: []
    )
    UNUserNotificationCenter.current().setNotificationCategories([
      careTaskCategory,
      highRiskCategory,
    ])
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
