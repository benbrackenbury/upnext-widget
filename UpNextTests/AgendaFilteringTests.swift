import XCTest
@testable import UpNext

final class AgendaFilteringTests: XCTestCase {
    private let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }()

    private var now: Date {
        calendar.date(from: DateComponents(year: 2019, month: 10, day: 20, hour: 9, minute: 0))!
    }

    func testExcludesAllDayEvents() {
        let item = event(title: "Holiday", startHour: 0, durationHours: 24, allDay: true)
        XCTAssertTrue(AgendaFiltering.selectUpcoming([item], now: now, calendar: calendar).isEmpty)
    }

    func testIncludesTimedEventLaterToday() {
        let item = event(title: "Standup", startHour: 10, durationHours: 1)
        XCTAssertEqual(AgendaFiltering.selectUpcoming([item], now: now, calendar: calendar).map(\.title), ["Standup"])
    }

    func testIncludesInProgressEvent() {
        let item = event(title: "Workshop", startHour: 8, durationHours: 3)
        XCTAssertEqual(AgendaFiltering.selectUpcoming([item], now: now, calendar: calendar).map(\.title), ["Workshop"])
    }

    func testExcludesEndedEvent() {
        let item = event(title: "Breakfast", startHour: 7, durationHours: 1)
        XCTAssertTrue(AgendaFiltering.selectUpcoming([item], now: now, calendar: calendar).isEmpty)
    }

    func testIncludesTomorrowTimedEvent() {
        let start = calendar.date(from: DateComponents(year: 2019, month: 10, day: 21, hour: 10))!
        let item = AgendaCandidate(
            id: "d",
            kind: .event,
            title: "Dentist",
            start: start,
            end: start.addingTimeInterval(3600),
            isAllDay: false,
            isCanceled: false,
            isCompleted: false,
            colorHex: 1
        )
        XCTAssertEqual(AgendaFiltering.selectUpcoming([item], now: now, calendar: calendar).map(\.title), ["Dentist"])
    }

    func testExcludesDayAfterTomorrow() {
        let start = calendar.date(from: DateComponents(year: 2019, month: 10, day: 22, hour: 10))!
        let item = AgendaCandidate(
            id: "e",
            kind: .event,
            title: "Too Far",
            start: start,
            end: start.addingTimeInterval(3600),
            isAllDay: false,
            isCanceled: false,
            isCompleted: false,
            colorHex: 1
        )
        XCTAssertTrue(AgendaFiltering.selectUpcoming([item], now: now, calendar: calendar).isEmpty)
    }

    func testIncludesIncompleteReminderAndDropsCompleted() {
        let due = calendar.date(from: DateComponents(year: 2019, month: 10, day: 20, hour: 15))!
        let open = AgendaCandidate(
            id: "r1",
            kind: .reminder,
            title: "Notes",
            start: due,
            end: nil,
            isAllDay: false,
            isCanceled: false,
            isCompleted: false,
            colorHex: 1
        )
        let done = AgendaCandidate(
            id: "r2",
            kind: .reminder,
            title: "Done",
            start: due,
            end: nil,
            isAllDay: false,
            isCanceled: false,
            isCompleted: true,
            colorHex: 1
        )
        XCTAssertEqual(AgendaFiltering.selectUpcoming([open, done], now: now, calendar: calendar).map(\.title), ["Notes"])
    }

    func testMixesRemindersWithCalendarEvents() {
        let event = event(title: "Standup", startHour: 10, durationHours: 1)
        let reminder = AgendaCandidate(
            id: "r",
            kind: .reminder,
            title: "Notes",
            start: calendar.date(from: DateComponents(year: 2019, month: 10, day: 20, hour: 11))!,
            end: nil,
            isAllDay: false,
            isCanceled: false,
            isCompleted: false,
            colorHex: 1
        )
        XCTAssertEqual(
            AgendaFiltering.selectUpcoming([event, reminder], now: now, calendar: calendar).map(\.title),
            ["Standup", "Notes"]
        )
    }

    func testSortsByStartTime() {
        let later = event(title: "Later", startHour: 14, durationHours: 1)
        let sooner = event(title: "Sooner", startHour: 11, durationHours: 1)
        XCTAssertEqual(
            AgendaFiltering.selectUpcoming([later, sooner], now: now, calendar: calendar).map(\.title),
            ["Sooner", "Later"]
        )
    }

    func testExcludesOverdueAndDateOnlyReminders() {
        var overdue = event(title: "Overdue", startHour: 8, durationHours: 0)
        overdue.kind = .reminder
        overdue.end = nil
        var dateOnly = event(title: "Date only", startHour: 12, durationHours: 0, allDay: true)
        dateOnly.kind = .reminder
        dateOnly.end = nil
        XCTAssertTrue(AgendaFiltering.selectUpcoming([overdue, dateOnly], now: now, calendar: calendar).isEmpty)
    }

    func testSubtitleMatchesOriginalWording() throws {
        let midnight = Calendar.current.startOfDay(for: Date())
        let eight = try XCTUnwrap(Calendar.current.date(byAdding: DateComponents(day: 1, hour: 8), to: midnight))
        var item = AgendaItem(id: "1", kind: .event, title: "Off", start: eight, end: eight.addingTimeInterval(3600), colorHex: 0)
        XCTAssertEqual(item.subtitle, "Tomorrow from 8:00 AM to 9:00 AM")
        item.end = nil
        XCTAssertEqual(item.subtitle, "Tomorrow at 8:00 AM")
        XCTAssertEqual(item.shortSubtitle, "Tomorrow, 8:00 AM")
    }

    private func event(title: String, startHour: Int, durationHours: Int, allDay: Bool = false) -> AgendaCandidate {
        let start = calendar.date(from: DateComponents(year: 2019, month: 10, day: 20, hour: startHour))!
        return AgendaCandidate(
            id: title,
            kind: .event,
            title: title,
            start: start,
            end: start.addingTimeInterval(TimeInterval(durationHours * 3600)),
            isAllDay: allDay,
            isCanceled: false,
            isCompleted: false,
            colorHex: 1
        )
    }
}
