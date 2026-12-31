import CoreLocation
import EventKit
import Foundation
import MapKit
import WidgetKit

enum AgendaService {
    static let store = EKEventStore()

    static func requestAccess() async -> (calendar: Bool, reminders: Bool) {
        let calendar = await requestCalendar()
        let reminders = await requestReminders()
        return (calendar, reminders)
    }

    static func load(now: Date = Date(), calendar: Calendar = .current) async -> AgendaSnapshot {
        let calendarOK = hasCalendarAccess()
        let remindersOK = hasRemindersAccess()
        guard calendarOK || remindersOK else {
            return AgendaSnapshot(items: [], calendarAccess: false, remindersAccess: false)
        }

        let (_, endOfTomorrow) = AgendaFiltering.window(now: now, calendar: calendar)
        var candidates: [AgendaCandidate] = []

        if calendarOK {
            let predicate = store.predicateForEvents(withStart: now.addingTimeInterval(-12 * 60 * 60), end: endOfTomorrow, calendars: nil)
            for event in store.events(matching: predicate) {
                candidates.append(candidate(from: event))
            }
        }

        if remindersOK {
            let reminders = await incompleteReminders(end: endOfTomorrow)
            candidates.append(contentsOf: reminders.map { candidate(from: $0, calendar: calendar) })
        }

        let selected = AgendaFiltering.selectUpcoming(candidates, now: now, calendar: calendar)
        let travel = await travelMinutes(for: selected, now: now)

        let items = selected.map { item in
            AgendaItem(
                id: item.id,
                kind: item.kind,
                title: item.title,
                start: item.start,
                end: item.end,
                location: item.location,
                colorHex: item.colorHex,
                travelMinutes: item.id == travel?.id ? travel?.minutes : nil,
                day: AgendaFiltering.day(for: item.start, now: now, calendar: calendar),
                isInProgress: item.kind == .event && item.start <= now && (item.end ?? item.start) > now,
                isAllDay: item.isAllDay,
                latitude: item.latitude,
                longitude: item.longitude,
                listName: item.listName
            )
        }

        return AgendaSnapshot(items: items, calendarAccess: calendarOK, remindersAccess: remindersOK)
    }

    static func reloadWidgets() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func hasCalendarAccess() -> Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        return status == .fullAccess || status == .authorized
    }

    static func hasRemindersAccess() -> Bool {
        let status = EKEventStore.authorizationStatus(for: .reminder)
        return status == .fullAccess || status == .authorized
    }

    #if DEBUG
    static func seedSampleDataIfNeeded() async {
        guard hasCalendarAccess() else { return }
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: "UpNext.didSeedSamples") == false else { return }

        let cal = Calendar.current
        let now = Date()

        if let ekCal = store.defaultCalendarForNewEvents {
            let standup = EKEvent(eventStore: store)
            standup.title = "Team Standup"
            standup.startDate = now.addingTimeInterval(45 * 60)
            standup.endDate = standup.startDate.addingTimeInterval(30 * 60)
            standup.location = "1 Infinite Loop, Cupertino"
            standup.structuredLocation = EKStructuredLocation(title: "Apple Park")
            standup.structuredLocation?.geoLocation = CLLocation(latitude: 37.3349, longitude: -122.0090)
            standup.calendar = ekCal
            try? store.save(standup, span: .thisEvent)

            let dentist = EKEvent(eventStore: store)
            dentist.title = "Dentist"
            let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) ?? now
            dentist.startDate = cal.date(bySettingHour: 10, minute: 0, second: 0, of: tomorrow) ?? tomorrow
            dentist.endDate = dentist.startDate.addingTimeInterval(60 * 60)
            dentist.location = "Oak Street Clinic"
            dentist.calendar = ekCal
            try? store.save(dentist, span: .thisEvent)
        }

        if hasRemindersAccess(), let list = store.defaultCalendarForNewReminders() {
            let reminder = EKReminder(eventStore: store)
            reminder.title = "Send meeting notes"
            reminder.calendar = list
            reminder.dueDateComponents = cal.dateComponents(
                [.year, .month, .day, .hour, .minute],
                from: now.addingTimeInterval(2 * 60 * 60)
            )
            try? store.save(reminder, commit: true)
        }

        defaults.set(true, forKey: "UpNext.didSeedSamples")
    }
    #endif

    private static func requestCalendar() async -> Bool {
        if hasCalendarAccess() { return true }
        do {
            return try await store.requestFullAccessToEvents()
        } catch {
            return false
        }
    }

    private static func requestReminders() async -> Bool {
        if hasRemindersAccess() { return true }
        do {
            return try await store.requestFullAccessToReminders()
        } catch {
            return false
        }
    }

    private static func incompleteReminders(end: Date) async -> [EKReminder] {
        await withCheckedContinuation { continuation in
            let predicate = store.predicateForIncompleteReminders(
                withDueDateStarting: nil,
                ending: end,
                calendars: nil
            )
            store.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: reminders ?? [])
            }
        }
    }

    private static func candidate(from event: EKEvent) -> AgendaCandidate {
        AgendaCandidate(
            id: event.eventIdentifier ?? UUID().uuidString,
            kind: .event,
            title: event.title ?? "Event",
            start: event.startDate,
            end: event.endDate,
            isAllDay: event.isAllDay,
            isCanceled: event.status == .canceled,
            isCompleted: false,
            location: event.structuredLocation?.title ?? event.location,
            colorHex: hex(from: event.calendar.cgColor),
            hasCoordinates: event.structuredLocation?.geoLocation != nil,
            latitude: event.structuredLocation?.geoLocation?.coordinate.latitude,
            longitude: event.structuredLocation?.geoLocation?.coordinate.longitude,
            listName: event.calendar.title
        )
    }

    private static func candidate(from reminder: EKReminder, calendar: Calendar) -> AgendaCandidate {
        let comps = reminder.dueDateComponents
        let start = comps.flatMap { calendar.date(from: $0) } ?? Date.distantPast
        let timed = comps?.hour != nil
        return AgendaCandidate(
            id: reminder.calendarItemIdentifier,
            kind: .reminder,
            title: reminder.title ?? "Reminder",
            start: start,
            end: nil,
            isAllDay: !timed,
            isCanceled: false,
            isCompleted: reminder.isCompleted,
            location: reminder.location,
            colorHex: hex(from: reminder.calendar.cgColor),
            hasCoordinates: false,
            listName: reminder.calendar.title
        )
    }

    private static func travelMinutes(for items: [AgendaCandidate], now: Date) async -> (id: String, minutes: Int)? {
        guard let next = items.first(where: { $0.kind == .event && $0.start > now && $0.hasCoordinates }) else {
            return nil
        }
        guard let event = store.event(withIdentifier: next.id),
              let coord = event.structuredLocation?.geoLocation?.coordinate else {
            return nil
        }

        let request = MKDirections.Request()
        request.source = MKMapItem.forCurrentLocation()
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: coord))
        request.transportType = .automobile
        request.departureDate = now

        let directions = MKDirections(request: request)
        do {
            let eta = try await directions.calculateETA()
            return (next.id, Int(eta.expectedTravelTime / 60))
        } catch {
            return nil
        }
    }

    private static func hex(from color: CGColor) -> UInt32 {
        guard let comps = color.components, comps.count >= 3 else { return 0x007AFF }
        let r = UInt32((comps[0] * 255).rounded())
        let g = UInt32((comps[1] * 255).rounded())
        let b = UInt32((comps[2] * 255).rounded())
        return (r << 16) | (g << 8) | b
    }
}
