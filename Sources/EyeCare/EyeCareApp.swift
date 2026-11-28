import AppKit
import CoreGraphics
import SwiftUI

final class EyeCareAppDelegate: NSObject, NSApplicationDelegate {
    var onTerminate: (@MainActor () -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Keep the app strictly in the menu bar without a Dock icon.
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationWillTerminate(_ notification: Notification) {
        Task { @MainActor in
            onTerminate?()
        }
        // Guarantee immediate synchronous restore even during rapid termination.
        CGDisplayRestoreColorSyncSettings()
    }
}

@main
struct EyeCareApp: App {
    @NSApplicationDelegateAdaptor(EyeCareAppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView(appState: appState)
                .onAppear {
                    appDelegate.onTerminate = { [weak appState] in
                        appState?.shutdown()
                    }
                }
        } label: {
            Image(systemName: appState.menuBarSymbolName)
                .accessibilityLabel("EyeCare")
        }
        .menuBarExtraStyle(.window)
    }
}
