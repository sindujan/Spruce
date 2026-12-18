import CryptoKit
import Foundation

public enum DuplicateFinder {
    /// Groups of identical files. Within a group the newest copy comes first and is not recommended for removal.
    /// Groups are sorted by wasted space.
    struct Candidate: Sendable { let url: URL; let size: Int64; let modified: Date }

    /// `roots` are the folders whose contents are searched (each child walked in parallel).
    public static func find(in roots: [URL], minSize: Int64 = 1, timeout: TimeInterval = 60) -> [[CleanItem]] {
        let candidates = UserFileWalker.collect(roots, timeout: timeout) { url, v -> Candidate? in
            let size = Int64(v.fileSize ?? 0)
            // Skip empty files and cloud placeholders (no local data), so hashing never triggers downloads.
            guard size >= max(minSize, 1), (v.totalFileAllocatedSize ?? 0) > 0 else { return nil }
            return Candidate(url: url, size: size, modified: v.contentModificationDate ?? .distantPast)
        }
        let bySize = Dictionary(grouping: candidates, by: \.size)

        var groups: [[CleanItem]] = []
        for (_, sameSize) in bySize where sameSize.count > 1 {
            if Task.isCancelled { break }
            let byHead = Dictionary(grouping: sameSize) { hash($0.url, limit: 65_536) ?? UUID().uuidString }
            for (_, sameHead) in byHead where sameHead.count > 1 {
                let byFull = sameHead.count == 2 && sameHead[0].size <= 65_536
                    ? ["small": sameHead]
                    : Dictionary(grouping: sameHead) { hash($0.url, limit: nil) ?? UUID().uuidString }
                for (_, dupes) in byFull where dupes.count > 1 {
                    let sorted = dupes.sorted { $0.modified > $1.modified }
                    groups.append(sorted.enumerated().map { i, c in
                        CleanItem(url: c.url, size: c.size,
                                  detail: (i == 0 ? "Newest copy · " : "") + c.url.deletingLastPathComponent().path,
                                  recommended: i != 0)
                    })
                }
            }
        }
        return groups.sorted { wasted($0) > wasted($1) }
    }

    static func wasted(_ g: [CleanItem]) -> Int64 { g.dropFirst().reduce(0) { $0 + $1.size } }

    /// SHA-256 of the first `limit` bytes (or the whole file when nil).
    static func hash(_ url: URL, limit: Int?) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        var hasher = SHA256()
        var remaining = limit ?? Int.max
        while remaining > 0 {
            let chunk = (try? h.read(upToCount: min(1 << 20, remaining))) ?? nil
            guard let chunk, !chunk.isEmpty else { break }
            hasher.update(data: chunk)
            remaining -= chunk.count
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
