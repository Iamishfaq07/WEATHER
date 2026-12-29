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
        if let card = now.card, !card.demo, card.current(at: now.date) {
            // The current contract expires in one hour. Never advance the
            // current temperature into a later, already expired estimate.
            if let received = card.retrieved {
                let stale = Date(timeIntervalSince1970: received + 1800)
                if stale > now.date && stale < card.expiry {
                    entries.append(Entry(date: stale, card: card))
                }
            }
            entries.append(Entry(date: card.expiry, card: card))
        }
        completion(Timeline(entries: entries, policy: .never))
    }
}

struct HourBand: View {
    let hours: [ForecastCard.Hour]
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
        .accessibilityLabel("Temperature trend and precipitation bars. " + hours.map {
            "\($0.time) \($0.temperature), \($0.amount.map { String($0) } ?? "unknown") mm"
        }.joined(separator: ". "))
    }
}

struct ForecastView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    @ViewBuilder private var content: some View {
        if let c = entry.card, c.current(at: entry.date) {
            let stale = entry.date.timeIntervalSince1970 - (c.retrieved ?? c.start) >= 1800
            let source = c.demo ? "Fictional" : (stale ? "Stale · Open-Meteo" : "Open-Meteo estimate")
            let temp = c.temperature + (c.unit?.last.map { String($0) } ?? "")
            let label = "\(source) · \(c.stamp)"
            let air = c.aqi.map { "US AQI \($0) · \(c.airSource ?? "")" } ?? "Air unavailable"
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
                        Text(c.demo ? "Demo" : c.aqi.map { "US \($0)" } ?? "–").font(.system(size: 9))
                    }
                }.accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(c.city) \(temp) \(c.condition). \(air). \(label)")
            case .accessoryInline:
                Text("\(source) · \(c.city) \(temp) · \(c.stamp)")
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Label("\(c.city) \(temp)", systemImage: c.icon).bold()
                    Text(c.window ?? c.condition).font(.caption2).lineLimit(1)
                    HourBand(hours: Array(c.hours.prefix(12))).frame(height: 12)
                    Text(label).font(.caption2).lineLimit(1)
                }
            #if os(iOS)
            case .systemLarge:
                VStack(alignment: .leading, spacing: 8) {
                    Label(c.city, systemImage: c.icon).font(.title2)
                    Text("\(temp) · \(c.condition)").font(.title.bold())
                    Text(c.window ?? c.summary)
                    HourBand(hours: c.hours)
                    Text("\(c.hours.count) h · temperature \(c.unit ?? "") / precipitation mm").font(.caption)
                    Text(air).font(.caption)
                    Text(label).font(.caption2)
                }
            case .systemSmall, .systemMedium:
                HStack {
                    VStack(alignment: .leading) {
                        Label(c.city, systemImage: c.icon).bold()
                        Text(temp).font(.system(size: 36, weight: .light))
                        Text(c.condition).font(.caption)
                        Text(c.range).font(.caption)
                        Text(label).font(.caption2)
                    }
                    if family == .systemMedium {
                        HourBand(hours: Array(c.hours.prefix(12)))
                    }
                }
            #endif
            default: Text(label)
            }
        } else {
            Label(entry.card == nil ? "Open Mausam JK" : "Expired · Open Mausam JK", systemImage: "cloud")
        }
    }

    var body: some View {
        if #available(iOS 17, watchOS 10, *) {
            content.minimumScaleFactor(0.65).containerBackground(for: .widget) { background }
        } else {
            content.minimumScaleFactor(0.65).padding(10).background(background)
        }
    }

    @ViewBuilder private var background: some View {
        #if os(watchOS)
        Color.clear
        #else
        let sun = entry.card?.icon.contains("sun") == true
        LinearGradient(colors: [sun ? Color(red:0.14,green:0.28,blue:0.46) : Color(red:0.2,green:0.18,blue:0.34),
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
