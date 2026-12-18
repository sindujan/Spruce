import AppKit
import Combine
import Sparkle
import SpruceCore
import SwiftUI

/// Software updates, through Sparkle (https://sparkle-project.org).
///
/// Spruce goes online only here, and only when the user asks (Check for Updates…) or has turned on automatic
/// checks: Sparkle asks once, on the second launch, and the choice can be changed in the Spruce menu.
/// Nothing is installed without the user's click: Info.plist sets SUAllowsAutomaticUpdates to NO.
/// Every update must carry an EdDSA signature that matches SUPublicEDKey, and the feed itself must be signed too
/// (SUSignedFeedFailureExpirationInterval is 0, so an unsigned feed is never accepted). No cookies are kept.
@MainActor
final class Updater: ObservableObject {
    static let shared = Updater()

    /// True once the updater is running; false under `swift run`, in test mode or in a build without update keys.
    @Published private(set) var isAvailable = false
    @Published private(set) var canCheckForUpdates = false
    @Published private(set) var automaticallyChecks = false

    private var controller: SPUStandardUpdaterController?
    private var observations = Set<AnyCancellable>()

    /// Sparkle needs a real app bundle with a bundle identifier, a feed address and a public key. Test mode
    /// (`--home=`) never goes online, so screenshots and test runs don't check for updates.
    static var isSupported: Bool {
        let bundle = Bundle.main
        func value(_ key: String) -> String? {
            (bundle.object(forInfoDictionaryKey: key) as? String).flatMap { $0.isEmpty ? nil : $0 }
        }
        return bundle.bundleURL.pathExtension == "app"
            && bundle.bundleIdentifier != nil
            && value("SUFeedURL") != nil
            && value("SUPublicEDKey") != nil
            && !TestMode.isOn
    }

    /// Call once, on the main thread, after the app has finished launching.
    func start() {
        guard controller == nil, Self.isSupported else { return }
        // Sparkle downloads with the app's shared URL session. GitHub sets cookies, including a long-lived
        // tracking ID, on every response: refuse them and keep no response cache, so an update check can't
        // carry an identifier from one check to the next. Spruce has no other network code, so nothing else
        // relies on these.
        HTTPCookieStorage.shared.cookieAcceptPolicy = .never
        HTTPCookieStorage.shared.removeCookies(since: .distantPast)
        URLCache.shared = URLCache(memoryCapacity: 0, diskCapacity: 0)
        let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        self.controller = controller
        let updater = controller.updater
        updater.publisher(for: \.canCheckForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.canCheckForUpdates = $0 }
            .store(in: &observations)
        updater.publisher(for: \.automaticallyChecksForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.automaticallyChecks = $0 }
            .store(in: &observations)
        isAvailable = true
    }

    func checkForUpdates() {
        controller?.checkForUpdates(nil)
    }

    func setAutomaticallyChecks(_ on: Bool) {
        controller?.updater.automaticallyChecksForUpdates = on
    }
}

/// The Spruce menu items: Check for Updates… and the automatic-checks switch. Builds that can't update
/// themselves (`swift run`, test mode) get a link to the Releases page instead.
struct UpdateCommands: View {
    @ObservedObject var updater: Updater

    var body: some View {
        if updater.isAvailable {
            Button("Check for Updates…") { updater.checkForUpdates() }
                .disabled(!updater.canCheckForUpdates)
            Toggle("Check for Updates Automatically", isOn: Binding(
                get: { updater.automaticallyChecks },
                set: { updater.setAutomaticallyChecks($0) }
            ))
        } else {
            Link("Check for New Versions", destination: AppInfo.releases)
        }
    }
}
