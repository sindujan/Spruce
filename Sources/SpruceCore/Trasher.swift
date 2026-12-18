import Foundation

/// Moves items to the Trash after passing them through `SafetyGuard`.
public enum Trasher {
    public struct Result: Sendable {
        public var removed: [URL] = []
        public var failed: [(url: URL, reason: String)] = []
        public var freedBytes: Int64 = 0
        public init() {}
    }

    public static func moveToTrash(_ items: [CleanItem], home: URL = .userHome) -> Result {
        var result = Result()
        for item in items {
            guard SafetyGuard.isRemovable(item.url, home: home) else {
                result.failed.append((item.url, "Protected location"))
                continue
            }
            do {
                // Trash the physical location that SafetyGuard checked.
                try FileManager.default.trashItem(at: SafetyGuard.physicalURL(item.url), resultingItemURL: nil)
                result.removed.append(item.url)
                result.freedBytes += item.size
            } catch {
                result.failed.append((item.url, error.localizedDescription))
            }
        }
        return result
    }

    /// Permanently deletes exactly these items, each of which must sit directly in the user's Trash folder.
    /// Nothing else in the Trash is touched. Callers must confirm with the user first.
    public static func deleteFromTrash(_ items: [CleanItem], home: URL = .userHome) -> Result {
        var result = Result()
        let fm = FileManager.default
        let trash = home.appendingPathComponent(".Trash")
        // Refuse if ~/.Trash is itself a link to somewhere else.
        let trashIsLink = (try? trash.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) ?? true
        let realTrash = SafetyGuard.realPath(trash.path)
        for item in items {
            let parent = SafetyGuard.realPath(item.url.deletingLastPathComponent().path)
            guard !trashIsLink, let realTrash, parent == realTrash,
                  (try? fm.attributesOfItem(atPath: item.url.path)) != nil
            else {
                result.failed.append((item.url, "Not in the Trash any more"))
                continue
            }
            do {
                try fm.removeItem(at: URL(fileURLWithPath: realTrash).appendingPathComponent(item.url.lastPathComponent))
                result.removed.append(item.url)
                result.freedBytes += item.size
            } catch {
                result.failed.append((item.url, error.localizedDescription))
            }
        }
        return result
    }
}
