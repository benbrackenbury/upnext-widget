import SwiftUI

struct AgendaItem: Identifiable {
    var id: String
    var kind: AgendaCandidate.Kind
    var title: String
    var start: Date
    var end: Date?
    var isAllDay = false
    var colorHex: UInt32
    var travelMinutes: Int?

    var color: Color {
        Color(hex: colorHex)
    }

    /// "Tomorrow from 8:00 AM to 9:00 AM", or "Tomorrow at 8:00 AM" with no end time.
    var subtitle: String {
        let day = Self.dayFormatter.string(from: start)
        if isAllDay { return "\(day), all day" }
        let from = Self.time(start)
        guard let end, end > start else { return "\(day) at \(from)" }
        return "\(day) from \(from) to \(Self.time(end))"
    }

    /// "Tomorrow, 8:00 AM", for widgets too narrow for the full line.
    var shortSubtitle: String {
        isAllDay ? subtitle : "\(Self.dayFormatter.string(from: start)), \(Self.time(start))"
    }

    /// Newer iOS versions put a narrow space before AM/PM. The original used a full one.
    private static func time(_ date: Date) -> String {
        timeFormatter.string(from: date).replacingOccurrences(of: "\u{202F}", with: " ")
    }

    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        formatter.doesRelativeDateFormatting = true
        return formatter
    }()

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter
    }()
}

struct AgendaSnapshot {
    var items: [AgendaItem] = []
    var hasAccess = false
    var map: UIImage?
    /// The item that `map` shows.
    var mapItemID: String?

    /// The first rows, keeping the last one for the next timed item when all-day events would fill them all.
    func rows(limit: Int) -> [AgendaItem] {
        let first = items.prefix(limit)
        guard first.allSatisfy(\.isAllDay),
              let timed = items.dropFirst(limit).first(where: { !$0.isAllDay })
        else { return Array(first) }
        return first.dropLast() + [timed]
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
