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

/// iOS 13 Up Next rules: events and reminders with a specific time that have
/// not passed yet, through the end of tomorrow. All-day and overdue items
/// belonged to the Calendar and Reminders widgets.
enum AgendaFiltering {
    static func endOfTomorrow(now: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: 2, to: calendar.startOfDay(for: now)) ?? now
    }

    static func selectUpcoming(_ items: [AgendaCandidate], now: Date, calendar: Calendar) -> [AgendaCandidate] {
        let limit = endOfTomorrow(now: now, calendar: calendar)
        return items
            .filter {
                !$0.isCanceled && !$0.isCompleted && !$0.isAllDay
                    && $0.start < limit && ($0.end ?? $0.start) > now
            }
            .sorted { ($0.start, $0.title) < ($1.start, $1.title) }
    }
}
