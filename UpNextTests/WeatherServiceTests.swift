import XCTest
@testable import UpNext

final class WeatherServiceTests: XCTestCase {
    func testReadsOpenMeteoCurrentConditions() throws {
        let json = """
        {
          "current": {
            "temperature_2m": 8.4,
            "weather_code": 2,
            "is_day": 1
          }
        }
        """.data(using: .utf8)!
        let weather = try XCTUnwrap(WeatherService.snapshot(from: json))
        XCTAssertEqual(weather.celsius, 8.4, accuracy: 0.01)
        XCTAssertEqual(weather.weatherCode, 2)
        XCTAssertTrue(weather.isDay)
        XCTAssertEqual(weather.symbolName, "cloud.sun.fill")
        XCTAssertEqual(WeatherService.conditionName(code: 2), "Partly cloudy")
    }

    func testUsesNightSymbolsWhenItIsNight() {
        XCTAssertEqual(WeatherService.symbolName(code: 0, isDay: false), "moon.stars.fill")
        XCTAssertEqual(WeatherService.symbolName(code: 2, isDay: false), "cloud.moon.fill")
        XCTAssertEqual(WeatherService.symbolName(code: 61, isDay: true), "cloud.rain.fill")
        XCTAssertEqual(WeatherService.symbolName(code: 95, isDay: true), "cloud.bolt.rain.fill")
    }

    func testIgnoresOpenMeteoErrorPayloads() {
        let json = """
        {"reason":"Daily API request limit exceeded. Please try again tomorrow.","error":true}
        """.data(using: .utf8)!
        XCTAssertNil(WeatherService.snapshot(from: json))
    }

    func testReadsMetNoCompactForecast() throws {
        let json = """
        {
          "properties": {
            "timeseries": [
              {
                "data": {
                  "instant": { "details": { "air_temperature": 3.4 } },
                  "next_1_hours": { "summary": { "symbol_code": "lightrain" } }
                }
              }
            ]
          }
        }
        """.data(using: .utf8)!
        let weather = try XCTUnwrap(WeatherService.snapshot(from: json))
        XCTAssertEqual(weather.celsius, 3.4, accuracy: 0.01)
        XCTAssertEqual(weather.weatherCode, 61)
        XCTAssertEqual(weather.symbolName, "cloud.rain.fill")
        XCTAssertEqual(WeatherService.metNoCode("clearsky_day"), 0)
        XCTAssertEqual(WeatherService.metNoCode("heavyrainandthunder"), 95)
    }
}
