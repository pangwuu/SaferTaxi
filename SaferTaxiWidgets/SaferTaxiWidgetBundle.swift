import WidgetKit
import SwiftUI

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> ()) {
        let entry = SimpleEntry(date: Date())
        completion(entry)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> ()) {
        let entries: [SimpleEntry] = [SimpleEntry(date: Date())]
        let timeline = Timeline(entries: entries, policy: .never)
        completion(timeline)
    }
}

struct SimpleEntry: TimelineEntry {
    let date: Date
}

struct SaferTaxiAppWidgetEntryView: View {
    var entry: Provider.Entry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: "shield.checkered")
                    .foregroundStyle(.cyan)
                Text("SaferTaxi")
                    .font(.caption)
                    .fontWeight(.bold)
            }
            Text("Ride Protection Ready")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .containerBackground(Color(red: 0.08, green: 0.09, blue: 0.15), for: .widget)
    }
}

struct SaferTaxiAppWidget: Widget {
    let kind: String = "SaferTaxiAppWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            SaferTaxiAppWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("SaferTaxi Status")
        .description("Quick access to SaferTaxi ride protection.")
        .supportedFamilies([.systemSmall])
    }
}

@main
struct SaferTaxiWidgetBundle: WidgetBundle {
    var body: some Widget {
        SaferTaxiAppWidget()
        SaferTaxiLiveActivity()
    }
}
