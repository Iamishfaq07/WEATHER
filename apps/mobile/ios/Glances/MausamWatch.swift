import SwiftUI
import WatchConnectivity

final class Receiver: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var card = ForecastCard.read(UserDefaults.standard.data(forKey: ForecastCard.key))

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
            UserDefaults.standard.set(bytes, forKey: ForecastCard.key)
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
                            Text(c.city).font(.headline).foregroundStyle(.cyan)
                            HStack {
                                Text(c.temperature).font(.system(size: 47, weight: .light))
                                Spacer()
                                Image(systemName: c.icon).font(.title).symbolRenderingMode(.multicolor)
                            }
                            Text(c.condition).bold()
                            Text(c.range).font(.caption)
                            Text("\(c.demo ? "Demo" : "Open-Meteo") · \(c.stamp)")
                                .font(.caption2).foregroundStyle(.cyan)
                            Divider()
                            Text(c.summary).font(.caption)
                            ForEach(c.hours, id: \.time) { h in
                                HStack {
                                    Text(h.time)
                                    Spacer()
                                    if let chance = h.probability {
                                        Text("\(chance)%").foregroundStyle(.cyan)
                                    }
                                    Image(systemName: h.icon).symbolRenderingMode(.multicolor)
                                    Text(h.temperature).bold()
                                }.font(.caption)
                            }
                        }
                    }.background(LinearGradient(colors: [.blue.opacity(0.35), .black],
                                                startPoint: .top, endPoint: .bottom).ignoresSafeArea())
                } else {
                    VStack {
                        Image(systemName: "iphone.and.arrow.forward").foregroundStyle(.cyan)
                        Text(receiver.card == nil ? "Waiting for forecast" : "Forecast expired").bold()
                        Text("Open Mausam JK on your iPhone to sync.").font(.caption)
                    }.multilineTextAlignment(.center)
                }
            }
        }
    }
}
