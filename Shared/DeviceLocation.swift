import CoreLocation

enum DeviceLocation {
    static func current() async -> CLLocation? {
        await LocationBox.shared.current()
    }
}

/// Widgets get a fresh `CLLocationManager`, so `.location` is often empty until we ask once.
private final class LocationBox: NSObject, CLLocationManagerDelegate {
    static let shared = LocationBox()

    private let manager = CLLocationManager()
    private var waiters: [CheckedContinuation<CLLocation?, Never>] = []

    private override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func current() async -> CLLocation? {
        if let location = manager.location, location.timestamp.timeIntervalSinceNow > -15 * 60 {
            return location
        }
        if let location = await requestOnce() { return location }
        do {
            for try await update in CLLocationUpdate.liveUpdates() {
                if let location = update.location { return location }
            }
        } catch {}
        return nil
    }

    private func requestOnce() async -> CLLocation? {
        await withCheckedContinuation { continuation in
            DispatchQueue.main.async {
                self.waiters.append(continuation)
                if self.waiters.count == 1 {
                    self.manager.requestLocation()
                }
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        finish(locations.last ?? manager.location)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish(manager.location)
    }

    private func finish(_ location: CLLocation?) {
        let waiters = self.waiters
        self.waiters = []
        waiters.forEach { $0.resume(returning: location) }
    }
}
