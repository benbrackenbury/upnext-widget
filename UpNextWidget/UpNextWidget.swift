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
            // All-day events end a second before midnight, which would use up the midnight refresh.
            let boundaries = entry.snapshot.items.filter { !$0.isAllDay }.flatMap { [$0.start, $0.end].compactMap { $0 } }
            let next = (boundaries + [midnight, now.addingTimeInterval(30 * 60)])
                .filter { $0 > now }
                .min()!
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }

    private func entry(in context: Context) async -> UpNextEntry {
        let now = Date()
        let snapshot = await AgendaService.load(now: now, mapSize: mapSize(in: context))
        return UpNextEntry(date: now, snapshot: snapshot)
    }

    private func mapSize(in context: Context) -> CGSize? {
        let size = context.displaySize
        switch AgendaView.Layout(context.family) {
        case .small, .medium: return nil
        case .large, .tall, .app: return CGSize(width: size.width - 32, height: size.height * 0.6)
        case .wide: return CGSize(width: size.width / 2, height: size.height - 32)
        }
    }
}

extension AgendaView.Layout {
    init(_ family: WidgetFamily) {
        if #available(iOS 27.0, *), family == .systemExtraLargePortrait {
            self = .tall
            return
        }
        switch family {
        case .systemSmall: self = .small
        case .systemLarge: self = .large
        case .systemExtraLarge: self = .wide
        default: self = .medium
        }
    }
}

struct UpNextWidgetView: View {
    var entry: UpNextEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        AgendaView(snapshot: entry.snapshot, layout: .init(family))
            .containerBackground(AgendaView.card, for: .widget)
    }
}

@main
struct UpNextWidget: Widget {
    private static var families: [WidgetFamily] {
        var families: [WidgetFamily] = [.systemSmall, .systemMedium, .systemLarge, .systemExtraLarge]
        if #available(iOS 27.0, *) {
            families.append(.systemExtraLargePortrait)
        }
        return families
    }

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "UpNextWidget", provider: UpNextProvider()) { entry in
            UpNextWidgetView(entry: entry)
        }
        .configurationDisplayName("Up Next")
        .description("Calendar events and timed reminders for today and tomorrow.")
        .supportedFamilies(Self.families)
        // iPad can also place small widgets on its Lock Screen.
        .disfavoredLocations([.lockScreen], for: Self.families)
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
                AgendaItem(id: "2", kind: .reminder, title: "Send meeting notes", start: at(10), colorHex: 0xFF9500),
                AgendaItem(id: "3", kind: .event, title: "Lunch with Alex", start: at(12), end: at(13), colorHex: 0x34C759),
                AgendaItem(id: "4", kind: .event, title: "Design Review", start: at(15), end: at(16), colorHex: 0x9500FF),
                AgendaItem(id: "5", kind: .reminder, title: "Pick up parcel", start: at(17), colorHex: 0xFF9500),
                AgendaItem(id: "6", kind: .event, title: "Dinner", start: at(19), end: at(21), colorHex: 0x34C759)
            ],
            hasAccess: true
        )
    }
}
