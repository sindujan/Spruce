import Foundation
import Testing
@testable import SpruceCore

/// Creates a throwaway directory tree for a test in the system temp folder. It is left in place (never deleted
/// by the tests); macOS clears the temp folder on its own.
final class TempDir {
    let url: URL
    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("spruce-tests-\(UUID().uuidString)", isDirectory: true)
            .resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    deinit {
        // Restore permissions so the system can clear the folder later.
        let fm = FileManager.default
        if let e = fm.enumerator(at: url, includingPropertiesForKeys: nil) {
            for case let u as URL in e { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: u.path) }
        }
    }

    @discardableResult
    func file(_ path: String, bytes: Int, fill: UInt8 = 0x41) throws -> URL {
        let u = url.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(repeating: fill, count: bytes).write(to: u)
        return u
    }

    @discardableResult
    func dir(_ path: String) throws -> URL {
        let u = url.appendingPathComponent(path, isDirectory: true)
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }
}

// MARK: - FileSizer

@Test func sizeCountsNestedFiles() throws {
    let t = try TempDir()
    try t.file("a/one.bin", bytes: 10_000)
    try t.file("a/b/two.bin", bytes: 20_000)
    let size = FileSizer.size(of: t.url.appendingPathComponent("a"))
    #expect(size >= 30_000)
}

@Test func sizeIgnoresSymlinks() throws {
    let t = try TempDir()
    try t.file("big/huge.bin", bytes: 500_000)
    let scanned = try t.dir("scanned")
    try t.file("scanned/small.bin", bytes: 1_000)
    try FileManager.default.createSymbolicLink(
        at: scanned.appendingPathComponent("link"),
        withDestinationURL: t.url.appendingPathComponent("big"))
    let size = FileSizer.size(of: scanned)
    #expect(size < 100_000)
}

@Test func sizeOfUnreadableIsZero() throws {
    let t = try TempDir()
    try t.file("locked/secret.bin", bytes: 10_000)
    let locked = t.url.appendingPathComponent("locked")
    try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: locked.path)
    // Must not crash; unreadable contents are skipped.
    let size = FileSizer.size(of: locked)
    #expect(size < 10_000)
}

// MARK: - SafetyGuard

@Test func refusesSystemPaths() {
    let home = URL(fileURLWithPath: "/Users/tester")
    for p in ["/System/Library/Caches", "/usr/local/bin/x", "/bin/ls", "/sbin/x", "/private/var/db/x", "/", "/Users"] {
        #expect(!SafetyGuard.isRemovable(URL(fileURLWithPath: p), home: home), "\(p) should be refused")
    }
}

@Test func refusesTopLevelHomeFolders() {
    let home = URL(fileURLWithPath: "/Users/tester")
    for p in ["/Users/tester", "/Users/tester/Library", "/Users/tester/Documents", "/Users/tester/Library/Caches",
              "/Users/tester/Library/Application Support", "/Users/tester/Desktop"] {
        #expect(!SafetyGuard.isRemovable(URL(fileURLWithPath: p), home: home), "\(p) should be refused")
    }
}

@Test func allowsCacheSubfolder() {
    let home = URL(fileURLWithPath: "/Users/tester")
    #expect(SafetyGuard.isRemovable(URL(fileURLWithPath: "/Users/tester/Library/Caches/com.foo.bar"), home: home))
    #expect(SafetyGuard.isRemovable(URL(fileURLWithPath: "/Users/tester/Downloads/old.dmg"), home: home))
    #expect(SafetyGuard.isRemovable(URL(fileURLWithPath: "/Applications/Foo.app"), home: home))
    #expect(!SafetyGuard.isRemovable(URL(fileURLWithPath: "/Applications/Safari.app"), home: home))
    #expect(!SafetyGuard.isRemovable(URL(fileURLWithPath: "/Users/tester/../tester/Library"), home: home))
}

// MARK: - Formatting

@Test func formatsBytes() {
    #expect(formatBytes(0) == "Zero KB" || formatBytes(0) == "0 bytes" || formatBytes(0).contains("0"))
    #expect(formatBytes(1_500_000_000).contains("GB"))
}

@Test func sizeStopsAtDeadline() throws {
    let t = try TempDir()
    for i in 0..<600 { try t.file("many/f\(i)", bytes: 5_000) }
    let full = FileSizer.size(of: t.url.appendingPathComponent("many"))
    let cut = FileSizer.size(of: t.url.appendingPathComponent("many"), deadline: .distantPast)
    #expect(cut < full)
}

@Test func childrenSkipsItemsPastTimeout() throws {
    let t = try TempDir()
    try t.file("a/x", bytes: 5_000)
    try t.file("b/y", bytes: 5_000)
    #expect(FileSizer.children(of: t.url).count == 2)
    // A zero budget must return promptly rather than hang.
    let start = Date()
    _ = FileSizer.children(of: t.url, timeout: 0)
    #expect(Date().timeIntervalSince(start) < 2)
}
