import SwiftUI
import WidgetKit
#if os(iOS)
import ActivityKit
#endif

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
        if let card = now.card {
            entries += card.timeline(after: now.date).map { Entry(date: $0, card: card) }
        }
        completion(Timeline(entries: entries, policy: .never))
    }
}

struct HourBand: View {
    let hours: [ForecastCard.Hour]
    let card: ForecastCard
    var body: some View {
        Canvas { context, size in
            let values = hours.map { CGFloat($0.degrees ?? 0) }
            let low = values.min() ?? 0
            let span = max(1, (values.max() ?? 0) - low)
            let width = size.width / CGFloat(max(1, values.count))
            let wet = max(1, hours.compactMap(\.amount).max() ?? 1)
            var path = Path()
            for (i, h) in hours.enumerated() {
                let x = (CGFloat(i) + 0.5) * width
                let y = (0.55 - (values[i] - low) / span * 0.47) * size.height
                let point = CGPoint(x: x, y: y)
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
                let rain = CGFloat((h.amount ?? 0) / wet) * size.height * 0.36
                let bar = CGRect(x: x - width * 0.3, y: size.height-rain, width: width*0.6, height: rain)
                context.fill(Path(bar), with: .foreground)
            }
            context.stroke(path, with: .foreground, lineWidth: 2)
        }
        .accessibilityLabel(summary)
    }

    private var summary: String {
        let heading = card.word("temperature") + " · " + (card.unit ?? "°C") + " · " + card.word("precipitation")
        let values = hours.map { hour in
            let amount = hour.amount.map { String(format: "%.2f", $0) } ?? "–"
            return "\(hour.time) \(hour.temperature), \(amount) \(card.rainUnit)"
        }
        return ([heading] + values).joined(separator: ". ")
    }
}

struct ForecastView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    @ViewBuilder private var content: some View {
        if let c = entry.card, c.current(at: entry.date) {
            let stale = entry.date.timeIntervalSince1970 - (c.retrieved ?? c.start) >= 1800
            let source = (stale && !c.demo ? c.word("Stale") + " · " : "") + c.attribution
            let temp = c.temperature + (c.unit?.last.map { String($0) } ?? "")
            let label = "\(source) · \(c.stamp)"
            let air = c.aqi.map { "US AQI \($0) · \(c.airSource ?? "")" } ?? c.word("Air unavailable")
            if c.demo && (family == .accessoryInline || family == .accessoryCircular) {
                Text(c.attribution).font(.headline)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    if c.demo { Text(c.attribution).font(.headline.bold()) }
                    if c.preview == true { Text(c.word("Review")).font(.caption) }
                    switch family {
                    case .accessoryCircular:
                        ZStack {
                            Circle().stroke(.secondary, lineWidth: 2)
                            if let index = c.aqi {
                                Circle().trim(from: 0, to: min(1, CGFloat(index)/300))
                                    .stroke(style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                            }
                            VStack(spacing: 0) {
                                Image(systemName: c.icon).font(.caption2)
                                Text(temp).font(.caption.bold())
                                Text(c.aqi.map { "US \($0)" } ?? "–").font(.caption2)
                            }
                        }.accessibilityElement(children: .ignore)
                            .accessibilityLabel("\(c.city) \(temp) \(c.condition). \(air). \(label)")
                    case .accessoryInline:
                        Text("\(source) · \(c.city) \(temp) · \(c.stamp)")
                    case .accessoryRectangular:
                        VStack(alignment: .leading, spacing: 1) {
                            Label("\(c.city) \(temp)", systemImage: c.icon).bold()
                            Text(c.window ?? c.condition).font(.caption2).lineLimit(1)
                            HourBand(hours: Array(c.hours.prefix(12)),card:c).frame(height: 12)
                            Text(label).font(.caption2).lineLimit(1)
                        }
                    #if os(iOS)
                    case .systemLarge:
                        VStack(alignment: .leading, spacing: 8) {
                            Label(c.city, systemImage: c.icon).font(.title2)
                            Text("\(temp) · \(c.condition)").font(.title.bold())
                            Text(c.window ?? c.summary)
                            HourBand(hours: c.hours,card:c)
                            Text("\(c.hours.count) h · \(c.word("temperature")) \(c.unit ?? "") / \(c.word("precipitation")) \(c.rainUnit)").font(.caption)
                            Text(air).font(.caption)
                            Text(label).font(.caption2)
                        }
                    case .systemSmall, .systemMedium:
                        HStack {
                            VStack(alignment: .leading) {
                                Label(c.city, systemImage: c.icon).bold()
                                Text(temp).font(.largeTitle)
                                Text(c.condition).font(.caption)
                                Text(c.range).font(.caption)
                                Text(label).font(.caption2)
                            }
                            if family == .systemMedium {
                                HourBand(hours: Array(c.hours.prefix(12)),card:c)
                            }
                        }
                    #endif
                    default: Text(label)
                    }
                }
            }
        } else {
            if let card = entry.card {
                VStack(alignment: .leading) {
                    Text(card.age(at: entry.date)).bold()
                    if family != .accessoryCircular && family != .accessoryInline {
                        Text(card.city + " · " + card.stamp).font(.caption2)
                        Text(card.staleWindow(at: entry.date) ?? card.word("Open Mausam JK")).font(.caption2)
                    }
                }.accessibilityLabel(card.city + ". " + card.age(at: entry.date) + ". " + (card.staleWindow(at: entry.date) ?? card.word("Open Mausam JK")))
            } else {
                Label("Open Mausam JK", systemImage: "cloud")
            }
        }
    }

    var body: some View {
        if #available(iOS 17, watchOS 10, *) {
            content.containerBackground(for: .widget) { background }
        } else {
            content.padding(10).background(background)
        }
    }

    @ViewBuilder private var background: some View {
        #if os(watchOS)
        Color.clear
        #else
        let symbol = entry.card.flatMap { $0.current(at: entry.date) ? $0.icon : nil } ?? ""
        let top: Color = {
            if symbol.contains("snow") { return Color(red:0.23,green:0.34,blue:0.47) }
            if symbol.contains("rain") || symbol.contains("drizzle") { return Color(red:0.09,green:0.27,blue:0.34) }
            if symbol.contains("fog") { return Color(red:0.27,green:0.31,blue:0.35) }
            if symbol.contains("moon") { return Color(red:0.12,green:0.14,blue:0.3) }
            if symbol.contains("sun") { return Color(red:0.14,green:0.28,blue:0.46) }
            return Color(red:0.2,green:0.18,blue:0.34)
        }()
        LinearGradient(colors: [top,
                                Color(red:0.06,green:0.08,blue:0.15)], startPoint:.top, endPoint:.bottom)
        #endif
    }
}

struct ForecastWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "MausamForecast", provider: Provider()) { ForecastView(entry: $0) }
            .configurationDisplayName("Mausam JK")
            .description("Your selected city and the next hours in IST.")
            #if os(watchOS)
            .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
            #else
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
            #endif
    }
}

@main
struct ForecastBundle: WidgetBundle {
    var body: some Widget {
        ForecastWidget()
        #if os(iOS)
        if #available(iOS 16.2, *) { DepartureWidget() }
        #endif
    }
}

#if os(iOS)
@available(iOS 16.2, *)
struct DepartureWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: Departure.self) { ctx in
            VStack(alignment: .leading) {
                Text(ctx.attributes.city + " · Departure").bold()
                Text(timerInterval: ctx.attributes.start...ctx.attributes.end, countsDown: true)
                Text(ctx.attributes.outlook)
                Text(ctx.attributes.source).font(.caption)
            }.padding()
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Text(ctx.attributes.city) }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: ctx.attributes.start...ctx.attributes.end, countsDown: true)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(ctx.attributes.outlook + " · " + ctx.attributes.source).font(.caption)
                }
            } compactLeading: { Image(systemName:"clock") }
              compactTrailing: { Text(timerInterval: ctx.attributes.start...ctx.attributes.end, countsDown: true).frame(width:54) }
              minimal: { Image(systemName:"clock") }
        }
    }
}
#endif
