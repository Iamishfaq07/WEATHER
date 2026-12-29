import Flutter
import UIKit
import ActivityKit
import UserNotifications
import AVFoundation
import WidgetKit
import WatchConnectivity
#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable
private enum ForecastTopic: String {
    case precipitation, dryWindow, temperature, packing, changes, wind, sunlight, overview, air, timing, visibility, freezing, orchard, snow24, gulmarg, verification, unsupported
}
#endif

final class Companion: NSObject, WCSessionDelegate, UNUserNotificationCenterDelegate {
    private let store = UserDefaults(suiteName: ForecastCard.suite)
    private let channel: FlutterMethodChannel
    private let speaker = AVSpeechSynthesizer()

    init(_ messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(name: "in.mausamjk/companion", binaryMessenger: messenger)
        super.init()
        UNUserNotificationCenter.current().delegate = self
        channel.setMethodCallHandler { [weak self] call, result in
            guard let self else { result(nil); return }
            switch call.method {
            case "sync":
                let bytes = Data((call.arguments as? String ?? "").utf8)
                let snapshot = ForecastCard.read(bytes) == nil ? Data() : bytes
                if snapshot != self.store?.data(forKey: ForecastCard.key) {
                    self.store?.set(snapshot, forKey: ForecastCard.key)
                    WidgetCenter.shared.reloadTimelines(ofKind: "MausamForecast")
                }
                self.send()
                result(nil)
            case "configureRefresh":
                result(ForecastRefresh.shared.configure(self.channel, enabled: (call.arguments as? Bool) == true))
            case "authorize":
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    DispatchQueue.main.async { result(granted) }
                }
            case "notify":
                guard let message = call.arguments as? String else { result(false); return }
                let content = UNMutableNotificationContent()
                content.title = "Mausam JK · Model outlook"
                content.body = message
                content.sound = .default
                let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
                UNUserNotificationCenter.current().add(request) { error in
                    DispatchQueue.main.async { result(error == nil) }
                }
            case "departure":
                guard #available(iOS 16.2, *), ActivityAuthorizationInfo().areActivitiesEnabled,
                      let args = call.arguments as? [String:Any], let minutes = args["minutes"] as? Int,
                      [5,15,30].contains(minutes),
                      let c = ForecastCard.read(self.store?.data(forKey: ForecastCard.key)), !c.demo,
                      c.city == args["place"] as? String, Int(c.start) == args["start"] as? Int,
                      c.current(at: Date()) else { result(false); return }
                let now = Date()
                let end = now.addingTimeInterval(Double(minutes * 60))
                guard end < c.expiry else { result(false); return }
                let attributes = Departure(city: c.city, outlook: c.window ?? c.condition,
                    source: "Open-Meteo estimate · CC BY 4.0 · " + c.stamp, start: now, end: end)
                do {
                    _ = try Activity.request(attributes: attributes,
                        content: ActivityContent(state: Departure.ContentState(), staleDate: end), pushType: nil)
                    result(true)
                } catch { result(false) }
            case "story":
                let args = call.arguments as? [String:Any]
                self.share(args?["png"] as? FlutterStandardTypedData, result, caption: args?["caption"] as? String)
            case "speak":
                let speaking = self.speaker.isSpeaking
                self.speaker.stopSpeaking(at: .immediate)
                if !speaking, let text = call.arguments as? String, !text.isEmpty {
                    let utterance = AVSpeechUtterance(string: String(text.prefix(900)))
                    utterance.voice = AVSpeechSynthesisVoice(language: "en-IN")
                    self.speaker.speak(utterance)
                }
                result(nil)
            case "share":
                self.share(call.arguments as? FlutterStandardTypedData, result)
            case "topic":
                self.classify(call.arguments as? String ?? "", result)
            default: result(FlutterMethodNotImplemented)
            }
        }
        if WCSession.isSupported() {
            WCSession.default.delegate = self
            WCSession.default.activate()
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    private func send() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
              let bytes = store?.data(forKey: ForecastCard.key) else { return }
        do { try session.updateApplicationContext([ForecastCard.key: bytes]) }
        catch { NSLog("Watch sync deferred until the next refresh") }
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        if state == .activated { send() }
    }
    func sessionWatchStateDidChange(_ session: WCSession) { send() }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    private func share(_ bytes: FlutterStandardTypedData?, _ result: @escaping FlutterResult, caption: String? = nil) {
        guard let bytes, let image = UIImage(data: bytes.data),
              let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
              var host = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            result(false)
            return
        }
        while let top = host.presentedViewController { host = top }
        var items: [Any] = [image]
        if let caption { items.append(caption) }
        let sheet = UIActivityViewController(activityItems: items, applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = host.view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: host.view.bounds.midX, y: host.view.bounds.midY, width: 1, height: 1)
        sheet.completionWithItemsHandler = { _, _, _, error in result(error == nil) }
        host.present(sheet, animated: true)
    }

    private func classify(_ question: String, _ result: @escaping FlutterResult) {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), case .available = SystemLanguageModel.default.availability {
            Task { @MainActor in
                do {
                    let session = LanguageModelSession(instructions: """
                    Classify only the weather topic for the next 24 hours. Use dryWindow for outdoor plans,
                    precipitation for rain or snow, sunlight for UV, changes for forecast revisions.
                    Use air for particles, timing for wet or dry windows, visibility for fog, orchard for frost,
                    snow24 for regional snow comparison, gulmarg for elevation profiles, freezing for snow level,
                    verification for model comparisons. Never supply measurements or status.
                    For hazards, travel safety, road status, unrelated topics and ambiguous questions use unsupported.
                    """)
                    let answer = try await session.respond(to: String(question.prefix(180)), generating: ForecastTopic.self)
                    result(answer.content.rawValue)
                } catch { result(nil) }
            }
            return
        }
        #endif
        result(nil)
    }
}
