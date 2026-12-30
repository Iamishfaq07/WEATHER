import Flutter
import UIKit
import BackgroundTasks

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var companion: Companion?
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    ForecastRefresh.shared.register()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    companion = Companion(engineBridge.applicationRegistrar.messenger())
  }
}

// Background refresh is discretionary. Register before launch finishes, then
// wait for Dart to install its handler. The app reads the private API only.
final class ForecastRefresh {
    static let shared = ForecastRefresh()
    private let identifier = (Bundle.main.bundleIdentifier ?? "in.mausamjk.mausamJk") + ".forecast-refresh"
    private let flag = "mausam.presets-active"
    private var channel: FlutterMethodChannel?
    private var current: BGTask?
    private var running = false
    private var registered = false

    func register() {
        registered = BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: .main) {
            [weak self] task in
            guard let self, self.current == nil else {
                task.setTaskCompleted(success: false)
                return
            }
            guard UserDefaults.standard.bool(forKey: self.flag) else {
                task.setTaskCompleted(success: true)
                return
            }
            self.current = task
            _ = self.schedule()
            task.expirationHandler = { [weak self, weak task] in
                DispatchQueue.main.async {
                    guard let task else { return }
                    self?.finish(task, success: false)
                }
            }
            self.runWhenReady()
        }
    }

    func configure(_ methodChannel: FlutterMethodChannel, enabled: Bool) -> Bool {
        channel = methodChannel
        UserDefaults.standard.set(enabled, forKey: flag)
        if !enabled {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier)
            if let task = current { finish(task, success: true) }
            return true
        }
        if current != nil {
            runWhenReady()
            return true
        }
        return schedule()
    }

    private func schedule() -> Bool {
        guard registered, UserDefaults.standard.bool(forKey: flag) else { return false }
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 25 * 60)
        do {
            try BGTaskScheduler.shared.submit(request)
            return true
        } catch {
            return false
        }
    }

    private func runWhenReady() {
        guard let task = current, let channel, !running else { return }
        running = true
        channel.invokeMethod("backgroundRefresh", arguments: nil) { [weak self, weak task] reply in
            guard let task else { return }
            self?.finish(task, success: (reply as? Bool) == true)
        }
    }

    private func finish(_ task: BGTask, success: Bool) {
        guard current === task else { return }
        current = nil
        running = false
        task.expirationHandler = nil
        task.setTaskCompleted(success: success)
    }
}
