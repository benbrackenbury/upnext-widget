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

    func testListsAllDayEventsBeforeTimedOnes() {
        let meeting = event(title: "Meeting", startHour: 10, durationHours: 1)
        let holiday = event(title: "Public Holiday", startHour: 0, durationHours: 24, allDay: true)
        XCTAssertEqual(
            AgendaFiltering.selectUpcoming([meeting, holiday], now: now, calendar: calendar).map(\.title),
            ["Public Holiday", "Meeting"]
        )
    }

    func testListsOngoingMultiDayEventUnderToday() {
        var trip = event(title: "Trip", startHour: 0, durationHours: 48, allDay: true)
        trip.start = calendar.date(byAdding: .day, value: -3, to: trip.start)!
        let selected = AgendaFiltering.selectUpcoming([trip], now: now, calendar: calendar)
        XCTAssertEqual(selected.map(\.start), [calendar.startOfDay(for: now)])
    }

    func testExcludesAllDayEventThatHasFinished() {
        var holiday = event(title: "Yesterday", startHour: 0, durationHours: 0, allDay: true)
        holiday.start = calendar.date(byAdding: .day, value: -1, to: holiday.start)!
        XCTAssertTrue(AgendaFiltering.selectUpcoming([holiday], now: now, calendar: calendar).isEmpty)
    }

    func testAllDayEventsLeaveARowForTheNextTimedItem() {
        let item = { (title: String, allDay: Bool) in
            AgendaItem(id: title, kind: .event, title: title, start: self.now, isAllDay: allDay, colorHex: 0)
        }
        let holidays = [item("Holiday", true), item("Birthday", true)]
        let busy = AgendaSnapshot(items: holidays + [item("Meeting", false)])
        XCTAssertEqual(busy.rows(limit: 2).map(\.title), ["Holiday", "Meeting"])
        XCTAssertEqual(busy.rows(limit: 6).map(\.title), ["Holiday", "Birthday", "Meeting"])
        XCTAssertEqual(AgendaSnapshot(items: holidays).rows(limit: 2).map(\.title), ["Holiday", "Birthday"])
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

    func testTodayOnlyDropsTomorrowEvents() {
        let laterToday = event(title: "Later today", startHour: 16, durationHours: 1)
        let tomorrow = AgendaCandidate(
            id: "t",
            kind: .event,
            title: "Tomorrow",
            start: calendar.date(from: DateComponents(year: 2019, month: 10, day: 21, hour: 10))!,
            end: calendar.date(from: DateComponents(year: 2019, month: 10, day: 21, hour: 11))!,
            isAllDay: false,
            isCanceled: false,
            isCompleted: false,
            colorHex: 1
        )
        var filter = AgendaFilter()
        filter.dayCount = 1
        XCTAssertEqual(
            AgendaFiltering.selectUpcoming([laterToday, tomorrow], now: now, calendar: calendar, filter: filter).map(\.title),
            ["Later today"]
        )
    }

    func testHidesRemindersAndAllDayEventsWhenAsked() {
        let meeting = event(title: "Meeting", startHour: 10, durationHours: 1)
        let holiday = event(title: "Holiday", startHour: 0, durationHours: 24, allDay: true)
        var reminder = event(title: "Notes", startHour: 11, durationHours: 0)
        reminder.kind = .reminder
        reminder.end = nil
        var noReminders = AgendaFilter()
        noReminders.includeReminders = false
        XCTAssertEqual(
            AgendaFiltering.selectUpcoming([meeting, holiday, reminder], now: now, calendar: calendar, filter: noReminders).map(\.title),
            ["Holiday", "Meeting"]
        )
        var noAllDay = AgendaFilter()
        noAllDay.includeAllDayEvents = false
        XCTAssertEqual(
            AgendaFiltering.selectUpcoming([meeting, holiday, reminder], now: now, calendar: calendar, filter: noAllDay).map(\.title),
            ["Meeting", "Notes"]
        )
    }

    func testKeepsOnlyTheChosenCalendarsAndStillShowsReminders() {
        var work = event(title: "Standup", startHour: 10, durationHours: 1)
        work.calendarID = "work"
        var home = event(title: "Dinner", startHour: 18, durationHours: 1)
        home.calendarID = "home"
        var reminder = event(title: "Notes", startHour: 11, durationHours: 0)
        reminder.kind = .reminder
        reminder.end = nil
        var filter = AgendaFilter()
        filter.calendarIDs = ["work"]
        XCTAssertEqual(
            AgendaFiltering.selectUpcoming([work, home, reminder], now: now, calendar: calendar, filter: filter).map(\.title),
            ["Standup", "Notes"]
        )
    }

    func testSubtitleMatchesOriginalWording() throws {
        let midnight = Calendar.current.startOfDay(for: Date())
        let eight = try XCTUnwrap(Calendar.current.date(byAdding: DateComponents(day: 1, hour: 8), to: midnight))
        var item = AgendaItem(id: "1", kind: .event, title: "Off", start: eight, end: eight.addingTimeInterval(3600), colorHex: 0)
        XCTAssertEqual(item.subtitle, "Tomorrow from 8:00 AM to 9:00 AM")
        item.end = nil
        XCTAssertEqual(item.subtitle, "Tomorrow at 8:00 AM")
        XCTAssertEqual(item.shortSubtitle, "Tomorrow, 8:00 AM")
        item.isAllDay = true
        XCTAssertEqual(item.subtitle, "Tomorrow, all day")
        XCTAssertEqual(item.shortSubtitle, "Tomorrow, all day")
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
