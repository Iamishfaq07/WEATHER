import Foundation

// Run with swiftc on the macOS builder. Do not rely on receiving a watch
// background update to invalidate an old forecast.
@main
struct Check {
    static func main() throws {
        let hour = ["time": "10 AM", "icon": "sun.max.fill", "temperature": "18°"]
        var input: [String: Any] = [
            "city": "Srinagar", "condition": "Sunny", "icon": "sun.max.fill",
            "temperature": "18°", "range": "H: 22° L: 9°", "stamp": "10 AM IST",
            "summary": "Hourly forecast", "demo": false, "start": 100, "end": 3700,
            "hours": Array(repeating: hour, count: 12)
        ]
        func read() throws -> ForecastCard? {
            ForecastCard.read(try JSONSerialization.data(withJSONObject: input))
        }
        let card = try read()!
        precondition(!card.current(at: Date(timeIntervalSince1970: 99)))
        precondition(card.current(at: Date(timeIntervalSince1970: 100)))
        precondition(!card.current(at: card.expiry))
        input["retrieved"] = 200
        input["city"] = "Gulmarg"
        input["hours"] = Array(repeating: hour, count: 24)
        let full = try read()!
        let dates = full.timeline(after: Date(timeIntervalSince1970: 201))
        precondition(dates.count == 25 && dates[1] == full.expiry)
        precondition(dates.dropFirst().allSatisfy { !full.current(at: $0) })
        precondition(full.age(at: dates[3]) == "Expired · 2 h ago")
        precondition(full.age(at: Date(timeIntervalSince1970: 3800)) == "Expired · 1 h ago")
        input["windows"] = [["end": 7300, "label": "Snow"]]
        let stale = try read()!
        precondition(stale.staleWindow(at: stale.expiry)?.contains("Snow") == true)
        precondition(stale.staleWindow(at: Date(timeIntervalSince1970: 7300)) == nil)
        input["demo"] = true
        let demo = try read()!
        precondition(demo.current(at: card.expiry) && demo.timeline(after: card.expiry).isEmpty)
        input["hours"] = [hour]
        let invalid = try read()
        precondition(invalid == nil && ForecastCard.read(Data()) == nil)
    }
}
