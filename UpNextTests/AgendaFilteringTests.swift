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
            location: nil,
            colorHex: 1,
            hasCoordinates: false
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
            location: nil,
            colorHex: 1,
            hasCoordinates: false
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
            location: nil,
            colorHex: 1,
            hasCoordinates: false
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
            location: nil,
            colorHex: 1,
            hasCoordinates: false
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
            location: nil,
            colorHex: 1,
            hasCoordinates: false,
            listName: "Reminders"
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

    func testOverdueReminderIsTodayBoundary() {
        let yesterday = calendar.date(from: DateComponents(year: 2019, month: 10, day: 19, hour: 18))!
        XCTAssertEqual(AgendaFiltering.day(for: yesterday, now: now, calendar: calendar), .overdue)
        XCTAssertEqual(AgendaFiltering.day(for: now, now: now, calendar: calendar), .today)
        let tomorrow = calendar.date(from: DateComponents(year: 2019, month: 10, day: 21, hour: 9))!
        XCTAssertEqual(AgendaFiltering.day(for: tomorrow, now: now, calendar: calendar), .tomorrow)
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
            location: nil,
            colorHex: 1,
            hasCoordinates: false
        )
    }
}
