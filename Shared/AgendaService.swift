import CoreLocation
import EventKit
import Foundation
import MapKit
import WidgetKit

enum AgendaService {
    static let store = EKEventStore()

    private static let locationManager = CLLocationManager()

    static func requestAccess() async {
        _ = await requestCalendar()
        _ = await requestReminders()
        locationManager.requestWhenInUseAuthorization()
    }

    static func load(
        now: Date = Date(),
        calendar: Calendar = .current,
        mapSize: CGSize?,
        filter: AgendaFilter = AgendaFilter()
    ) async -> AgendaSnapshot {
        let calendarOK = hasCalendarAccess()
        let remindersOK = hasRemindersAccess()
        guard calendarOK || remindersOK else { return AgendaSnapshot() }

        let end = AgendaFiltering.endOfRange(now: now, calendar: calendar, dayCount: filter.dayCount)
        var candidates: [AgendaCandidate] = []

        if calendarOK {
            let calendars = selectedEventCalendars(filter)
            if calendars?.isEmpty != true {
                let predicate = store.predicateForEvents(withStart: now, end: end, calendars: calendars)
                candidates += store.events(matching: predicate).map(candidate(from:))
            }
        }
        if remindersOK, filter.includeReminders {
            candidates += await incompleteReminders(from: now, to: end).compactMap { candidate(from: $0, calendar: calendar) }
        }

        let selected = AgendaFiltering.selectUpcoming(candidates, now: now, calendar: calendar, filter: filter)
        let destination = selected.first { !$0.isAllDay && $0.start > now && $0.latitude != nil }
        // Only layouts with a map show these. WidgetKit keeps the old content on
        // screen until the timeline returns, so neither lookup may hold it up for long.
        async let travelLookup = mapSize != nil ? withTimeout(seconds: 8) { await travelMinutes(to: destination, now: now) } : nil
        async let mapLookup = mapSize != nil ? withTimeout(seconds: 8) { await mapImage(of: destination, size: mapSize!) } : nil
        let (travel, map) = await (travelLookup, mapLookup)

        let items = selected.map { item in
            AgendaItem(
                id: item.id,
                kind: item.kind,
                title: item.title,
                start: item.start,
                end: item.end,
                isAllDay: item.isAllDay,
                colorHex: item.colorHex,
                travelMinutes: item.id == destination?.id ? travel : nil
            )
        }
        return AgendaSnapshot(items: items, hasAccess: true, map: map, mapItemID: destination?.id)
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

    #if DEBUG && targetEnvironment(simulator)
    static func seedSampleDataIfNeeded() async {
        guard hasCalendarAccess() else { return }
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: "UpNext.didSeedSamples") == false else { return }

        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date()))!

        let samples = EKCalendar(for: .event, eventStore: store)
        samples.title = "Up Next Samples"
        samples.cgColor = CGColor(srgbRed: 165 / 255, green: 56 / 255, blue: 1, alpha: 1)
        samples.source = store.defaultCalendarForNewEvents?.source
        try? store.saveCalendar(samples, commit: true)

        let event = EKEvent(eventStore: store)
        event.title = "Off"
        event.startDate = cal.date(bySettingHour: 8, minute: 0, second: 0, of: tomorrow)
        event.endDate = cal.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow)
        event.structuredLocation = EKStructuredLocation(title: "Apple Park")
        event.structuredLocation?.geoLocation = CLLocation(latitude: 37.3349, longitude: -122.0090)
        event.calendar = samples
        try? store.save(event, span: .thisEvent)

        if hasRemindersAccess(), let list = store.defaultCalendarForNewReminders() {
            let reminder = EKReminder(eventStore: store)
            reminder.title = "Put the bins out"
            reminder.calendar = list
            reminder.dueDateComponents = cal.dateComponents([.year, .month, .day], from: tomorrow)
            reminder.dueDateComponents?.hour = 6
            reminder.dueDateComponents?.minute = 45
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

    private static func incompleteReminders(from start: Date, to end: Date) async -> [EKReminder] {
        await withCheckedContinuation { continuation in
            let predicate = store.predicateForIncompleteReminders(
                withDueDateStarting: start,
                ending: end,
                calendars: nil
            )
            store.fetchReminders(matching: predicate) { reminders in
                continuation.resume(returning: reminders ?? [])
            }
        }
    }

    /// `nil` asks EventKit for every calendar. An empty array means the chosen calendars are gone.
    private static func selectedEventCalendars(_ filter: AgendaFilter) -> [EKCalendar]? {
        guard let ids = filter.calendarIDs else { return nil }
        return store.calendars(for: .event).filter { ids.contains($0.calendarIdentifier) }
    }

    private static func candidate(from event: EKEvent) -> AgendaCandidate {
        let coordinate = event.structuredLocation?.geoLocation?.coordinate
        return AgendaCandidate(
            // Occurrences of a recurring event share an eventIdentifier.
            id: "\(event.eventIdentifier ?? event.title ?? "")-\(event.startDate.timeIntervalSince1970)",
            kind: .event,
            title: event.title ?? "Event",
            start: event.startDate,
            end: event.endDate,
            isAllDay: event.isAllDay,
            isCanceled: event.status == .canceled,
            isCompleted: false,
            colorHex: hex(from: event.calendar.cgColor),
            latitude: coordinate?.latitude,
            longitude: coordinate?.longitude,
            calendarID: event.calendar.calendarIdentifier
        )
    }

    private static func candidate(from reminder: EKReminder, calendar: Calendar) -> AgendaCandidate? {
        guard let due = reminder.dueDateComponents, let start = calendar.date(from: due) else { return nil }
        return AgendaCandidate(
            id: reminder.calendarItemIdentifier,
            kind: .reminder,
            title: reminder.title ?? "Reminder",
            start: start,
            end: nil,
            isAllDay: due.hour == nil,
            isCanceled: false,
            isCompleted: reminder.isCompleted,
            colorHex: hex(from: reminder.calendar.cgColor)
        )
    }

    private static func coordinate(of item: AgendaCandidate?) -> CLLocationCoordinate2D? {
        guard let latitude = item?.latitude, let longitude = item?.longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// Returns without waiting for `operation` to notice cancellation, which MapKit's calls may not.
    static func withTimeout<T: Sendable>(
        seconds: Double,
        _ operation: @escaping @Sendable () async -> T?
    ) async -> T? {
        let (results, continuation) = AsyncStream<T?>.makeStream()
        let work = Task { continuation.yield(await operation()) }
        let timer = Task {
            try? await Task.sleep(for: .seconds(seconds))
            continuation.yield(nil)
        }
        defer {
            work.cancel()
            timer.cancel()
        }
        for await result in results { return result }
        return nil
    }

    /// The last known location is instant, but a widget that has just launched may not have one.
    static func currentLocation() async -> CLLocation? {
        await DeviceLocation.current()
    }

    private static func travelMinutes(to item: AgendaCandidate?, now: Date) async -> Int? {
        guard let coordinate = coordinate(of: item) else { return nil }
        let request = MKDirections.Request()
        guard let origin = await currentLocation() else { return nil }
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: origin.coordinate))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        request.transportType = .automobile
        request.departureDate = now
        guard let eta = try? await MKDirections(request: request).calculateETA() else { return nil }
        return Int(eta.expectedTravelTime / 60)
    }

    /// WidgetKit can't render a live `Map`, so the card shows a snapshot.
    private static func mapImage(of item: AgendaCandidate?, size: CGSize) async -> UIImage? {
        guard let coordinate = coordinate(of: item) else { return nil }
        let options = MKMapSnapshotter.Options()
        options.region = MKCoordinateRegion(center: coordinate, latitudinalMeters: 1200, longitudinalMeters: 1200)
        options.size = size
        return try? await MKMapSnapshotter(options: options).start().image
    }

    private static func hex(from color: CGColor) -> UInt32 {
        guard let comps = color.components, comps.count >= 3 else { return 0x007AFF }
        let r = UInt32((comps[0] * 255).rounded())
        let g = UInt32((comps[1] * 255).rounded())
        let b = UInt32((comps[2] * 255).rounded())
        return (r << 16) | (g << 8) | b
    }
}
