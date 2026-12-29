import SwiftUI
import WidgetKit
import WatchConnectivity

final class Receiver: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var card = ForecastCard.read(UserDefaults(suiteName: ForecastCard.suite)?.data(forKey: ForecastCard.key))

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState,
                 error: Error?) {
        if state == .activated { receive(session.receivedApplicationContext) }
    }

    func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        receive(context)
    }

    private func receive(_ context: [String: Any]) {
        guard let bytes = context[ForecastCard.key] as? Data else { return }
        DispatchQueue.main.async {
            self.card = ForecastCard.read(bytes)
            UserDefaults(suiteName: ForecastCard.suite)?.set(bytes, forKey: ForecastCard.key)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

@main
struct MausamWatch: App {
    @StateObject private var receiver = Receiver()
    var body: some Scene {
        WindowGroup {
            TimelineView(.everyMinute) { time in
                if let c = receiver.card, c.current(at: time.date) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(c.city).font(.headline).foregroundStyle(.primary)
                            HStack {
                                Text(c.temperature + (c.unit?.last.map { String($0) } ?? "")).font(.system(size: 47, weight: .light))
                                Spacer()
                                Image(systemName: c.icon).font(.title).symbolRenderingMode(.monochrome)
                            }
                            Text(c.condition).bold()
                            Text(c.range).font(.caption)
                            Text("\(c.demo ? "Fictional" : "Open-Meteo estimate") · \(c.stamp)")
                                .font(.caption2).foregroundStyle(.primary)
                            if !c.demo, let received = c.retrieved, time.date.timeIntervalSince1970 - received >= 1800 {
                                Text("Stale · check phone").font(.caption2)
                            }
                            if let index = c.aqi {
                                Text("US AQI \(index) · \(c.airSource ?? "")").font(.caption2)
                            }
                            Divider()
                            Text(c.summary).font(.caption)
                            ForEach(c.hours.prefix(12), id: \.time) { h in
                                HStack {
                                    Text(h.time)
                                    Spacer()
                                    if let chance = h.probability {
                                        Text("\(chance)%").foregroundStyle(.primary)
                                    }
                                    Image(systemName: h.icon).symbolRenderingMode(.monochrome)
                                    Text(h.temperature).bold()
                                }.font(.caption)
                            }
                        }
                    }.background(LinearGradient(colors: [.blue.opacity(0.35), .black],
                                                startPoint: .top, endPoint: .bottom).ignoresSafeArea())
                } else {
                    VStack {
                        Image(systemName: "iphone.and.arrow.forward").foregroundStyle(.primary)
                        Text(receiver.card == nil ? "Waiting for forecast" : "Forecast expired").bold()
                        Text("Open Mausam JK on your iPhone to sync.").font(.caption)
                    }.multilineTextAlignment(.center)
                }
            }
        }
    }
}
