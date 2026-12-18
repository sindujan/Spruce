import Foundation

/// Decides whether a path may ever be removed by Spruce. Conservative by design.
public enum SafetyGuard {
    static let forbiddenPrefixes = ["/System", "/usr", "/bin", "/sbin", "/private/var/db", "/private/etc", "/etc",
                                    "/dev", "/cores", "/opt", "/Volumes", "/Network"]
    /// System-level folders whose *children* may be removed (with admin rights the OS will ask for).
    static let allowedSystemParents = ["/Library/Caches", "/Library/Logs", "/Library/LaunchAgents", "/Library/LaunchDaemons"]
    /// Folders inside ~/Library that hold credentials or synced data: never removed, nor anything in them.
    static let protectedLibraryFolders: Set<String> = ["keychains", "mobile documents", "mail", "messages",
                                                       "cloudstorage", "accounts"]
    /// Apple apps that ship with macOS and must never be removed.
    static let appleApps: Set<String> = ["Safari.app", "Mail.app", "Messages.app", "FaceTime.app", "Photos.app",
                                         "Music.app", "TV.app", "Podcasts.app", "App Store.app", "System Settings.app",
                                         "Finder.app", "Calendar.app", "Contacts.app", "Notes.app", "Reminders.app",
                                         "Maps.app", "Books.app", "News.app", "Stocks.app", "Home.app", "Preview.app",
                                         "QuickTime Player.app", "Utilities", "Siri.app", "Weather.app", "Clock.app",
                                         "Passwords.app", "iPhone Mirroring.app", "Image Playground.app", "Journal.app"]

    /// The item's real location: its parent folder with every symlink resolved (the item itself is kept as is,
    /// so trashing a symlink removes the link, not its target).
    public static func physicalURL(_ url: URL) -> URL {
        let std = url.standardizedFileURL
        // Resolve the deepest ancestor that exists, then re-append the rest.
        var head = std.deletingLastPathComponent()
        var tail = [std.lastPathComponent]
        while realPath(head.path) == nil, head.path != "/" {
            tail.insert(head.lastPathComponent, at: 0)
            head = head.deletingLastPathComponent()
        }
        return tail.reduce(URL(fileURLWithPath: realPath(head.path) ?? head.path)) { $0.appendingPathComponent($1) }
    }

    static func realPath(_ path: String) -> String? {
        guard let p = realpath(path, nil) else { return nil }
        defer { free(p) }
        return String(cString: p)
    }

    /// A path passes only if both the path as written and its physical location pass every rule.
    public static func isRemovable(_ url: URL, home: URL = .userHome) -> Bool {
        let realHome = URL(fileURLWithPath: realPath(home.path) ?? home.standardizedFileURL.path)
        return check(url.standardizedFileURL.path, homePath: home.standardizedFileURL.path, url: url)
            && check(physicalURL(url).path, homePath: realHome.path, url: url)
    }

    static func check(_ path: String, homePath: String, url: URL) -> Bool {
        let parts = path.split(separator: "/").map(String.init)
        guard !parts.isEmpty else { return false }
        let lower = path.lowercased()

        for p in forbiddenPrefixes where lower == p.lowercased() || lower.hasPrefix(p.lowercased() + "/") { return false }

        // Inside the user's home (paths compared case-insensitively, like the default APFS volume).
        if lower.hasPrefix(homePath.lowercased() + "/") {
            let rel = String(path.dropFirst(homePath.count + 1)).split(separator: "/").map { $0.lowercased() }
            if rel.count < 2 { return false }                       // ~ itself or ~/Documents, ~/Library, ~/.Trash
            if rel[0] == "library" {
                if rel.count < 3 { return false }                   // ~/Library/Caches, ~/Library/Application Support
                if protectedLibraryFolders.contains(rel[1]) { return false }
                // Apple's own sandboxed data (Notes, Messages, …): only caches and Mail's downloaded attachments.
                if ["containers", "group containers"].contains(rel[1]),
                   rel[2].hasPrefix("com.apple.") || rel[2].hasPrefix("group.com.apple."),
                   !rel.dropFirst(3).contains(where: { $0 == "caches" || $0 == "mail downloads" }) { return false }
            }
            return true
        }
        // In test mode nothing outside the test home may be touched.
        if TestMode.isOn { return false }

        // Third-party apps in /Applications.
        if parts.count == 2, parts[0] == "Applications" {
            return parts[1].hasSuffix(".app") && !appleApps.contains(parts[1]) && !isAppleBundle(url)
        }

        // Children of a few system-level folders.
        for parent in allowedSystemParents where path.hasPrefix(parent + "/") {
            return parts.count > parent.split(separator: "/").count
        }
        return false
    }

    static func isAppleBundle(_ url: URL) -> Bool {
        guard let id = Bundle(url: url)?.bundleIdentifier else { return false }
        return id.hasPrefix("com.apple.")
    }
}
