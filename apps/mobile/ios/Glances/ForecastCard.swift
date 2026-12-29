import Foundation

/// Wire format shared by the phone, WidgetKit and the paired Watch.
/// Timestamps are epoch seconds. Hour labels and the issue time are already in IST.
struct ForecastCard: Decodable {
    struct Hour: Decodable {
        let time, icon, temperature: String
        let probability: Int?
        let amount, degrees: Double?
        let snow: Double?
    }

    static let suite = "group.in.mausamjk.mausamJk"
    static let key = "forecast-v1"

    let city, condition, icon, temperature, range, stamp, summary: String
    let aqi: Int?
    let airSource, window, unit: String?
    let retrieved: TimeInterval?
    let demo: Bool
    let start, end: TimeInterval
    let hours: [Hour]

    var expiry: Date { Date(timeIntervalSince1970: end) }
    func current(at date: Date) -> Bool {
        demo || (date.timeIntervalSince1970 >= start && date < expiry)
    }

    static func read(_ data: Data?) -> ForecastCard? {
        guard let data, data.count < 16384,
              let value = try? JSONDecoder().decode(Self.self, from: data),
              ["Jammu", "Srinagar"].contains(value.city),
              value.end - value.start == 3600, [12, 24].contains(value.hours.count)
        else { return nil }
        return value
    }
}

#if os(iOS)
import ActivityKit

@available(iOS 16.2, *)
struct Departure: ActivityAttributes {
    struct ContentState: Codable, Hashable {}
    let city, outlook, source: String
    let start, end: Date
}
#endif
