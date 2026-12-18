import Foundation
import Testing
@testable import SpruceCore

private func scan(daysAgo: Double = 0, junk: Int64 = 0, trash: Int64 = 0, suspicious: Int = 0, now: Date = Date()) -> ScanSummary {
    ScanSummary(date: now.addingTimeInterval(-daysAgo * 86_400), junkBytes: junk, trashBytes: trash, trashItems: 0,
                suspicious: suspicious, leftoversBytes: 0, largeFiles: 0, largeFilesBytes: 0)
}

@Test func activityRoundTripsThroughFile() throws {
    let t = try TempDir()
    let url = ActivityStore.url(home: t.url)
    let date = Date(timeIntervalSince1970: 1_800_000_000)
    let a = Activity(lastScan: scan(junk: 5, trash: 6, suspicious: 1, now: date),
                     cleanups: [CleanupRecord(date: date, area: "System Junk", kind: .trashed, items: 3, bytes: 100),
                                CleanupRecord(date: date, area: "Trash", kind: .deleted, items: 1, bytes: 50)])
    try ActivityStore.save(a, to: url)
    #expect(ActivityStore.load(from: url).activity == a)
}

@Test func missingActivityFileIsEmpty() throws {
    let t = try TempDir()
    #expect(ActivityStore.load(from: ActivityStore.url(home: t.url)).activity == Activity())
}

@Test func unreadableActivityFileIsMovedAsideNotDeleted() throws {
    let t = try TempDir()
    let url = ActivityStore.url(home: t.url)
    try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("not json".utf8).write(to: url)
    let loaded = ActivityStore.load(from: url)
    #expect(loaded.activity == Activity())
    #expect(loaded.safeToSave)
    let aside = url.deletingLastPathComponent().appendingPathComponent("activity-unreadable.json")
    #expect(try Data(contentsOf: aside) == Data("not json".utf8))
}

@Test func recordIgnoresEmptyCleanupsAndCapsHistory() {
    var a = Activity()
    a.record(CleanupRecord(area: "X", kind: .trashed, items: 0, bytes: 0))
    #expect(a.cleanups.isEmpty)
    for i in 0..<(Activity.maxRecords + 5) {
        a.record(CleanupRecord(area: "A\(i)", kind: .trashed, items: 1, bytes: 1))
    }
    #expect(a.cleanups.count == Activity.maxRecords)
    #expect(a.cleanups.first?.area == "A5")
}

@Test func totalsSplitByKindAndDate() {
    let now = Date()
    var a = Activity()
    a.record(CleanupRecord(date: now.addingTimeInterval(-40 * 86_400), area: "Old", kind: .trashed, items: 1, bytes: 1_000))
    a.record(CleanupRecord(date: now, area: "New", kind: .trashed, items: 1, bytes: 200))
    a.record(CleanupRecord(date: now, area: "Trash", kind: .deleted, items: 1, bytes: 30))
    #expect(a.total(.trashed) == 1_200)
    #expect(a.total(.deleted) == 30)
    #expect(a.total(.trashed, since: now.addingTimeInterval(-86_400)) == 200)
}

@Test func dailyTotalsCoverEveryDay() {
    let now = Date()
    var a = Activity()
    a.record(CleanupRecord(date: now, area: "Today", kind: .trashed, items: 1, bytes: 70))
    a.record(CleanupRecord(date: now, area: "Trash", kind: .deleted, items: 1, bytes: 5))
    a.record(CleanupRecord(date: now.addingTimeInterval(-90 * 86_400), area: "Ancient", kind: .trashed, items: 1, bytes: 9))
    let days = a.dailyTotals(days: 30, endingAt: now)
    #expect(days.count == 30)
    #expect(days.first!.day < days.last!.day)
    #expect(days.last! == DayTotal(day: Calendar.current.startOfDay(for: now), trashed: 70, deleted: 5))
    #expect(days.dropLast().allSatisfy { $0.trashed == 0 && $0.deleted == 0 })
}

@Test func healthRules() {
    let now = Date()
    let gb: Int64 = 1_000_000_000
    #expect(Health.assess(diskFree: 5 * gb, diskTotal: 500 * gb, scan: scan(now: now), now: now).level == .lowSpace)
    #expect(Health.assess(diskFree: 40 * gb, diskTotal: 500 * gb, scan: scan(now: now), now: now).level == .lowSpace)  // < 10%
    #expect(Health.assess(diskFree: 0, diskTotal: 0, scan: scan(now: now), now: now).level == .good)  // not measured yet
    #expect(Health.assess(diskFree: 200 * gb, diskTotal: 500 * gb, scan: nil, now: now).level == .attention)
    #expect(Health.assess(diskFree: 200 * gb, diskTotal: 500 * gb, scan: scan(daysAgo: 15, now: now), now: now).level == .attention)
    #expect(Health.assess(diskFree: 200 * gb, diskTotal: 500 * gb, scan: scan(daysAgo: -1, now: now), now: now).level == .good)
    #expect(Health.assess(diskFree: 200 * gb, diskTotal: 500 * gb, scan: scan(suspicious: 1, now: now), now: now).level == .attention)
    #expect(Health.assess(diskFree: 200 * gb, diskTotal: 500 * gb, scan: scan(junk: gb, now: now), now: now).level == .attention)
    #expect(Health.assess(diskFree: 200 * gb, diskTotal: 500 * gb, scan: scan(trash: 2 * gb, now: now), now: now).level == .attention)
    let clear = Health.assess(diskFree: 200 * gb, diskTotal: 500 * gb, scan: scan(junk: gb - 1, trash: 2 * gb - 1, now: now), now: now)
    #expect(clear.level == .good)
    #expect(clear.reasons.isEmpty)
}

@Test func activityStoreURLFollowsHome() throws {
    let t = try TempDir()
    #expect(ActivityStore.url(home: t.url).path == t.url.path + "/Library/Application Support/Spruce/activity.json")
}

@Test func unreadableActivityFileThatCantMoveIsNotSavedOver() throws {
    let t = try TempDir()
    let url = ActivityStore.url(home: t.url)
    let dir = url.deletingLastPathComponent()
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    try Data("not json".utf8).write(to: url)
    // A read-only folder: the bad file can be neither renamed aside nor replaced.
    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dir.path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dir.path) }
    let loaded = ActivityStore.load(from: url)
    #expect(loaded.activity == Activity())
    #expect(!loaded.safeToSave)
    #expect(try Data(contentsOf: url) == Data("not json".utf8))
}

@Test func dailyTotalsSurviveMidnightDaylightSaving() throws {
    // In Santiago, clocks went from 00:00 to 01:00 on 8 September 2024, so that day starts at 01:00.
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = try #require(TimeZone(identifier: "America/Santiago"))
    let dstDay = try #require(cal.date(from: DateComponents(year: 2024, month: 9, day: 8, hour: 12)))
    let dayBefore = try #require(cal.date(from: DateComponents(year: 2024, month: 9, day: 7, hour: 12)))
    var a = Activity()
    a.record(CleanupRecord(date: dayBefore, area: "X", kind: .trashed, items: 1, bytes: 42))
    let days = a.dailyTotals(days: 30, endingAt: dstDay, calendar: cal)
    #expect(days.count == 30)
    #expect(days[28].trashed == 42)
}
