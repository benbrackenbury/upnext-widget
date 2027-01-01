import CoreLocation
import Foundation
import os

private let weatherLog = Logger(subsystem: "com.benbrackenbury.UpNext", category: "weather")

struct WeatherSnapshot: Equatable, Sendable {
    var celsius: Double
    var weatherCode: Int
    var isDay: Bool

    var symbolName: String {
        WeatherService.symbolName(code: weatherCode, isDay: isDay)
    }

    var temperatureText: String {
        let unit: UnitTemperature = Locale.current.measurementSystem == .us ? .fahrenheit : .celsius
        let value = Measurement(value: celsius, unit: .celsius).converted(to: unit).value
        return "\(Int(value.rounded()))°"
    }

    var accessibilityLabel: String {
        "\(temperatureText), \(WeatherService.conditionName(code: weatherCode))"
    }

    static let placeholder = WeatherSnapshot(celsius: 18, weatherCode: 1, isDay: true)
}

/// Current conditions from Open-Meteo, with the Norwegian Meteorological Institute as a backup.
enum WeatherService {
    static func load() async -> WeatherSnapshot? {
        guard let location = await AgendaService.currentLocation() else {
            weatherLog.error("No location for weather")
            return nil
        }
        if let snapshot = await forecast(at: location) { return snapshot }
        return await metNo(at: location)
    }

    static func symbolName(code: Int, isDay: Bool) -> String {
        switch code {
        case 0: isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: "cloud.fill"
        case 45, 48: "cloud.fog.fill"
        case 51, 53, 55, 56, 57: "cloud.drizzle.fill"
        case 61, 63, 65, 66, 67: "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86: "cloud.snow.fill"
        case 80, 81, 82: "cloud.heavyrain.fill"
        case 95, 96, 99: "cloud.bolt.rain.fill"
        default: isDay ? "sun.max.fill" : "moon.stars.fill"
        }
    }

    static func conditionName(code: Int) -> String {
        switch code {
        case 0: "Clear"
        case 1: "Mostly clear"
        case 2: "Partly cloudy"
        case 3: "Overcast"
        case 45, 48: "Fog"
        case 51, 53, 55, 56, 57: "Drizzle"
        case 61, 63, 65, 66, 67: "Rain"
        case 71, 73, 75, 77: "Snow"
        case 80, 81, 82: "Rain showers"
        case 85, 86: "Snow showers"
        case 95, 96, 99: "Thunderstorm"
        default: "Weather"
        }
    }

    static func snapshot(from data: Data) -> WeatherSnapshot? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            weatherLog.error("Weather response was not JSON")
            return nil
        }
        if root["error"] as? Bool == true {
            weatherLog.error("Weather API error: \(root["reason"] as? String ?? "unknown")")
            return nil
        }
        if let current = root["current"] as? [String: Any],
           let temperature = number(current["temperature_2m"]),
           let code = number(current["weather_code"]) {
            let isDay = number(current["is_day"]).map { $0 != 0 } ?? true
            return WeatherSnapshot(celsius: temperature, weatherCode: Int(code), isDay: isDay)
        }
        return metNoSnapshot(root)
    }

    private static func forecast(at location: CLLocation) async -> WeatherSnapshot? {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(location.coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(location.coordinate.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day")
        ]
        guard let url = components?.url else { return nil }
        return await fetch(url)
    }

    private static func metNo(at location: CLLocation) async -> WeatherSnapshot? {
        var components = URLComponents(string: "https://api.met.no/weatherapi/locationforecast/2.0/compact")
        components?.queryItems = [
            URLQueryItem(name: "lat", value: String(location.coordinate.latitude)),
            URLQueryItem(name: "lon", value: String(location.coordinate.longitude))
        ]
        guard let url = components?.url else { return nil }
        return await fetch(url)
    }

    private static func fetch(_ url: URL) async -> WeatherSnapshot? {
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("UpNextWidget/1.0 (github.com/benbrackenbury/upnext-widget)", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else {
                weatherLog.error("Weather HTTP \(status) from \(url.host ?? "")")
                return nil
            }
            return snapshot(from: data)
        } catch {
            weatherLog.error("Weather request failed: \(error.localizedDescription)")
            return nil
        }
    }

    private static func metNoSnapshot(_ root: [String: Any]) -> WeatherSnapshot? {
        guard let properties = root["properties"] as? [String: Any],
              let series = properties["timeseries"] as? [[String: Any]],
              let first = series.first,
              let data = first["data"] as? [String: Any],
              let instant = data["instant"] as? [String: Any],
              let details = instant["details"] as? [String: Any],
              let temperature = number(details["air_temperature"])
        else { return nil }
        let symbol = ((data["next_1_hours"] as? [String: Any])?["summary"] as? [String: Any])?["symbol_code"] as? String
        return WeatherSnapshot(
            celsius: temperature,
            weatherCode: metNoCode(symbol),
            isDay: !(symbol?.contains("night") ?? false)
        )
    }

    /// Best-effort WMO stand-in so the same SF Symbols work for both APIs.
    static func metNoCode(_ symbol: String?) -> Int {
        guard let symbol else { return 1 }
        if symbol.contains("thunder") { return 95 }
        if symbol.contains("heavyrain") { return 80 }
        if symbol.contains("rain") { return 61 }
        if symbol.contains("sleet") || symbol.contains("snow") { return 71 }
        if symbol.contains("fog") { return 45 }
        if symbol.contains("drizzle") { return 51 }
        if symbol.contains("cloud") { return symbol.contains("fair") ? 2 : 3 }
        if symbol.contains("fair") || symbol.contains("partly") { return 2 }
        if symbol.contains("clear") { return 0 }
        return 1
    }

    private static func number(_ value: Any?) -> Double? {
        switch value {
        case let value as Double: value
        case let value as Int: Double(value)
        case let value as NSNumber: value.doubleValue
        case let value as String: Double(value)
        default: nil
        }
    }
}
