import AppKit
import SpruceCore
import SwiftUI

@main
struct SpruceApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup("Spruce", id: "Spruce") {
            ContentView()
                .environment(state)
                .frame(minWidth: 980, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .appInfo) {
                Button("About Spruce") { AppInfo.showAboutPanel() }
            }
            CommandGroup(after: .appInfo) {
                UpdateCommands(updater: Updater.shared)
            }
            CommandGroup(replacing: .help) {
                Link("Spruce on GitHub", destination: AppInfo.repository)
                Link("Privacy Policy", destination: AppInfo.privacyPolicy)
                Link("Release Notes", destination: AppInfo.releases)
                Divider()
                Link("Report a Problem", destination: AppInfo.issues)
                Link("Contact the Developer…", destination: AppInfo.contactURL)
            }
        }

        MenuBarExtra {
            MenuBarView()
                .environment(state)
        } label: {
            Image(systemName: "stethoscope")
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Lets `swift run` show a regular app with a Dock icon.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        Updater.shared.start()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
