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
    struct Window: Decodable {
        let end: TimeInterval
        let label: String
    }
    let words: [String:String]?
    let windows: [Window]?
    let preview: Bool?
    let retrieval: String?
    func word(_ key: String) -> String { words?[key] ?? key }
    var attribution: String { word(demo ? "Fictional demo" : "Open-Meteo estimate") }
    var rainUnit: String { unit == "°F" ? "in" : "mm" }
    func staleWindow(at date: Date) -> String? {
        guard !demo, date >= expiry, let next = windows?.first(where: { $0.end > date.timeIntervalSince1970 }) else { return nil }
        return word("Stale") + " · " + attribution + " · " + word("retrieved") + " " + (retrieval ?? stamp) + " · " + next.label
    }
    let demo: Bool
    let start, end: TimeInterval
    let hours: [Hour]

    var expiry: Date { Date(timeIntervalSince1970: end) }
    func current(at date: Date) -> Bool {
        demo || (date.timeIntervalSince1970 >= start && date < expiry)
    }

    /// After expiry, precompute only the age of the saved issue. Advancing
    /// through its weather rows would silently extend the one-hour validity.
    func timeline(after date: Date) -> [Date] {
        guard !demo else { return [] }
        var dates: [Date] = []
        if let retrieved {
            let stale = Date(timeIntervalSince1970: retrieved + 1800)
            if stale > date && stale < expiry { dates.append(stale) }
        }
        for hour in 0..<hours.count {
            let tick = expiry.addingTimeInterval(Double(hour) * 3600)
            if tick > date { dates.append(tick) }
        }
        return dates
    }

    func age(at date: Date) -> String {
        let elapsed = Int((date.timeIntervalSince1970 - (retrieved ?? start)) / 3600)
        if elapsed < 1 { return word("Expired") }
        if elapsed >= hours.count - 1 { return word("Expired") + " · " + word("refresh needed") }
        return word("Expired") + " · \(elapsed) h " + word("ago")
    }

    static func read(_ data: Data?) -> ForecastCard? {
        guard let data, data.count < 16384,
              let value = try? JSONDecoder().decode(Self.self, from: data),
              ["Jammu", "Srinagar", "Sonamarg", "Gulmarg", "Patnitop", "Pahalgam", "Banihal", "Kupwara"].contains(value.city),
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
