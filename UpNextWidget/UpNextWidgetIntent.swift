import AppIntents
import EventKit
import WidgetKit

/// Shown when you tap the widget on the Home Screen while it's jiggling, or choose Edit Widget.
struct UpNextWidgetIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "Up Next"
    static var description: IntentDescription = "Choose which events appear, and whether to show the map and weather."

    @Parameter(title: "Calendars")
    var calendars: [CalendarEntity]?

    @Parameter(title: "Days", default: .todayAndTomorrow)
    var lookAhead: LookAhead

    @Parameter(title: "Show Reminders", default: true)
    var showReminders: Bool

    @Parameter(title: "Show All-Day Events", default: true)
    var showAllDayEvents: Bool

    @Parameter(title: "Show Map", default: true)
    var showMap: Bool

    @Parameter(title: "Show Weather", default: false)
    var showWeather: Bool

    var agendaFilter: AgendaFilter {
        AgendaFilter(
            calendarIDs: {
                guard let calendars, !calendars.isEmpty else { return nil }
                return Set(calendars.map(\.id))
            }(),
            includeReminders: showReminders,
            includeAllDayEvents: showAllDayEvents,
            dayCount: lookAhead.dayCount
        )
    }
}

enum LookAhead: String, AppEnum, CaseIterable {
    case today
    case todayAndTomorrow

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Days"
    static var caseDisplayRepresentations: [LookAhead: DisplayRepresentation] = [
        .today: "Today",
        .todayAndTomorrow: "Today and Tomorrow"
    ]

    var dayCount: Int {
        switch self {
        case .today: 1
        case .todayAndTomorrow: 2
        }
    }
}

struct CalendarEntity: AppEntity {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Calendar"
    static var defaultQuery = CalendarEntityQuery()

    var id: String
    var title: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: LocalizedStringResource(stringLiteral: title))
    }
}

struct CalendarEntityQuery: EntityQuery {
    func entities(for identifiers: [CalendarEntity.ID]) async throws -> [CalendarEntity] {
        calendars().filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [CalendarEntity] {
        calendars()
    }

    private func calendars() -> [CalendarEntity] {
        guard AgendaService.hasCalendarAccess() else { return [] }
        return AgendaService.store.calendars(for: .event)
            .map { CalendarEntity(id: $0.calendarIdentifier, title: $0.title) }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }
}
