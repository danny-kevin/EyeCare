import Foundation

/// Normalized RGB channel multipliers in `[0.0, 1.0]`.
public struct RGBMultiplier: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = min(max(red, 0.0), 1.0)
        self.green = min(max(green, 0.0), 1.0)
        self.blue = min(max(blue, 0.0), 1.0)
    }

    public static let identity = RGBMultiplier(red: 1.0, green: 1.0, blue: 1.0)
}

/// Overlay color & opacity parameters for software tint/dimming mode.
public struct OverlayTint: Equatable, Sendable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(red: Double, green: Double, blue: Double, alpha: Double) {
        self.red = min(max(red, 0.0), 1.0)
        self.green = min(max(green, 0.0), 1.0)
        self.blue = min(max(blue, 0.0), 1.0)
        self.alpha = min(max(alpha, 0.0), 0.85)
    }
}

/// Pure color-temperature and gamma-table math utilities.
public enum ColorTemperature {
    public static let minKelvin: Double = 1900
    public static let maxKelvin: Double = 6500
    public static let minBrightness: Double = 0.25
    public static let maxBrightness: Double = 1.0

    /// Clamps a color temperature value to the supported range `[1900K, 6500K]`.
    public static func clampKelvin(_ kelvin: Double) -> Double {
        min(max(kelvin, minKelvin), maxKelvin)
    }

    /// Clamps software brightness to `[0.25, 1.0]` so the display never goes pitch black.
    public static func clampBrightness(_ brightness: Double) -> Double {
        min(max(brightness, minBrightness), maxBrightness)
    }

    /// Converts a Kelvin color temperature to normalized RGB multipliers using the
    /// standard Tanner Helland blackbody approximation, normalized so 6500K ≈ (1, 1, 1).
    public static func rgbMultiplier(forKelvin kelvin: Double, brightness: Double = 1.0) -> RGBMultiplier {
        let clampedK = clampKelvin(kelvin)
        let clampedB = clampBrightness(brightness)

        // At 6500K, treat as neutral whitepoint scaled only by brightness.
        if clampedK >= 6499.0 {
            return RGBMultiplier(red: clampedB, green: clampedB, blue: clampedB)
        }

        let temp = clampedK / 100.0
        let rawRed: Double
        let rawGreen: Double
        let rawBlue: Double

        // Red channel
        if temp <= 66.0 {
            rawRed = 255.0
        } else {
            rawRed = 329.698727446 * pow(temp - 60.0, -0.1332047592)
        }

        // Green channel
        if temp <= 66.0 {
            rawGreen = 99.4708025861 * log(temp) - 161.1195681661
        } else {
            rawGreen = 288.1221695283 * pow(temp - 60.0, -0.0755148492)
        }

        // Blue channel
        if temp >= 66.0 {
            rawBlue = 255.0
        } else if temp <= 19.0 {
            rawBlue = 0.0
        } else {
            rawBlue = 138.5177312231 * log(temp - 10.0) - 305.0447927307
        }

        // Normalize against 6500K reference so 6500K maps smoothly to 1.0.
        let r = min(max(rawRed / 255.0, 0.0), 1.0)
        let g = min(max(rawGreen / 255.0, 0.0), 1.0)
        let b = min(max(rawBlue / 255.0, 0.0), 1.0)

        return RGBMultiplier(
            red: r * clampedB,
            green: g * clampedB,
            blue: b * clampedB
        )
    }

    /// Generates linear 1D gamma LUTs (`red`, `green`, `blue`) suitable for
    /// `CGSetDisplayTransferByTable`.
    public static func gammaTables(
        kelvin: Double,
        brightness: Double,
        tableSize: Int = 256
    ) -> (red: [Float], green: [Float], blue: [Float]) {
        let count = max(tableSize, 2)
        let mult = rgbMultiplier(forKelvin: kelvin, brightness: brightness)

        var red = [Float](repeating: 0, count: count)
        var green = [Float](repeating: 0, count: count)
        var blue = [Float](repeating: 0, count: count)

        let denom = Double(count - 1)
        for i in 0..<count {
            let linear = Double(i) / denom
            red[i] = Float(linear * mult.red)
            green[i] = Float(linear * mult.green)
            blue[i] = Float(linear * mult.blue)
        }

        return (red, green, blue)
    }

    /// Computes an equivalent translucent warm/dimming overlay tint for Overlay Mode.
    /// Useful when hardware gamma LUTs are overridden by HDR/Night Shift or virtual displays.
    public static func overlayTint(kelvin: Double, brightness: Double) -> OverlayTint {
        let clampedK = clampKelvin(kelvin)
        let clampedB = clampBrightness(brightness)

        // Warmth factor in [0, 1] where 0 = 6500K (neutral) and 1 = 1900K (warmest).
        let warmth = (maxKelvin - clampedK) / (maxKelvin - minKelvin)
        let dimAmount = 1.0 - clampedB

        // Combine amber tint strength and darkness into a balanced translucent overlay.
        let warmAlpha = warmth * 0.42
        let totalAlpha = min(1.0 - (1.0 - warmAlpha) * (1.0 - dimAmount * 0.85), 0.78)

        if totalAlpha <= 0.001 {
            return OverlayTint(red: 0, green: 0, blue: 0, alpha: 0)
        }

        // Blend warm amber color (1.0, 0.56, 0.14) with neutral black dimming.
        let warmWeight = warmAlpha / (warmAlpha + dimAmount * 0.85 + 0.0001)
        let red = 1.0 * warmWeight
        let green = 0.54 * warmWeight
        let blue = 0.10 * warmWeight

        return OverlayTint(red: red, green: green, blue: blue, alpha: totalAlpha)
    }
}
