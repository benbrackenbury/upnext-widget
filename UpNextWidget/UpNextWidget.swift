import SwiftUI
import WidgetKit

struct UpNextEntry: TimelineEntry {
    let date: Date
    let snapshot: AgendaSnapshot
}

struct UpNextProvider: TimelineProvider {
    func placeholder(in context: Context) -> UpNextEntry {
        UpNextEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (UpNextEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        Task { completion(await entry(in: context)) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UpNextEntry>) -> Void) {
        Task {
            let entry = await entry(in: context)
            let now = entry.date
            // Redraw when an item starts or ends, when "Tomorrow" becomes "Today",
            // and every half hour to pick up calendar edits made elsewhere.
            let midnight = Calendar.current.startOfDay(for: now.addingTimeInterval(24 * 60 * 60))
            let boundaries = entry.snapshot.items.flatMap { [$0.start, $0.end].compactMap { $0 } }
            let next = (boundaries + [midnight, now.addingTimeInterval(30 * 60)])
                .filter { $0 > now }
                .min()!
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }

    private func entry(in context: Context) async -> UpNextEntry {
        let now = Date()
        let snapshot = await AgendaService.load(now: now, includeMap: context.family == .systemLarge)
        return UpNextEntry(date: now, snapshot: snapshot)
    }
}

struct UpNextWidgetView: View {
    var entry: UpNextEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        AgendaView(snapshot: entry.snapshot, date: entry.date, expanded: family == .systemLarge)
            .containerBackground(AgendaView.card, for: .widget)
    }
}

@main
struct UpNextWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "UpNextWidget", provider: UpNextProvider()) { entry in
            UpNextWidgetView(entry: entry)
        }
        .configurationDisplayName("Up Next")
        .description("Upcoming timed calendar events and reminders for today and tomorrow.")
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

extension AgendaSnapshot {
    static var placeholder: AgendaSnapshot {
        let today = Calendar.current.startOfDay(for: Date())
        let at = { (hour: Int) in Calendar.current.date(byAdding: DateComponents(day: 1, hour: hour), to: today)! }
        return AgendaSnapshot(
            items: [
                AgendaItem(id: "1", kind: .event, title: "Team Standup", start: at(8), end: at(9), colorHex: 0x9500FF),
                AgendaItem(id: "2", kind: .reminder, title: "Send meeting notes", start: at(10), colorHex: 0xFF9500)
            ],
            hasAccess: true
        )
    }
}
