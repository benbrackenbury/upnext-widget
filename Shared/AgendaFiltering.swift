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
}

/// Events that have not finished and timed reminders that are not overdue, through the
/// end of tomorrow. All-day events come first on their day.
enum AgendaFiltering {
    static func endOfTomorrow(now: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: now)) ?? now
    }

    static func selectUpcoming(_ items: [AgendaCandidate], now: Date, calendar: Calendar) -> [AgendaCandidate] {
        let limit = endOfTomorrow(now: now, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        return items
            .filter {
                !$0.isCanceled && !$0.isCompleted && !($0.isAllDay && $0.kind == .reminder)
                    && $0.start < limit && ($0.end ?? $0.start) > now
            }
            .map { item in
                // A holiday that began last week is listed under today.
                var item = item
                if item.isAllDay { item.start = max(item.start, today) }
                return item
            }
            .sorted { ($0.start, $0.isAllDay ? 0 : 1, $0.title) < ($1.start, $1.isAllDay ? 0 : 1, $1.title) }
    }
}
