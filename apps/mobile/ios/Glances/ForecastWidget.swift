import SwiftUI
import WidgetKit

struct Entry: TimelineEntry {
    let date: Date
    let card: ForecastCard?
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: Date(), card: nil) }

    private func latest() -> Entry {
        let defaults = UserDefaults(suiteName: ForecastCard.suite)
        return Entry(date: Date(), card: ForecastCard.read(defaults?.data(forKey: ForecastCard.key)))
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(latest())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let now = latest()
        var entries = [now]
        // Pre-schedule expiry even when the phone or network is unavailable.
        if let card = now.card, !card.demo, card.current(at: now.date) {
            entries.append(Entry(date: card.expiry, card: card))
        }
        completion(Timeline(entries: entries, policy: .never))
    }
}

struct ForecastView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    private var background: some View {
        let icon = entry.card?.icon ?? ""
        let color: Color = icon.contains("sun") ? .blue : .indigo
        return LinearGradient(colors: [color, Color(red: 0.025, green: 0.12, blue: 0.23)],
                              startPoint: .topTrailing, endPoint: .bottomLeading)
    }

    @ViewBuilder private var content: some View {
        if let c = entry.card, c.current(at: entry.date) {
            let source = c.demo ? "Demo" : "Open-Meteo"
            switch family {
            case .accessoryInline:
                Text("\(source) · \(c.city) \(c.temperature) · \(c.stamp)")
            case .accessoryRectangular:
                VStack(alignment: .leading) {
                    Label("\(c.city)  \(c.temperature)", systemImage: c.icon).bold()
                    Text(c.condition)
                    Text("\(source) · \(c.stamp)").font(.caption2)
                }
            default:
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(c.city).font(.headline)
                            Spacer()
                            Image(systemName: c.icon).symbolRenderingMode(.multicolor)
                        }
                        Text(c.temperature).font(.system(size: 40, weight: .light))
                        Text(c.condition).font(.subheadline.bold())
                        Text(c.range).font(.caption)
                        Spacer(minLength: 1)
                        Text("\(source) · \(c.stamp)").font(.caption2)
                    }
                    if family == .systemMedium {
                        VStack(spacing: 5) {
                            ForEach(c.hours.prefix(5), id: \.time) { h in
                                HStack {
                                    Text(h.time)
                                    Spacer()
                                    Image(systemName: h.icon).symbolRenderingMode(.multicolor)
                                    Text(h.temperature).frame(width: 38, alignment: .trailing)
                                }
                            }
                        }.font(.caption.bold())
                    }
                }.foregroundStyle(.white)
            }
        } else {
            let text = entry.card == nil ? "Open Mausam JK" : "Expired · Open Mausam JK"
            Label(text, systemImage: "cloud").font(.callout.bold())
        }
    }

    var body: some View {
        if #available(iOS 17.0, *) {
            content.minimumScaleFactor(0.65).containerBackground(for: .widget) { background }
        } else {
            content.minimumScaleFactor(0.65).padding(family == .systemSmall || family == .systemMedium ? 12 : 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background { if family == .systemSmall || family == .systemMedium { background } }
        }
    }
}

@main
struct ForecastWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MausamForecast", provider: Provider()) { ForecastView(entry: $0) }
            .configurationDisplayName("Mausam JK")
            .description("Your selected city and the next few hours in IST.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}
