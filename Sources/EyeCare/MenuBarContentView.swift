import AppKit
import EyeCareCore
import SwiftUI

struct MenuBarContentView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerSection
            Divider()
            presetsSection
            slidersSection
            Divider()
            modeAndScheduleSection
            Divider()
            breakSection
            Divider()
            footerSection
        }
        .padding(14)
        .frame(width: 310)
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: appState.menuBarSymbolName)
                    .font(.title3)
                    .foregroundStyle(appState.isEffectivelyActive ? .orange : .secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text("EyeCare")
                        .font(.headline)
                    Text(statusSubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Toggle(
                "",
                isOn: Binding(
                    get: { appState.isEffectivelyActive },
                    set: { _ in appState.toggleEnabled() }
                )
            )
            .toggleStyle(.switch)
            .labelsHidden()
        }
    }

    private var statusSubtitle: String {
        if let pausedUntil = appState.pausedUntil {
            let formatter = DateFormatter()
            formatter.timeStyle = .short
            return "Paused until \(formatter.string(from: pausedUntil))"
        }
        if !appState.settings.isEnabled {
            return "Off"
        }
        return "\(Int(appState.settings.kelvin))K · \(Int(round(appState.settings.brightness * 100)))% brightness"
    }

    // MARK: - Presets

    private var presetsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Presets")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                ForEach(EyePreset.selectablePresets) { preset in
                    let isSelected = appState.settings.selectedPreset == preset
                    Button {
                        appState.selectPreset(preset)
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: preset.symbolName)
                                .font(.system(size: 13))
                            Text(preset.displayName)
                                .font(.caption2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(isSelected ? Color.accentColor.opacity(0.22) : Color.secondary.opacity(0.10))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Sliders

    private var slidersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Label("Color Temp", systemImage: "thermometer.sun")
                        .font(.subheadline)
                    Spacer()
                    Text("\(Int(appState.settings.kelvin)) K")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                Slider(
                    value: Binding(
                        get: { appState.settings.kelvin },
                        set: { appState.setKelvin($0) }
                    ),
                    in: ColorTemperature.minKelvin...ColorTemperature.maxKelvin,
                    step: 50
                )
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Label("Brightness", systemImage: "sun.min")
                        .font(.subheadline)
                    Spacer()
                    Text("\(Int(round(appState.settings.brightness * 100)))%")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                Slider(
                    value: Binding(
                        get: { appState.settings.brightness },
                        set: { appState.setBrightness($0) }
                    ),
                    in: ColorTemperature.minBrightness...ColorTemperature.maxBrightness,
                    step: 0.01
                )
            }
        }
        .opacity(appState.isEffectivelyActive ? 1.0 : 0.55)
    }

    // MARK: - Mode & Auto Schedule

    private var modeAndScheduleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Filter Mode")
                    .font(.subheadline)
                Spacer()
                Picker(
                    "Filter Mode",
                    selection: Binding(
                        get: { appState.settings.renderMode },
                        set: { appState.settings.renderMode = $0 }
                    )
                ) {
                    ForEach(RenderMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 170)
            }
            .help(appState.settings.renderMode.helpText)

            Toggle(
                isOn: Binding(
                    get: { appState.settings.schedule.enabled },
                    set: { newValue in
                        appState.settings.schedule.enabled = newValue
                        if newValue {
                            appState.applyScheduleIfNeeded()
                        }
                    }
                )
            ) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Auto Day / Night Schedule")
                        .font(.subheadline)
                    Text("Night from \(appState.settings.schedule.nightStartHour):00 to \(appState.settings.schedule.dayStartHour):00")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.checkbox)

            if appState.settings.schedule.enabled {
                HStack(spacing: 12) {
                    Stepper(
                        "Night: \(appState.settings.schedule.nightStartHour):00",
                        value: Binding(
                            get: { appState.settings.schedule.nightStartHour },
                            set: {
                                appState.settings.schedule.nightStartHour = $0
                                appState.applyScheduleIfNeeded()
                            }
                        ),
                        in: 0...23
                    )
                    .font(.caption)

                    Stepper(
                        "Day: \(appState.settings.schedule.dayStartHour):00",
                        value: Binding(
                            get: { appState.settings.schedule.dayStartHour },
                            set: {
                                appState.settings.schedule.dayStartHour = $0
                                appState.applyScheduleIfNeeded()
                            }
                        ),
                        in: 0...23
                    )
                    .font(.caption)
                }
            }
        }
    }

    // MARK: - 20-20-20 Break Reminder

    private var breakSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle(
                    "20-20-20 Break Reminder",
                    isOn: Binding(
                        get: { appState.settings.breakReminder.enabled },
                        set: { appState.settings.breakReminder.enabled = $0 }
                    )
                )
                .toggleStyle(.checkbox)
                .font(.subheadline)

                Spacer()

                if appState.settings.breakReminder.enabled {
                    Text(appState.breakController.formattedTimeUntilBreak)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }

            if appState.settings.breakReminder.enabled {
                HStack {
                    Picker(
                        "Interval",
                        selection: Binding(
                            get: { appState.settings.breakReminder.intervalMinutes },
                            set: { appState.settings.breakReminder.intervalMinutes = $0 }
                        )
                    ) {
                        Text("Every 20m").tag(20)
                        Text("Every 30m").tag(30)
                        Text("Every 45m").tag(45)
                        Text("Every 60m").tag(60)
                    }
                    .labelsHidden()
                    .frame(width: 115)

                    Spacer()

                    Button("Take Break Now") {
                        appState.breakController.triggerBreakNow()
                    }
                    .controlSize(.small)
                }
            }
        }
    }

    // MARK: - Footer

    private var footerSection: some View {
        HStack {
            if appState.pausedUntil != nil {
                Button("Resume Now") {
                    appState.toggleEnabled()
                }
                .controlSize(.small)
            } else {
                Menu("Pause") {
                    Button("Pause for 15 minutes") { appState.pauseFor(minutes: 15) }
                    Button("Pause for 1 hour") { appState.pauseFor(minutes: 60) }
                    Button("Turn Off") { appState.settings.isEnabled = false }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .controlSize(.small)
            }

            Spacer()

            Button("Quit EyeCare") {
                appState.shutdown()
                NSApplication.shared.terminate(nil)
            }
            .controlSize(.small)
        }
    }
}
