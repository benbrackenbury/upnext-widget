import Foundation
import SwiftUI

struct AgendaItem: Identifiable, Hashable {
    var id: String
    var kind: AgendaCandidate.Kind
    var title: String
    var start: Date
    var end: Date?
    var location: String?
    var colorHex: UInt32
    var travelMinutes: Int?
    var day: AgendaDay
    var isInProgress: Bool
    var isAllDay: Bool = false
    var latitude: Double? = nil
    var longitude: Double? = nil
    var listName: String? = nil

    var coordinate: (lat: Double, lon: Double)? {
        guard let latitude, let longitude else { return nil }
        return (latitude, longitude)
    }

    var leadingTime: String {
        if isInProgress { return "Now" }
        if day == .tomorrow { return "Tomorrow" }
        if day == .overdue { return "Overdue" }
        return timeLabel
    }

    var color: Color {
        Color(hex: colorHex)
    }

    var timeLabel: String {
        if isAllDay { return "All Day" }
        return AgendaItem.timeFormatter.string(from: start)
    }

    var endTimeLabel: String? {
        guard let end, kind == .event else { return nil }
        return AgendaItem.timeFormatter.string(from: end)
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .none
        return formatter
    }()
}

struct AgendaSnapshot: Hashable {
    var items: [AgendaItem]
    var calendarAccess: Bool
    var remindersAccess: Bool

    static let empty = AgendaSnapshot(items: [], calendarAccess: false, remindersAccess: false)

    var hasAnyAccess: Bool { calendarAccess || remindersAccess }
}

extension Color {
    init(hex: UInt32) {
        let r = Double((hex >> 16) & 0xFF) / 255
        let g = Double((hex >> 8) & 0xFF) / 255
        let b = Double(hex & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}
