import Foundation

/// Finds browsing traces: history, caches, cookies and recent-items lists.
public struct PrivacyScanner: Sendable {
    public let home: URL
    public init(home: URL = .userHome) { self.home = home }

    func path(_ p: String) -> URL { home.appendingPathComponent(p) }

    static let chromium: [(id: String, name: String, support: String, cache: String)] = [
        ("chrome", "Google Chrome", "Library/Application Support/Google/Chrome", "Library/Caches/Google/Chrome"),
        ("edge", "Microsoft Edge", "Library/Application Support/Microsoft Edge", "Library/Caches/Microsoft Edge"),
        ("brave", "Brave", "Library/Application Support/BraveSoftware/Brave-Browser", "Library/Caches/BraveSoftware/Brave-Browser"),
        ("arc", "Arc", "Library/Application Support/Arc/User Data", "Library/Caches/Arc"),
        ("dia", "Dia", "Library/Application Support/Dia/User Data", "Library/Caches/Dia"),
        ("vivaldi", "Vivaldi", "Library/Application Support/Vivaldi", "Library/Caches/Vivaldi"),
    ]

    public func scan() -> [CleanGroup] {
        var groups: [CleanGroup] = []
        let fm = FileManager.default

        // Safari (needs Full Disk Access).
        var safari: [CleanItem] = []
        for f in ["History.db", "History.db-wal", "History.db-shm"] {
            add(&safari, path("Library/Safari/\(f)"), detail: "Browsing history")
        }
        add(&safari, path("Library/Caches/com.apple.Safari"), detail: "Web cache")
        add(&safari, path("Library/Containers/com.apple.Safari/Data/Library/Caches"), detail: "Web cache")
        groups.append(CleanGroup(id: "safari", title: "Safari", subtitle: "History and cache", icon: "safari", items: safari))

        // Chromium-based browsers.
        for b in Self.chromium {
            let root = path(b.support)
            guard fm.fileExists(atPath: root.path) else { continue }
            var items: [CleanItem] = []
            let profiles = ((try? fm.contentsOfDirectory(atPath: root.path)) ?? [])
                .filter { $0 == "Default" || $0.hasPrefix("Profile ") }
            for profile in profiles {
                let p = root.appendingPathComponent(profile)
                for f in ["History", "History-journal", "Visited Links", "Top Sites", "Top Sites-journal"] {
                    add(&items, p.appendingPathComponent(f), detail: "\(profile) · browsing history")
                }
                add(&items, p.appendingPathComponent("Cookies"), detail: "\(profile) · cookies (signs you out)", recommended: false)
                add(&items, p.appendingPathComponent("Web Data"), detail: "\(profile) · saved addresses, payment cards, search engines and autofill (may sign you out)", recommended: false)
            }
            for c in FileSizer.children(of: path(b.cache)) {
                items.append(CleanItem(url: c.url, size: c.size, name: "Cache · \(c.name)", detail: "Web cache"))
            }
            groups.append(CleanGroup(id: b.id, title: b.name, subtitle: "History, cache and cookies", icon: "globe", items: items))
        }

        // Firefox: keep places.sqlite (it also holds bookmarks).
        let ffProfiles = path("Library/Application Support/Firefox/Profiles")
        if fm.fileExists(atPath: ffProfiles.path) {
            var items: [CleanItem] = []
            for profile in (try? fm.contentsOfDirectory(atPath: ffProfiles.path)) ?? [] {
                let p = ffProfiles.appendingPathComponent(profile)
                add(&items, p.appendingPathComponent("formhistory.sqlite"), detail: "\(profile) · saved form entries (autofill)", recommended: false)
                add(&items, p.appendingPathComponent("cookies.sqlite"), detail: "\(profile) · cookies (signs you out)", recommended: false)
            }
            items += FileSizer.children(of: path("Library/Caches/Firefox/Profiles"), detail: { _ in "Web cache" })
            groups.append(CleanGroup(id: "firefox", title: "Firefox", subtitle: "Form history, cache and cookies", icon: "flame", items: items))
        }

        // Recent items lists (Finder sidebar "Recents", app recent documents).
        let recents = FileSizer.children(of: path("Library/Application Support/com.apple.sharedfilelist"), minSize: 0)
            // Only the "recent" lists: never Finder sidebar Favorites, volumes, projects or iCloud items.
            .filter { $0.url.lastPathComponent.localizedCaseInsensitiveContains("recent") }
        groups.append(CleanGroup(id: "recents", title: "Recent Items Lists",
                                 subtitle: "Lists of recently opened documents, apps and servers",
                                 icon: "clock.arrow.circlepath", items: recents))
        return groups
    }

    private func add(_ items: inout [CleanItem], _ url: URL, detail: String, recommended: Bool = true) {
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        items.append(CleanItem(url: url, size: FileSizer.size(of: url, deadline: Date().addingTimeInterval(10)), detail: detail, recommended: recommended))
    }
}
