import AppKit
import Foundation

/// Who made Spruce and where to find it. The repository address is the one place to change when the
/// GitHub repository is created or moved; every link in the app is built from it.
enum AppInfo {
    static let name = "Spruce"
    static let developer = "Sindujan De Silva"
    static let company = "Studio SinX"
    static let copyright = "Copyright © 2026 Studio SinX"
    static let license = "MIT License"
    /// Public contact for questions and feedback. Opens the user's mail app; Spruce never sends anything itself.
    static let contactEmail = "sindujands@gmail.com"
    static var contactURL: URL { URL(string: "mailto:\(contactEmail)?subject=Spruce%20feedback")! }

    static let repository = URL(string: "https://github.com/sindujan/Spruce")!

    static var releases: URL { repository.appendingPathComponent("releases") }
    static var issues: URL { repository.appendingPathComponent("issues") }
    static var privacyPolicy: URL { repository.appendingPathComponent("blob/main/PRIVACY.md") }
    static var licenseURL: URL { repository.appendingPathComponent("blob/main/LICENSE") }

    /// Marketing version (e.g. 1.0.0) and build number from the app bundle; "dev" when run with `swift run`.
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
    }
    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
    }

    /// Shows the standard About panel with the developer, company, license and privacy statement.
    @MainActor static func showAboutPanel() {
        let body = """
        Developed by \(developer), \(company).
        Free and open-source software under the \(license).

        Spruce works entirely on your Mac. It collects no personal data and has no analytics. It goes online only to check for updates, when you ask or have turned on automatic checks.

        Provided "as is", without warranty. Cleanups go to the Trash first; Empty Trash and some maintenance tasks are permanent and say so before they run.
        """
        let credits = NSMutableAttributedString(string: body, attributes: [
            .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.labelColor,
        ])
        let small = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        credits.append(NSAttributedString(string: "\n\nContact: ", attributes: [.font: small, .foregroundColor: NSColor.labelColor]))
        credits.append(NSAttributedString(string: contactEmail, attributes: [.font: small, .link: contactURL]))
        credits.append(NSAttributedString(string: "\n", attributes: [.font: small]))
        credits.append(NSAttributedString(string: repository.absoluteString, attributes: [.font: small, .link: repository]))
        let centered = NSMutableParagraphStyle()
        centered.alignment = .center
        credits.addAttribute(.paragraphStyle, value: centered, range: NSRange(location: 0, length: credits.length))

        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: name,
            .applicationVersion: version,
            .version: build,
            .credits: credits,
            NSApplication.AboutPanelOptionKey(rawValue: "Copyright"): "\(copyright). \(license).",
        ])
    }
}
