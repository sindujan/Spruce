import Foundation

/// One confirmed cleanup. Holds only an area name, a count and a size: never file names or paths.
public struct CleanupRecord: Codable, Sendable, Equatable {
    /// `trashed`: moved to the Trash (cleaned up, still recoverable). `deleted`: permanently deleted from the Trash (space freed).
    public enum Kind: String, Codable, Sendable { case trashed, deleted }
    public var date: Date
    public var area: String
    public var kind: Kind
    public var items: Int
    public var bytes: Int64

    public init(date: Date = Date(), area: String, kind: Kind, items: Int, bytes: Int64) {
        self.date = date
        self.area = area
        self.kind = kind
        self.items = items
        self.bytes = bytes
    }
}

/// What the last Smart Care scan found, so the dashboard can show it after a relaunch.
public struct ScanSummary: Codable, Sendable, Equatable {
    public var date: Date
    public var junkBytes: Int64
    public var trashBytes: Int64
    public var trashItems: Int
    public var suspicious: Int
    public var leftoversBytes: Int64
    public var largeFiles: Int
    public var largeFilesBytes: Int64

    public init(date: Date = Date(), junkBytes: Int64, trashBytes: Int64, trashItems: Int, suspicious: Int,
                leftoversBytes: Int64, largeFiles: Int, largeFilesBytes: Int64) {
        self.date = date
        self.junkBytes = junkBytes
        self.trashBytes = trashBytes
        self.trashItems = trashItems
        self.suspicious = suspicious
        self.leftoversBytes = leftoversBytes
        self.largeFiles = largeFiles
        self.largeFilesBytes = largeFilesBytes
    }
}

/// Bytes cleaned on one calendar day.
public struct DayTotal: Sendable, Equatable {
    public let day: Date
    public let trashed: Int64
    public let deleted: Int64
}

/// Everything the dashboard remembers between launches.
public struct Activity: Codable, Sendable, Equatable {
    public static let maxRecords = 1000
    public var lastScan: ScanSummary?
    public var cleanups: [CleanupRecord]

    public init(lastScan: ScanSummary? = nil, cleanups: [CleanupRecord] = []) {
        self.lastScan = lastScan
        self.cleanups = cleanups
    }

    /// Adds a cleanup that removed something; keeps only the newest `maxRecords`.
    public mutating func record(_ r: CleanupRecord) {
        guard r.items > 0 else { return }
        cleanups.append(r)
        if cleanups.count > Self.maxRecords { cleanups.removeFirst(cleanups.count - Self.maxRecords) }
    }

    public func total(_ kind: CleanupRecord.Kind, since: Date? = nil) -> Int64 {
        cleanups.filter { r in r.kind == kind && (since.map { r.date >= $0 } ?? true) }.reduce(0) { $0 + $1.bytes }
    }

    /// One entry per day for the `days` days ending on `endingAt`'s day, oldest first. Empty days are zero.
    public func dailyTotals(days: Int, endingAt: Date, calendar: Calendar = .current) -> [DayTotal] {
        guard days > 0 else { return [] }
        let today = calendar.startOfDay(for: endingAt)
        // Each day's own start: on a day when daylight saving begins at midnight, the day starts at 01:00, so
        // stepping back from today's start time would give keys that never match the records' days.
        let starts: [Date] = (0..<days).reversed().compactMap {
            calendar.date(byAdding: .day, value: -$0, to: today).map { calendar.startOfDay(for: $0) }
        }
        var trashed = [Date: Int64](), deleted = [Date: Int64]()
        for r in cleanups {
            let d = calendar.startOfDay(for: r.date)
            if r.kind == .trashed { trashed[d, default: 0] += r.bytes } else { deleted[d, default: 0] += r.bytes }
        }
        return starts.map { DayTotal(day: $0, trashed: trashed[$0] ?? 0, deleted: deleted[$0] ?? 0) }
    }
}

/// Reads and writes `activity.json` in the app's Application Support folder (inside the test home in test mode).
public enum ActivityStore {
    public static func url(home: URL = .userHome) -> URL {
        home.appendingPathComponent("Library/Application Support/Spruce/activity.json")
    }

    /// What `load` found. `safeToSave` is false only when a file is there but couldn't be read or moved aside:
    /// the caller must then not save over it, so the old history is never lost.
    public struct Loaded: Sendable {
        public let activity: Activity
        public let safeToSave: Bool
    }

    /// A missing file gives empty activity. A file that is there but can't be read or decoded is renamed aside
    /// (never deleted) and empty activity is returned, so the next save starts fresh without losing the old bytes.
    public static func load(from url: URL) -> Loaded {
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path) else { return Loaded(activity: Activity(), safeToSave: true) }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = try? Data(contentsOf: url), let a = try? decoder.decode(Activity.self, from: data) {
            return Loaded(activity: a, safeToSave: true)
        }
        let dir = url.deletingLastPathComponent()
        var aside = dir.appendingPathComponent("activity-unreadable.json")
        var n = 2
        while fm.fileExists(atPath: aside.path) {
            aside = dir.appendingPathComponent("activity-unreadable-\(n).json")
            n += 1
        }
        let moved = (try? fm.moveItem(at: url, to: aside)) != nil
        return Loaded(activity: Activity(), safeToSave: moved)
    }

    public static func save(_ a: Activity, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(a).write(to: url, options: .atomic)
    }
}

/// The dashboard's one-word verdict on the Mac.
public enum Health {
    public enum Level: Sendable, Equatable { case good, attention, lowSpace }

    public static let lowSpaceBytes: Int64 = 10_000_000_000
    public static let junkBytes: Int64 = 1_000_000_000
    public static let trashBytes: Int64 = 2_000_000_000
    public static let staleDays = 14

    /// `diskTotal == 0` means the disk hasn't been measured yet, so the space rule is skipped.
    public static func assess(diskFree: Int64, diskTotal: Int64, scan: ScanSummary?, now: Date) -> (level: Level, reasons: [String]) {
        var reasons: [String] = []
        var low = false
        if diskTotal > 0, diskFree < lowSpaceBytes || Double(diskFree) < Double(diskTotal) * 0.10 {
            low = true
            reasons.append("Only \(formatBytes(diskFree)) free")
        }
        if let s = scan {
            // A scan dated in the future (clock change) counts as fresh.
            let days = Int(now.timeIntervalSince(s.date) / 86_400)
            if days > staleDays { reasons.append("Last checkup \(days) days ago") }
            if s.suspicious > 0 { reasons.append("\(s.suspicious) suspicious startup item\(s.suspicious == 1 ? "" : "s")") }
            if s.junkBytes >= junkBytes { reasons.append("\(formatBytes(s.junkBytes)) of junk") }
            if s.trashBytes >= trashBytes { reasons.append("\(formatBytes(s.trashBytes)) in the Trash") }
        } else {
            reasons.append("No checkup yet")
        }
        return (low ? .lowSpace : reasons.isEmpty ? .good : .attention, reasons)
    }
}
