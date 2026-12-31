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
    var location: String?
    var colorHex: UInt32
    var hasCoordinates: Bool
    var latitude: Double? = nil
    var longitude: Double? = nil
    var listName: String? = nil
}

enum AgendaDay: Equatable {
    case today
    case tomorrow
    case overdue
}

/// iOS 13 Up Next rules:
/// timed calendar events that have not ended, through the end of tomorrow;
/// incomplete reminders due through the end of tomorrow (including overdue);
/// all-day calendar events stay out (Apple put those on the Calendar widget).
enum AgendaFiltering {
    static func window(now: Date, calendar: Calendar) -> (startOfToday: Date, endOfTomorrow: Date) {
        let startOfToday = calendar.startOfDay(for: now)
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? startOfToday
        let endOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfTomorrow) ?? startOfTomorrow
        return (startOfToday, endOfTomorrow)
    }

    static func selectUpcoming(_ items: [AgendaCandidate], now: Date, calendar: Calendar) -> [AgendaCandidate] {
        let (_, endOfTomorrow) = window(now: now, calendar: calendar)
        return items
            .filter { include($0, now: now, endOfTomorrow: endOfTomorrow) }
            .sorted { lhs, rhs in
                if lhs.start != rhs.start { return lhs.start < rhs.start }
                return lhs.title < rhs.title
            }
    }

    static func include(_ item: AgendaCandidate, now: Date, endOfTomorrow: Date) -> Bool {
        if item.isCanceled || item.isCompleted { return false }
        if item.start >= endOfTomorrow { return false }

        switch item.kind {
        case .event:
            if item.isAllDay { return false }
            let end = item.end ?? item.start
            return end > now
        case .reminder:
            return true
        }
    }

    static func day(for start: Date, now: Date, calendar: Calendar) -> AgendaDay {
        let startOfToday = calendar.startOfDay(for: now)
        if start < startOfToday { return .overdue }
        if calendar.isDate(start, inSameDayAs: now) { return .today }
        return .tomorrow
    }
}
