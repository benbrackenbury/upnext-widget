import Foundation

/// One calendar event or reminder, already mapped out of EventKit.
struct AgendaCandidate: Equatable {
    enum Kind: Equatable {
        case event
        case reminder
    }

    var id: String
    var kind: Kind
    var title: String
    var start: Date
    var end: Date?
    var isAllDay: Bool
    var isCanceled: Bool
    var isCompleted: Bool
    var colorHex: UInt32
    var latitude: Double? = nil
    var longitude: Double? = nil
    var calendarID: String = ""
}

/// Options from the widget's Edit Widget sheet. The app uses the defaults, which match
/// the original Up Next list: every calendar, reminders, all-day events, today and tomorrow.
struct AgendaFilter: Equatable {
    /// Event calendars to include. `nil` means all of them. Reminders ignore this.
    var calendarIDs: Set<String>? = nil
    var includeReminders = true
    var includeAllDayEvents = true
    /// 1 is the rest of today, 2 is today and tomorrow.
    var dayCount = 2
}

/// Events that have not finished and timed reminders that are not overdue, through the
/// end of tomorrow. All-day events come first on their day.
enum AgendaFiltering {
    static func endOfTomorrow(now: Date, calendar: Calendar) -> Date {
        endOfRange(now: now, calendar: calendar, dayCount: 2)
    }

    static func endOfRange(now: Date, calendar: Calendar, dayCount: Int) -> Date {
        calendar.date(byAdding: .day, value: dayCount, to: calendar.startOfDay(for: now)) ?? now
    }

    static func selectUpcoming(
        _ items: [AgendaCandidate],
        now: Date,
        calendar: Calendar,
        filter: AgendaFilter = AgendaFilter()
    ) -> [AgendaCandidate] {
        let limit = endOfRange(now: now, calendar: calendar, dayCount: filter.dayCount)
        let today = calendar.startOfDay(for: now)
        return items
            .filter { matches($0, now: now, limit: limit, filter: filter) }
            .map { item in
                // A holiday that began last week is listed under today.
                var item = item
                if item.isAllDay { item.start = max(item.start, today) }
                return item
            }
            .sorted { ($0.start, $0.isAllDay ? 0 : 1, $0.title) < ($1.start, $1.isAllDay ? 0 : 1, $1.title) }
    }

    private static func matches(_ item: AgendaCandidate, now: Date, limit: Date, filter: AgendaFilter) -> Bool {
        if item.isCanceled || item.isCompleted { return false }
        if item.isAllDay && item.kind == .reminder { return false }
        if !filter.includeReminders && item.kind == .reminder { return false }
        if !filter.includeAllDayEvents && item.isAllDay { return false }
        if let ids = filter.calendarIDs, item.kind == .event, !ids.contains(item.calendarID) { return false }
        return item.start < limit && (item.end ?? item.start) > now
    }
}
