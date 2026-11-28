import Combine
import EyeCareCore
import Foundation

@MainActor
public final class AppState: ObservableObject {
    @Published public var settings: EyeCareSettings {
        didSet {
            saveSettings()
            applyDisplayState()
            breakController.configure(settings.breakReminder)
        }
    }

    @Published public private(set) var pausedUntil: Date?

    public let displayController: DisplayController
    public let breakController: BreakReminderController

    private static let storageKey = "com.local.eyecare.settings.v1"
    private var scheduleTimer: Timer?
    private var pauseTimer: Timer?
    private var cancellables = Set<AnyCancellable>()

    public init(
        displayController: DisplayController = DisplayController(),
        breakController: BreakReminderController = BreakReminderController()
    ) {
        self.displayController = displayController
        self.breakController = breakController
        self.settings = Self.loadSettings()

        // Forward breakController changes so the menu bar UI updates its countdown live.
        breakController.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        applyScheduleIfNeeded()
        applyDisplayState()
        breakController.configure(settings.breakReminder)
        startScheduleTimer()
    }

    public var isEffectivelyActive: Bool {
        settings.isEnabled && pausedUntil == nil
    }

    public var menuBarSymbolName: String {
        isEffectivelyActive ? "eye.fill" : "eye.slash"
    }

    public func selectPreset(_ preset: EyePreset) {
        var updated = settings
        updated.selectedPreset = preset
        if preset != .custom {
            updated.kelvin = preset.defaultKelvin
            updated.brightness = preset.defaultBrightness
        }
        updated.isEnabled = true
        clearPause()
        settings = updated
    }

    public func setKelvin(_ kelvin: Double) {
        var updated = settings
        updated.kelvin = ColorTemperature.clampKelvin(kelvin)
        updated.selectedPreset = .custom
        settings = updated
    }

    public func setBrightness(_ brightness: Double) {
        var updated = settings
        updated.brightness = ColorTemperature.clampBrightness(brightness)
        updated.selectedPreset = .custom
        settings = updated
    }

    public func toggleEnabled() {
        if pausedUntil != nil {
            clearPause()
            if !settings.isEnabled {
                settings.isEnabled = true
            } else {
                applyDisplayState()
            }
            return
        }
        settings.isEnabled.toggle()
    }

    public func pauseFor(minutes: Int) {
        pauseTimer?.invalidate()
        let resumeDate = Date().addingTimeInterval(Double(minutes) * 60.0)
        pausedUntil = resumeDate
        applyDisplayState()

        pauseTimer = Timer.scheduledTimer(withTimeInterval: Double(minutes) * 60.0, repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.clearPause()
                self?.applyDisplayState()
            }
        }
    }

    public func clearPause() {
        pauseTimer?.invalidate()
        pauseTimer = nil
        pausedUntil = nil
    }

    public func shutdown() {
        scheduleTimer?.invalidate()
        scheduleTimer = nil
        pauseTimer?.invalidate()
        pauseTimer = nil
        breakController.stop()
        displayController.shutdown()
    }

    // MARK: - Private Helpers

    private func applyDisplayState() {
        displayController.apply(
            enabled: isEffectivelyActive,
            kelvin: settings.kelvin,
            brightness: settings.brightness,
            mode: settings.renderMode
        )
    }

    private func startScheduleTimer() {
        scheduleTimer?.invalidate()
        scheduleTimer = Timer.scheduledTimer(withTimeInterval: 60.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.applyScheduleIfNeeded()
            }
        }
        scheduleTimer?.tolerance = 5.0
    }

    public func applyScheduleIfNeeded(now: Date = Date()) {
        guard settings.schedule.enabled else { return }
        let targetPreset = settings.schedule.activePreset(at: now)
        if settings.selectedPreset != targetPreset {
            var updated = settings
            updated.selectedPreset = targetPreset
            updated.kelvin = targetPreset.defaultKelvin
            updated.brightness = targetPreset.defaultBrightness
            settings = updated
        }
    }

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    private static func loadSettings() -> EyeCareSettings {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(EyeCareSettings.self, from: data) else {
            return EyeCareSettings()
        }
        return decoded
    }
}
