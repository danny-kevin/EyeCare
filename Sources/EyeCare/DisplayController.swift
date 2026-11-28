import AppKit
import CoreGraphics
import EyeCareCore
import Foundation

/// Controls display color temperature and software dimming via either
/// CoreGraphics gamma LUTs or click-through overlay windows.
@MainActor
public final class DisplayController {
    private var overlayWindows: [CGDirectDisplayID: NSWindow] = [:]
    private var observers: [NSObjectProtocol] = []
    private var reapplyTimer: Timer?

    private var activeEnabled: Bool = false
    private var activeKelvin: Double = 6500
    private var activeBrightness: Double = 1.0
    private var activeMode: RenderMode = .gamma

    public init() {
        setupNotifications()
    }

    public func apply(
        enabled: Bool,
        kelvin: Double,
        brightness: Double,
        mode: RenderMode
    ) {
        activeEnabled = enabled
        activeKelvin = ColorTemperature.clampKelvin(kelvin)
        activeBrightness = ColorTemperature.clampBrightness(brightness)
        activeMode = mode

        guard enabled else {
            restoreAll()
            stopReapplyTimer()
            return
        }

        switch mode {
        case .gamma:
            hideOverlays()
            applyGammaToAllDisplays(kelvin: activeKelvin, brightness: activeBrightness)
            startReapplyTimer()
        case .overlay:
            CGDisplayRestoreColorSyncSettings()
            stopReapplyTimer()
            applyOverlaysToAllScreens(kelvin: activeKelvin, brightness: activeBrightness)
        }
    }

    /// Immediately restores normal macOS ColorSync settings and removes any overlay windows.
    public func restoreAll() {
        CGDisplayRestoreColorSyncSettings()
        hideOverlays()
    }

    public func shutdown() {
        stopReapplyTimer()
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        observers.removeAll()
        restoreAll()
    }

    // MARK: - Gamma LUT Mode

    private func applyGammaToAllDisplays(kelvin: Double, brightness: Double) {
        var displayCount: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &displayCount) == .success, displayCount > 0 else {
            return
        }

        var displays = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        guard CGGetOnlineDisplayList(displayCount, &displays, &displayCount) == .success else {
            return
        }

        let tables = ColorTemperature.gammaTables(kelvin: kelvin, brightness: brightness, tableSize: 256)
        let tableSize = UInt32(tables.red.count)

        for displayID in displays.prefix(Int(displayCount)) {
            if CGDisplayIsActive(displayID) == 0 {
                continue
            }
            tables.red.withUnsafeBufferPointer { rPtr in
                tables.green.withUnsafeBufferPointer { gPtr in
                    tables.blue.withUnsafeBufferPointer { bPtr in
                        _ = CGSetDisplayTransferByTable(
                            displayID,
                            tableSize,
                            rPtr.baseAddress,
                            gPtr.baseAddress,
                            bPtr.baseAddress
                        )
                    }
                }
            }
        }
    }

    // MARK: - Click-Through Overlay Mode

    private func applyOverlaysToAllScreens(kelvin: Double, brightness: Double) {
        let tint = ColorTemperature.overlayTint(kelvin: kelvin, brightness: brightness)
        let color = NSColor(
            calibratedRed: tint.red,
            green: tint.green,
            blue: tint.blue,
            alpha: tint.alpha
        )

        var seenDisplayIDs = Set<CGDirectDisplayID>()

        for screen in NSScreen.screens {
            guard let displayID = screen.displayID else { continue }
            seenDisplayIDs.insert(displayID)

            let window: NSWindow
            if let existing = overlayWindows[displayID] {
                window = existing
            } else {
                window = makeOverlayWindow(frame: screen.frame)
                overlayWindows[displayID] = window
            }

            if window.frame != screen.frame {
                window.setFrame(screen.frame, display: false)
            }
            window.backgroundColor = color
            if !window.isVisible {
                window.orderFrontRegardless()
            }
        }

        // Remove overlays for disconnected screens
        for (displayID, window) in overlayWindows where !seenDisplayIDs.contains(displayID) {
            window.orderOut(nil)
            overlayWindows.removeValue(forKey: displayID)
        }
    }

    private func makeOverlayWindow(frame: NSRect) -> NSWindow {
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.level = .screenSaver
        window.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
        window.isReleasedWhenClosed = false
        window.sharingType = .none
        return window
    }

    private func hideOverlays() {
        for window in overlayWindows.values {
            window.orderOut(nil)
        }
        overlayWindows.removeAll()
    }

    // MARK: - Display Wake & Reconfiguration

    private func setupNotifications() {
        let screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reapplyIfNeeded()
            }
        }
        observers.append(screenObserver)

        let wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                // Give macOS a moment to finish waking displays before reapplying gamma.
                try? await Task.sleep(for: .seconds(1))
                self?.reapplyIfNeeded()
            }
        }
        observers.append(wakeObserver)

        let terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.shutdown()
            }
        }
        observers.append(terminateObserver)
    }

    private func startReapplyTimer() {
        guard reapplyTimer == nil else { return }
        // Periodically reapply gamma LUTs so macOS display wake or system ticks don't clear them.
        reapplyTimer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.reapplyIfNeeded()
            }
        }
        reapplyTimer?.tolerance = 0.5
    }

    private func stopReapplyTimer() {
        reapplyTimer?.invalidate()
        reapplyTimer = nil
    }

    private func reapplyIfNeeded() {
        guard activeEnabled else { return }
        switch activeMode {
        case .gamma:
            applyGammaToAllDisplays(kelvin: activeKelvin, brightness: activeBrightness)
        case .overlay:
            applyOverlaysToAllScreens(kelvin: activeKelvin, brightness: activeBrightness)
        }
    }
}

private extension NSScreen {
    var displayID: CGDirectDisplayID? {
        guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return nil
        }
        return CGDirectDisplayID(number.uint32Value)
    }
}
