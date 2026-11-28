import Foundation

public enum EyePreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case health
    case reading
    case night
    case sleep
    case custom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .health: return "Day"
        case .reading: return "Reading"
        case .night: return "Night"
        case .sleep: return "Sleep"
        case .custom: return "Custom"
        }
    }

    public var symbolName: String {
        switch self {
        case .health: return "sun.max"
        case .reading: return "book"
        case .night: return "moon"
        case .sleep: return "bed.double"
        case .custom: return "slider.horizontal.3"
        }
    }

    public var defaultKelvin: Double {
        switch self {
        case .health: return 5200
        case .reading: return 4300
        case .night: return 3200
        case .sleep: return 2300
        case .custom: return 4500
        }
    }

    public var defaultBrightness: Double {
        switch self {
        case .health: return 0.96
        case .reading: return 0.90
        case .night: return 0.78
        case .sleep: return 0.65
        case .custom: return 0.90
        }
    }

    public static var selectablePresets: [EyePreset] {
        [.health, .reading, .night, .sleep]
    }
}

public enum RenderMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case gamma
    case overlay

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .gamma: return "Gamma LUT"
        case .overlay: return "Overlay"
        }
    }

    public var helpText: String {
        switch self {
        case .gamma:
            return "Adjusts display color LUT directly via CoreGraphics (lowest overhead)."
        case .overlay:
            return "Uses a click-through tint/dimming overlay window (works even if HDR/Night Shift overrides gamma)."
        }
    }
}

public struct ScheduleConfig: Codable, Equatable, Sendable {
    public var enabled: Bool
    /// Hour of day (0-23) when night mode starts.
    public var nightStartHour: Int
    /// Hour of day (0-23) when daytime mode resumes.
    public var dayStartHour: Int
    public var dayPreset: EyePreset
    public var nightPreset: EyePreset

    public init(
        enabled: Bool = false,
        nightStartHour: Int = 21,
        dayStartHour: Int = 7,
        dayPreset: EyePreset = .health,
        nightPreset: EyePreset = .night
    ) {
        self.enabled = enabled
        self.nightStartHour = min(max(nightStartHour, 0), 23)
        self.dayStartHour = min(max(dayStartHour, 0), 23)
        self.dayPreset = dayPreset
        self.nightPreset = nightPreset
    }

    /// Returns whether the given hour (0-23) falls inside the configured night window.
    public func isNight(atHour hour: Int) -> Bool {
        let h = ((hour % 24) + 24) % 24
        if nightStartHour == dayStartHour {
            return false
        }
        if nightStartHour > dayStartHour {
            // Spans midnight (e.g. 21:00 -> 07:00)
            return h >= nightStartHour || h < dayStartHour
        } else {
            // Same-day window (e.g. 01:00 -> 06:00)
            return h >= nightStartHour && h < dayStartHour
        }
    }

    public func activePreset(at date: Date, calendar: Calendar = .current) -> EyePreset {
        let hour = calendar.component(.hour, from: date)
        return isNight(atHour: hour) ? nightPreset : dayPreset
    }
}

public struct BreakReminderConfig: Codable, Equatable, Sendable {
    public var enabled: Bool
    /// Minutes between break reminders (default: 20 minutes for 20-20-20 rule).
    public var intervalMinutes: Int
    /// Seconds each break lasts (default: 20 seconds).
    public var breakDurationSeconds: Int

    public init(
        enabled: Bool = true,
        intervalMinutes: Int = 20,
        breakDurationSeconds: Int = 20
    ) {
        self.enabled = enabled
        self.intervalMinutes = max(intervalMinutes, 1)
        self.breakDurationSeconds = max(breakDurationSeconds, 5)
    }
}

public struct EyeCareSettings: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var selectedPreset: EyePreset
    public var kelvin: Double
    public var brightness: Double
    public var renderMode: RenderMode
    public var schedule: ScheduleConfig
    public var breakReminder: BreakReminderConfig

    public init(
        isEnabled: Bool = true,
        selectedPreset: EyePreset = .health,
        kelvin: Double = EyePreset.health.defaultKelvin,
        brightness: Double = EyePreset.health.defaultBrightness,
        renderMode: RenderMode = .gamma,
        schedule: ScheduleConfig = ScheduleConfig(),
        breakReminder: BreakReminderConfig = BreakReminderConfig()
    ) {
        self.isEnabled = isEnabled
        self.selectedPreset = selectedPreset
        self.kelvin = ColorTemperature.clampKelvin(kelvin)
        self.brightness = ColorTemperature.clampBrightness(brightness)
        self.renderMode = renderMode
        self.schedule = schedule
        self.breakReminder = breakReminder
    }
}
