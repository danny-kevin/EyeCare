import XCTest
@testable import EyeCareCore

final class EyeCareCoreTests: XCTestCase {
    func testNeutralWhitePointAt6500K() {
        let rgb = ColorTemperature.rgbMultiplier(forKelvin: 6500, brightness: 1.0)
        XCTAssertEqual(rgb.red, 1.0, accuracy: 0.001)
        XCTAssertEqual(rgb.green, 1.0, accuracy: 0.001)
        XCTAssertEqual(rgb.blue, 1.0, accuracy: 0.001)
    }

    func testWarmerTemperaturesReduceBlueChannel() {
        let day = ColorTemperature.rgbMultiplier(forKelvin: 5200, brightness: 1.0)
        let night = ColorTemperature.rgbMultiplier(forKelvin: 3000, brightness: 1.0)
        let sleep = ColorTemperature.rgbMultiplier(forKelvin: 2000, brightness: 1.0)

        XCTAssertGreaterThan(day.blue, night.blue)
        XCTAssertGreaterThan(night.blue, sleep.blue)
        XCTAssertEqual(night.red, 1.0, accuracy: 0.001)
        XCTAssertLessThan(sleep.blue, 0.25)
    }

    func testBrightnessScalesAllChannelsAndClampsSafely() {
        let dimmed = ColorTemperature.rgbMultiplier(forKelvin: 6500, brightness: 0.5)
        XCTAssertEqual(dimmed.red, 0.5, accuracy: 0.001)
        XCTAssertEqual(dimmed.green, 0.5, accuracy: 0.001)
        XCTAssertEqual(dimmed.blue, 0.5, accuracy: 0.001)

        // Ensure minimum brightness clamp prevents blacking out the screen.
        let minDimmed = ColorTemperature.rgbMultiplier(forKelvin: 6500, brightness: 0.0)
        XCTAssertEqual(minDimmed.red, ColorTemperature.minBrightness, accuracy: 0.001)
    }

    func testGammaTablesMonotonicAndProperlyScaled() {
        let tables = ColorTemperature.gammaTables(kelvin: 3200, brightness: 0.8, tableSize: 256)
        XCTAssertEqual(tables.red.count, 256)
        XCTAssertEqual(tables.green.count, 256)
        XCTAssertEqual(tables.blue.count, 256)

        XCTAssertEqual(tables.red.first ?? -1, 0.0, accuracy: 0.0001)
        XCTAssertEqual(tables.red.last ?? -1, 0.8, accuracy: 0.001)
        XCTAssertLessThan(tables.blue.last ?? 1.0, tables.red.last ?? 0.0)

        for i in 1..<256 {
            XCTAssertGreaterThanOrEqual(tables.red[i], tables.red[i - 1])
            XCTAssertGreaterThanOrEqual(tables.green[i], tables.green[i - 1])
            XCTAssertGreaterThanOrEqual(tables.blue[i], tables.blue[i - 1])
        }
    }

    func testOverlayTintIsTransparentAtNeutralFullBrightness() {
        let tint = ColorTemperature.overlayTint(kelvin: 6500, brightness: 1.0)
        XCTAssertEqual(tint.alpha, 0.0, accuracy: 0.001)

        let warmTint = ColorTemperature.overlayTint(kelvin: 2800, brightness: 0.75)
        XCTAssertGreaterThan(warmTint.alpha, 0.2)
        XCTAssertLessThanOrEqual(warmTint.alpha, 0.78)
        XCTAssertGreaterThan(warmTint.red, warmTint.blue)
    }

    func testScheduleAcrossMidnight() {
        let schedule = ScheduleConfig(
            enabled: true,
            nightStartHour: 21,
            dayStartHour: 7,
            dayPreset: .health,
            nightPreset: .night
        )

        XCTAssertTrue(schedule.isNight(atHour: 21))
        XCTAssertTrue(schedule.isNight(atHour: 23))
        XCTAssertTrue(schedule.isNight(atHour: 0))
        XCTAssertTrue(schedule.isNight(atHour: 6))
        XCTAssertFalse(schedule.isNight(atHour: 7))
        XCTAssertFalse(schedule.isNight(atHour: 14))
        XCTAssertFalse(schedule.isNight(atHour: 20))
    }
}
