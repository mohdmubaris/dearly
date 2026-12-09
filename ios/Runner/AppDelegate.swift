import Flutter
import UIKit
import UserNotifications
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private static let actionsKey = "dearly_push_actions"

  private var pushChannel: FlutterMethodChannel?
  private var pushToken: String?
  private var tokenWaiters: [FlutterResult] = []

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let center = UNUserNotificationCenter.current()
    center.delegate = self as? UNUserNotificationCenterDelegate
    center.setNotificationCategories([AppDelegate.replyCategory()])
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "app.dearly/push",
      binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(nil)
        return
      }
      self.handlePush(call, result: result)
    }
    pushChannel = channel
  }

  private static func replyCategory() -> UNNotificationCategory {
    let reply = UNTextInputNotificationAction(
      identifier: "reply",
      title: "Reply",
      options: [.foreground],
      textInputButtonTitle: "Send",
      textInputPlaceholder: "Write a reply")
    let hug = UNNotificationAction(identifier: "hug", title: "Send a hug back", options: [.foreground])
    return UNNotificationCategory(identifier: "reply", actions: [reply, hug], intentIdentifiers: [], options: [])
  }

  private func handlePush(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "requestPermission":
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
        DispatchQueue.main.async {
          if granted {
            UIApplication.shared.registerForRemoteNotifications()
          }
          result(granted)
        }
      }
    case "getToken":
      fetchToken(result)
    case "takeActions":
      let defaults = UserDefaults.standard
      let actions = defaults.array(forKey: AppDelegate.actionsKey) ?? []
      defaults.removeObject(forKey: AppDelegate.actionsKey)
      result(actions)
    case "available":
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func fetchToken(_ result: @escaping FlutterResult) {
    if let token = pushToken {
      result(token)
      return
    }
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      DispatchQueue.main.async {
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
          self.tokenWaiters.append(result)
          UIApplication.shared.registerForRemoteNotifications()
          DispatchQueue.main.asyncAfter(deadline: .now() + 15) {
            self.finishWaiters(self.pushToken)
          }
        default:
          result(nil)
        }
      }
    }
  }

  private func finishWaiters(_ token: String?) {
    let waiters = tokenWaiters
    tokenWaiters.removeAll()
    for waiter in waiters {
      waiter(token)
    }
  }

  private func remember(_ action: [String: String]) {
    let defaults = UserDefaults.standard
    var actions = defaults.array(forKey: AppDelegate.actionsKey) ?? []
    actions.append(action)
    defaults.set(actions, forKey: AppDelegate.actionsKey)
  }

  override func application(
    _ application: UIApplication,
    didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
  ) {
    let token = deviceToken.map { String(format: "%02x", $0) }.joined()
    pushToken = token
    finishWaiters(token)
    pushChannel?.invokeMethod("token", arguments: token)
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }

  override func application(
    _ application: UIApplication,
    didFailToRegisterForRemoteNotificationsWithError error: Error
  ) {
    print("Ourly push registration failed: \(error.localizedDescription)")
    finishWaiters(nil)
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    guard notification.request.trigger is UNPushNotificationTrigger else {
      super.userNotificationCenter(center, willPresent: notification, withCompletionHandler: completionHandler)
      return
    }
    completionHandler([.banner, .list, .sound])
  }

  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    guard response.notification.request.trigger is UNPushNotificationTrigger else {
      super.userNotificationCenter(center, didReceive: response, withCompletionHandler: completionHandler)
      return
    }
    let info = response.notification.request.content.userInfo
    let target = (info["target"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "home"
    switch response.actionIdentifier {
    case "reply":
      let text = (response as? UNTextInputNotificationResponse)?.userText
        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      if !text.isEmpty {
        remember(["action": "reply", "text": text])
      }
      remember(["action": "open", "target": "chat"])
    case "hug":
      remember(["action": "hug"])
    case UNNotificationDefaultActionIdentifier:
      remember(["action": "open", "target": target])
    default:
      break
    }
    pushChannel?.invokeMethod("actions", arguments: nil)
    completionHandler()
  }
}
