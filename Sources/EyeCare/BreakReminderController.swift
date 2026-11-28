import AppKit
import EyeCareCore
import Foundation
import SwiftUI

/// Manages the 20-20-20 eye break countdown and displays a lightweight floating HUD.
@MainActor
public final class BreakReminderController: ObservableObject {
    @Published public private(set) var secondsUntilNextBreak: Int = 20 * 60
    @Published public private(set) var isBreakActive: Bool = false
    @Published public private(set) var breakSecondsRemaining: Int = 20

    private var config: BreakReminderConfig = BreakReminderConfig()
    private var tickTimer: Timer?
    private var hudWindow: NSPanel?

    public init() {}

    public func configure(_ newConfig: BreakReminderConfig) {
        let intervalChanged = newConfig.intervalMinutes != config.intervalMinutes
        let wasEnabled = config.enabled
        config = newConfig

        if !config.enabled {
            stop()
            return
        }

        if !wasEnabled || intervalChanged || tickTimer == nil {
            secondsUntilNextBreak = config.intervalMinutes * 60
            startTicking()
        }
    }

    public func triggerBreakNow() {
        guard !isBreakActive else { return }
        startBreak()
    }

    public func skipBreak() {
        endBreak(nextIntervalSeconds: config.intervalMinutes * 60)
    }

    public func snoozeBreak(minutes: Int = 5) {
        endBreak(nextIntervalSeconds: max(minutes, 1) * 60)
    }

    public func stop() {
        tickTimer?.invalidate()
        tickTimer = nil
        isBreakActive = false
        closeHUD()
    }

    public var formattedTimeUntilBreak: String {
        let mins = secondsUntilNextBreak / 60
        let secs = secondsUntilNextBreak % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    // MARK: - Private Timer & HUD

    private func startTicking() {
        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
        tickTimer?.tolerance = 0.2
    }

    private func tick() {
        guard config.enabled else { return }

        if isBreakActive {
            if breakSecondsRemaining > 1 {
                breakSecondsRemaining -= 1
            } else {
                NSSound(named: "Glass")?.play()
                endBreak(nextIntervalSeconds: config.intervalMinutes * 60)
            }
        } else {
            if secondsUntilNextBreak > 1 {
                secondsUntilNextBreak -= 1
            } else {
                startBreak()
            }
        }
    }

    private func startBreak() {
        isBreakActive = true
        breakSecondsRemaining = config.breakDurationSeconds
        showHUD()
    }

    private func endBreak(nextIntervalSeconds: Int) {
        isBreakActive = false
        secondsUntilNextBreak = nextIntervalSeconds
        closeHUD()
    }

    private func showHUD() {
        closeHUD()

        let hudView = BreakHUDView(controller: self)
        let hosting = NSHostingController(rootView: hudView)

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 185),
            styleMask: [.nonactivatingPanel, .hudWindow, .borderless],
            backing: .buffered,
            defer: false
        )
        panel.contentViewController = hosting
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true

        if let screen = NSScreen.main {
            let visible = screen.visibleFrame
            let x = visible.midX - panel.frame.width / 2
            let y = visible.maxY - panel.frame.height - 48
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        } else {
            panel.center()
        }

        panel.orderFrontRegardless()
        hudWindow = panel
    }

    private func closeHUD() {
        hudWindow?.orderOut(nil)
        hudWindow = nil
    }
}

private struct BreakHUDView: View {
    @ObservedObject var controller: BreakReminderController

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "eye.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.green)
                Text("Time for a 20-20-20 Eye Break")
                    .font(.headline)
            }

            Text("Look at something 20 feet (~6m) away to relax your eyes.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Text("\(controller.breakSecondsRemaining)s")
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.primary)

            HStack(spacing: 12) {
                Button("Snooze 5m") {
                    controller.snoozeBreak(minutes: 5)
                }
                .buttonStyle(.bordered)

                Button("Skip") {
                    controller.skipBreak()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 340)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        )
    }
}
