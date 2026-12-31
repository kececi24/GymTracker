import Flutter
import Network
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let connectivityHandler = IosConnectivityStreamHandler()
  private var timezoneChannel: FlutterMethodChannel?
  private var connectivityStatusChannel: FlutterMethodChannel?
  private var connectivityEventChannel: FlutterEventChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    guard let messenger = engineBridge.pluginRegistry
      .registrar(forPlugin: "GymTrackerPlatformChannels")?
      .messenger()
    else {
      return
    }

    let tzChannel = FlutterMethodChannel(
      name: "com.gymtracker.app/device_timezone",
      binaryMessenger: messenger
    )
    tzChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "getTimeZone":
        result(TimeZone.autoupdatingCurrent.identifier)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    timezoneChannel = tzChannel

    let statusChannel = FlutterMethodChannel(
      name: "com.gymtracker.app/connectivity_status",
      binaryMessenger: messenger
    )
    statusChannel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "isOnline":
        result(self?.connectivityHandler.currentOnlineState() ?? true)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    connectivityStatusChannel = statusChannel

    let eventChannel = FlutterEventChannel(
      name: "com.gymtracker.app/connectivity",
      binaryMessenger: messenger
    )
    eventChannel.setStreamHandler(connectivityHandler)
    connectivityEventChannel = eventChannel
  }
}

private final class IosConnectivityStreamHandler: NSObject, FlutterStreamHandler {
  private let queue = DispatchQueue(label: "com.gymtracker.app.connectivity")
  private let monitor = NWPathMonitor()
  private var eventSink: FlutterEventSink?
  private var lastOnline: Bool?

  override init() {
    super.init()
    monitor.pathUpdateHandler = { [weak self] path in
      guard let self else { return }
      let online = path.status == .satisfied
      if self.lastOnline == online { return }
      self.lastOnline = online
      let sink = self.eventSink
      DispatchQueue.main.async {
        sink?(online)
      }
    }
    monitor.start(queue: queue)
  }

  deinit {
    monitor.cancel()
  }

  func currentOnlineState() -> Bool {
    queue.sync {
      if let known = lastOnline {
        return known
      }
      return monitor.currentPath.status == .satisfied
    }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
    let initial = queue.sync { () -> Bool in
      self.eventSink = events
      if let known = self.lastOnline {
        return known
      }
      let current = self.monitor.currentPath.status == .satisfied
      self.lastOnline = current
      return current
    }
    DispatchQueue.main.async {
      events(initial)
    }
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    queue.sync {
      self.eventSink = nil
    }
    return nil
  }
}
