import Foundation

/// Enumerates regular user files under roots, skipping hidden files, `~/Library` and app bundle contents.
enum UserFileWalker {
    static let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .isDirectoryKey, .totalFileAllocatedSizeKey,
                                            .fileSizeKey, .contentAccessDateKey, .contentModificationDateKey, .isPackageKey]

    private final class Collector<T>: @unchecked Sendable {
        private let lock = NSLock()
        private var items: [T] = []
        private var stopped = false
        func add(_ t: T) { lock.withLock { if !stopped { items.append(t) } } }
        var isStopped: Bool { lock.withLock { stopped } }
        func stop() -> [T] { lock.withLock { stopped = true; return items } }
    }

    /// Walks every root, each top-level subfolder on its own thread. Some folders block reads until the user
    /// answers a privacy prompt, so whatever has been found when `timeout` passes is returned.
    static func collect<T>(_ roots: [URL], timeout: TimeInterval,
                           _ transform: @escaping @Sendable (URL, URLResourceValues) -> T?) -> [T] {
        let out = Collector<T>()
        let group = DispatchGroup()
        let fm = FileManager.default
        for root in roots {
            let skip = Set(["Library", ".Trash"].map { root.appendingPathComponent($0).standardizedFileURL.path })
            for name in (try? fm.contentsOfDirectory(atPath: root.path)) ?? [] where !name.hasPrefix(".") {
                let url = root.appendingPathComponent(name)
                if skip.contains(url.standardizedFileURL.path) { continue }
                group.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    defer { group.leave() }
                    guard let v = try? url.resourceValues(forKeys: keys), v.isSymbolicLink != true else { return }
                    if v.isRegularFile == true { if let t = transform(url, v) { out.add(t) }; return }
                    guard v.isDirectory == true, v.isPackage != true else { return }
                    guard let e = fm.enumerator(at: url, includingPropertiesForKeys: Array(keys),
                                                options: [.skipsHiddenFiles, .skipsPackageDescendants],
                                                errorHandler: { _, _ in true }) else { return }
                    var n = 0
                    while let child = e.nextObject() as? URL {
                        n += 1
                        if n % 256 == 0, out.isStopped { return }
                        guard let cv = try? child.resourceValues(forKeys: keys), cv.isRegularFile == true,
                              cv.isSymbolicLink != true else { continue }
                        if let t = transform(child, cv) { out.add(t) }
                    }
                }
            }
        }
        _ = group.wait(timeout: .now() + timeout)
        return out.stop()
    }
}

public enum LargeFileScanner {
    /// Files at least `minSize` bytes, largest first.
    /// Uses allocated size, so cloud placeholders that aren't downloaded don't count.
    public static func scan(root: URL = .userHome, minSize: Int64 = 50_000_000, timeout: TimeInterval = 90) -> [CleanItem] {
        UserFileWalker.collect([root], timeout: timeout) { url, v -> CleanItem? in
            let size = Int64(v.totalFileAllocatedSize ?? 0)
            guard size >= minSize else { return nil }
            let opened = v.contentAccessDate ?? v.contentModificationDate
            return CleanItem(url: url, size: size,
                             detail: "Last opened \(formatRelative(opened)) · \(url.deletingLastPathComponent().path)",
                             recommended: false)
        }
        .sorted { $0.size > $1.size }
    }
}

public enum SpaceLens {
    /// Immediate children with their total sizes, largest first.
    public static func children(of folder: URL) -> [CleanItem] {
        FileSizer.children(of: folder, minSize: 0, recommended: false).sorted { $0.size > $1.size }
    }
}
