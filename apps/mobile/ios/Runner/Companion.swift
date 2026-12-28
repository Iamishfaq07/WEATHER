import Flutter
import UIKit
import AVFoundation
import WidgetKit
import WatchConnectivity
#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
@Generable
private enum ForecastTopic: String {
    case precipitation, dryWindow, temperature, packing, changes, wind, sunlight, overview, unsupported
}
#endif

final class Companion: NSObject, WCSessionDelegate {
    private let store = UserDefaults(suiteName: ForecastCard.suite)
    private let channel: FlutterMethodChannel
    private let speaker = AVSpeechSynthesizer()

    init(_ messenger: FlutterBinaryMessenger) {
        channel = FlutterMethodChannel(name: "in.mausamjk/companion", binaryMessenger: messenger)
        super.init()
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

    private func share(_ bytes: FlutterStandardTypedData?, _ result: @escaping FlutterResult) {
        guard let bytes, let image = UIImage(data: bytes.data),
              let scene = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
              var host = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            result(false)
            return
        }
        while let top = host.presentedViewController { host = top }
        let sheet = UIActivityViewController(activityItems: [image], applicationActivities: nil)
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
