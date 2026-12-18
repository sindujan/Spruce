import AppKit
import Foundation

public struct InstalledApp: Identifiable, Hashable, Sendable {
    public var id: URL { url }
    public let url: URL
    public let name: String
    public let bundleID: String
    public let size: Int64
    public let version: String?

    public init(url: URL, name: String, bundleID: String, size: Int64, version: String? = nil) {
        self.url = url; self.name = name; self.bundleID = bundleID; self.size = size; self.version = version
    }
}

/// Lists third-party apps and the support files they leave around the system.
public struct AppUninstaller: Sendable {
    public let home: URL
    public init(home: URL = .userHome) { self.home = home }

    static let leftoverFolders = ["Library/Application Support", "Library/Caches", "Library/Preferences",
                                  "Library/Preferences/ByHost", "Library/Containers", "Library/Group Containers",
                                  "Library/Logs", "Library/Saved Application State", "Library/HTTPStorages",
                                  "Library/WebKit", "Library/LaunchAgents", "Library/Application Scripts",
                                  "Library/Cookies"]
    static let strippedSuffixes = [".plist", ".savedState", ".binarycookies", ".log"]

    public func installedApps(in folders: [URL]? = nil) -> [InstalledApp] {
        let dirs = folders ?? (TestMode.isOn ? [home.appendingPathComponent("Applications")]
                                              : [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")])
        let fm = FileManager.default
        var apps: [InstalledApp] = []
        for dir in dirs {
            for name in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] where name.hasSuffix(".app") {
                let url = dir.appendingPathComponent(name)
                guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier,
                      !id.hasPrefix("com.apple."), SafetyGuard.isRemovable(url, home: home) || dir.path.hasPrefix(home.path)
                else { continue }
                let display = (bundle.infoDictionary?["CFBundleDisplayName"] as? String)
                    ?? (name as NSString).deletingPathExtension
                apps.append(InstalledApp(url: url, name: display, bundleID: id, size: FileSizer.size(of: url),
                                         version: bundle.infoDictionary?["CFBundleShortVersionString"] as? String))
            }
        }
        return apps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    enum Match { case none, bundleID, name }

    /// Does a Library entry belong to the app with this name / bundle id? `otherIDs` are the bundle ids of the
    /// other installed apps: an entry that belongs to one of them (e.g. com.google.chrome.canary when removing
    /// com.google.chrome) is never matched.
    static func match(entry rawEntry: String, name: String, bundleID: String, otherIDs: Set<String> = []) -> Match {
        var entry = rawEntry.lowercased()
        for s in strippedSuffixes where entry.hasSuffix(s) { entry = String(entry.dropLast(s.count)) }
        let bid = bundleID.lowercased()
        if otherIDs.contains(where: { $0 != bid && $0.count > bid.count && (entry == $0 || entry.hasPrefix($0 + ".") || entry.hasSuffix("." + $0)) }) {
            return .none
        }
        if entry == bid || entry.hasPrefix(bid + ".") || entry.hasSuffix("." + bid) { return .bundleID }
        return entry == name.lowercased() ? .name : .none
    }

    static func matches(entry: String, name: String, bundleID: String) -> Bool {
        match(entry: entry, name: name, bundleID: bundleID) != .none
    }

    /// Support files of `app`. Bundle-id matches are pre-selected; folders matched only by the app's name
    /// (which other apps from the same maker may share) are listed but not pre-selected.
    public func leftovers(for app: InstalledApp, otherApps: [InstalledApp] = []) -> [CleanItem] {
        let fm = FileManager.default
        let others = Set(otherApps.map { $0.bundleID.lowercased() })
        let otherNames = Set(otherApps.filter { $0.bundleID != app.bundleID }.map { $0.name.lowercased() })
        var found: [(URL, String, Bool)] = []
        for folder in Self.leftoverFolders {
            let dir = home.appendingPathComponent(folder)
            for entry in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] {
                let m = Self.match(entry: entry, name: app.name, bundleID: app.bundleID, otherIDs: others)
                guard m != .none else { continue }
                if m == .name && otherNames.contains(entry.lowercased()) { continue }
                found.append((dir.appendingPathComponent(entry), folder.replacingOccurrences(of: "Library/", with: ""), m == .bundleID))
            }
        }
        // Size in parallel with a deadline, so a privacy-protected folder can't hang the list.
        let sized = FileSizer.sizes(of: found.map(\.0), timeout: 10)
        return found.map { url, detail, recommended in
            CleanItem(url: url, size: sized[url] ?? 0,
                      detail: recommended ? detail : detail + " · matched by name only, check it's not shared",
                      recommended: recommended)
        }.sorted { $0.size > $1.size }
    }

    /// Support files whose reverse-DNS name matches no installed app (or vendor). Never pre-selected.
    public func orphanedLeftovers(installed: [InstalledApp]) -> [CleanItem] {
        let fm = FileManager.default
        let running = NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier?.lowercased() }
        let ids = installed.map { $0.bundleID.lowercased() } + running
        let vendors = Set(ids.map { $0.split(separator: ".").prefix(2).joined(separator: ".") })
        let prefixes = ["com.", "org.", "io.", "net.", "app.", "dev.", "co.", "de.", "ru.", "us."]
        var items: [CleanItem] = []
        for folder in ["Library/Containers", "Library/Application Support", "Library/Caches", "Library/Preferences",
                       "Library/Saved Application State", "Library/HTTPStorages"] {
            let dir = home.appendingPathComponent(folder)
            for entry in (try? fm.contentsOfDirectory(atPath: dir.path)) ?? [] {
                var e = entry.lowercased()
                for s in Self.strippedSuffixes where e.hasSuffix(s) { e = String(e.dropLast(s.count)) }
                guard prefixes.contains(where: e.hasPrefix), e.split(separator: ".").count >= 3,
                      !e.hasPrefix("com.apple."), !e.contains("apple")
                else { continue }
                let vendor = e.split(separator: ".").prefix(2).joined(separator: ".")
                if vendors.contains(vendor) || ids.contains(where: { e.hasPrefix($0) || $0.hasPrefix(e) }) { continue }
                // Still registered with macOS (installed somewhere other than /Applications)?
                if !TestMode.isOn, NSWorkspace.shared.urlForApplication(withBundleIdentifier: e) != nil { continue }
                let url = dir.appendingPathComponent(entry)
                items.append(CleanItem(url: url, size: 0, detail: folder.replacingOccurrences(of: "Library/", with: ""), recommended: false))
            }
        }
        let sized = FileSizer.sizes(of: items.map(\.url), timeout: 20)
        return items.compactMap { i in sized[i.url].flatMap { $0 > 0 ? CleanItem(url: i.url, size: $0, detail: i.detail, recommended: false) : nil } }
            .sorted { $0.size > $1.size }
    }
}
