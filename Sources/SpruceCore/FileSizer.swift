import Foundation

/// Computes on-disk (allocated) sizes without following symlinks.
public enum FileSizer {
    static let keys: [URLResourceKey] = [.isSymbolicLinkKey, .isDirectoryKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey]

    /// Allocated size of a file, or of a folder's contents (recursive). Unreadable parts count as zero.
    /// Stops early (returning a partial total) once `deadline` passes.
    public static func size(of url: URL, deadline: Date = .distantFuture) -> Int64 {
        guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return 0 }
        if values.isSymbolicLink == true { return 0 }
        if values.isDirectory != true { return allocated(values) }

        var total: Int64 = 0
        var visited = 0
        let enumerator = FileManager.default.enumerator(
            at: url, includingPropertiesForKeys: keys, options: [],
            errorHandler: { _, _ in true })
        while let child = enumerator?.nextObject() as? URL {
            visited += 1
            if visited % 128 == 0, Date() > deadline { break }
            guard let v = try? child.resourceValues(forKeys: Set(keys)) else { continue }
            if v.isSymbolicLink == true || v.isDirectory == true { continue }
            total += allocated(v)
        }
        return total
    }

    private static func allocated(_ v: URLResourceValues) -> Int64 {
        Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
    }

    /// Thread-safe result collector for parallel sizing.
    private final class Results: @unchecked Sendable {
        private let lock = NSLock()
        private var sizes: [String: Int64] = [:]
        func set(_ name: String, _ size: Int64) { lock.withLock { sizes[name] = size } }
        func snapshot() -> [String: Int64] { lock.withLock { sizes } }
    }

    /// The immediate children of a folder as clean items (hidden files included). Empty if unreadable.
    ///
    /// Children are measured in parallel. Some folders (for example ones macOS guards with privacy controls)
    /// can block reads indefinitely, so anything not measured within `timeout` seconds is left out
    /// rather than stalling the scan.
    public static func children(of folder: URL, minSize: Int64 = 1, recommended: Bool = true, timeout: TimeInterval = 20,
                                detail: ((URL) -> String?)? = nil) -> [CleanItem] {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: folder.path) else { return [] }
        let wanted = names.filter { $0 != ".DS_Store" && $0 != ".localized" }
        let deadline = Date().addingTimeInterval(timeout)
        let results = Results()
        let group = DispatchGroup()
        for name in wanted {
            let u = folder.appendingPathComponent(name)
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                let s = size(of: u, deadline: deadline)
                // Results that arrive after the deadline are ignored.
                if Date() <= deadline.addingTimeInterval(0.5) { results.set(name, s) }
                group.leave()
            }
        }
        _ = group.wait(timeout: .now() + timeout + 1)
        let sizes = results.snapshot()
        return wanted.compactMap { name -> CleanItem? in
            guard let s = sizes[name], s >= minSize else { return nil }
            let u = folder.appendingPathComponent(name)
            return CleanItem(url: u, size: s, detail: detail?(u), recommended: recommended)
        }
    }

    /// Sizes several items in parallel. Items not measured within `timeout` seconds are missing from the result.
    public static func sizes(of urls: [URL], timeout: TimeInterval) -> [URL: Int64] {
        let deadline = Date().addingTimeInterval(timeout)
        let results = Results()
        let group = DispatchGroup()
        for u in urls {
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                let s = size(of: u, deadline: deadline)
                if Date() <= deadline.addingTimeInterval(0.5) { results.set(u.path, s) }
                group.leave()
            }
        }
        _ = group.wait(timeout: .now() + timeout + 1)
        let sizes = results.snapshot()
        return Dictionary(uniqueKeysWithValues: urls.compactMap { u in sizes[u.path].map { (u, $0) } })
    }
}
