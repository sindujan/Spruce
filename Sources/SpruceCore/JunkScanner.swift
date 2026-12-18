import Foundation

/// Finds regenerable junk: caches, logs, developer leftovers, mail downloads, Trash.
public struct JunkScanner: Sendable {
    public let home: URL
    public init(home: URL = .userHome) { self.home = home }

    func path(_ p: String) -> URL { home.appendingPathComponent(p) }

    /// All groups, each scanned in parallel so a slow folder doesn't hold up the others.
    public func scan() -> [CleanGroup] {
        let builders: [@Sendable () -> CleanGroup] = [
            { CleanGroup(id: "userCache", title: "User Cache Files",
                         subtitle: "Temporary data apps rebuild when needed", icon: "internaldrive",
                         items: FileSizer.children(of: path("Library/Caches"), minSize: 4_096, timeout: 15)
                            .map(Self.holdBackHuge)) },
            { CleanGroup(id: "userLogs", title: "User Log Files",
                         subtitle: "Diagnostic logs written by apps", icon: "doc.text",
                         items: FileSizer.children(of: path("Library/Logs"), timeout: 15)) },
            { CleanGroup(id: "savedState", title: "Saved App State",
                         subtitle: "Window positions restored at relaunch", icon: "macwindow.on.rectangle",
                         items: FileSizer.children(of: path("Library/Saved Application State"), timeout: 15)) },
            { CleanGroup(id: "developer", title: "Developer Junk",
                         subtitle: "Xcode build data, simulator caches, package-manager caches", icon: "hammer",
                         items: developerJunk()) },
            { CleanGroup(id: "mail", title: "Mail Attachments",
                         subtitle: "Downloaded attachments; originals stay on the mail server", icon: "paperclip",
                         items: FileSizer.children(of: path("Library/Containers/com.apple.mail/Data/Library/Mail Downloads"),
                                                   recommended: false, timeout: 15)) },
            { CleanGroup(id: "installers", title: "Old Installers",
                         subtitle: "Disk images and installer packages in Downloads", icon: "shippingbox",
                         items: oldInstallers()) },
            { trash() },
        ]
        final class Slots: @unchecked Sendable {
            var groups: [CleanGroup?]
            let lock = NSLock()
            init(_ n: Int) { groups = Array(repeating: nil, count: n) }
        }
        let slots = Slots(builders.count)
        DispatchQueue.concurrentPerform(iterations: builders.count) { i in
            let g = builders[i]()
            slots.lock.withLock { slots.groups[i] = g }
        }
        return slots.groups.compactMap { $0 }
    }

    /// Single items this big are listed but not pre-selected: they are often deliberate (e.g. a video app's disk cache).
    public static let hugeItemThreshold: Int64 = 20_000_000_000

    static func holdBackHuge(_ item: CleanItem) -> CleanItem {
        guard item.size >= hugeItemThreshold else { return item }
        return CleanItem(url: item.url, size: item.size, name: item.name,
                         detail: "Very large: check you don't need it before removing", recommended: false)
    }

    public func trash() -> CleanGroup {
        CleanGroup(id: "trash", title: "Trash Bin", subtitle: "Items already in your Trash", icon: "trash",
                   items: FileSizer.children(of: path(".Trash"), minSize: 0))
    }

    func developerJunk() -> [CleanItem] {
        var items: [CleanItem] = []
        let recommended = ["Library/Developer/Xcode/DerivedData", "Library/Developer/CoreSimulator/Caches",
                           "Library/Developer/Xcode/iOS DeviceSupport", "Library/Developer/Xcode/watchOS DeviceSupport",
                           ".npm/_cacache", ".gradle/caches", ".cache"]
        for p in recommended {
            items += FileSizer.children(of: path(p), detail: { _ in p })
        }
        // Archives are needed to symbolicate crash reports: offer them, but don't pre-select.
        items += FileSizer.children(of: path("Library/Developer/Xcode/Archives"), recommended: false,
                                    detail: { _ in "Xcode Archive" })
        return items
    }

    func oldInstallers() -> [CleanItem] {
        let exts: Set<String> = ["dmg", "pkg", "mpkg", "iso", "xip"]
        let downloads = path("Downloads")
        let monthAgo = Date().addingTimeInterval(-30 * 86_400)
        // Only installers older than a month are pre-selected.
        return FileSizer.children(of: downloads).filter { exts.contains($0.url.pathExtension.lowercased()) }.map { item in
            let d = (try? item.url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            return CleanItem(url: item.url, size: item.size, detail: "Downloaded " + formatRelative(d),
                             recommended: (d ?? .distantPast) < monthAgo)
        }
    }
}
