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
            completion(UpNextEntry(date: Date(), snapshot: .placeholder))
            return
        }
        Task {
            let snapshot = await AgendaService.load()
            completion(UpNextEntry(date: Date(), snapshot: snapshot))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UpNextEntry>) -> Void) {
        Task {
            let now = Date()
            let snapshot = await AgendaService.load(now: now)
            let entry = UpNextEntry(date: now, snapshot: snapshot)
            let next = snapshot.items
                .flatMap { [$0.start, $0.end].compactMap { $0 } }
                .filter { $0 > now }
                .min()
                ?? now.addingTimeInterval(15 * 60)
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }
}

struct UpNextWidgetView: View {
    var entry: UpNextEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let layout: AgendaLayout = {
            switch family {
            case .systemSmall: return .small
            case .systemLarge, .systemExtraLarge: return .large
            default: return .medium
            }
        }()

        AgendaView(
            snapshot: entry.snapshot,
            family: layout,
            showsHeader: true
        )
        .padding(12)
        .containerBackground(for: .widget) {
            Color(uiColor: .systemBackground)
        }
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
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

extension AgendaSnapshot {
    static let placeholder = AgendaSnapshot(
        items: [
            AgendaItem(
                id: "1",
                kind: .event,
                title: "Team Standup",
                start: Date().addingTimeInterval(45 * 60),
                end: Date().addingTimeInterval(75 * 60),
                location: "1 Infinite Loop",
                colorHex: 0x007AFF,
                travelMinutes: 12,
                day: .today,
                isInProgress: false,
                latitude: 37.3349,
                longitude: -122.0090
            ),
            AgendaItem(
                id: "2",
                kind: .reminder,
                title: "Send meeting notes",
                start: Date().addingTimeInterval(2 * 60 * 60),
                end: nil,
                location: nil,
                colorHex: 0xFF9500,
                travelMinutes: nil,
                day: .today,
                isInProgress: false,
                listName: "Reminders"
            ),
            AgendaItem(
                id: "3",
                kind: .event,
                title: "Dentist",
                start: Date().addingTimeInterval(24 * 60 * 60),
                end: Date().addingTimeInterval(25 * 60 * 60),
                location: "Oak Street Clinic",
                colorHex: 0x34C759,
                travelMinutes: nil,
                day: .tomorrow,
                isInProgress: false
            )
        ],
        calendarAccess: true,
        remindersAccess: true
    )
}
