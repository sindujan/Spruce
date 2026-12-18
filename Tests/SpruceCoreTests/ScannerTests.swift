import Foundation
import Testing
@testable import SpruceCore

@Test func junkFindsCacheChildren() throws {
    let t = try TempDir()
    try t.file("Library/Caches/com.example.app/blob.bin", bytes: 50_000)
    try t.file("Library/Logs/old.log", bytes: 8_000)
    let groups = JunkScanner(home: t.url).scan()
    let cache = try #require(groups.first { $0.id == "userCache" })
    #expect(cache.items.map(\.name) == ["com.example.app"])
    #expect(groups.first { $0.id == "userLogs" }?.items.count == 1)
}

@Test func hugeCachesAreNotPreselected() {
    let big = CleanItem(url: URL(fileURLWithPath: "/tmp/x"), size: 25_000_000_000)
    let small = CleanItem(url: URL(fileURLWithPath: "/tmp/y"), size: 5_000_000)
    #expect(JunkScanner.holdBackHuge(big).recommended == false)
    #expect(JunkScanner.holdBackHuge(small).recommended == true)
}

@Test func findsDuplicates() throws {
    let t = try TempDir()
    try t.file("a/photo.jpg", bytes: 200_000, fill: 7)
    try t.file("b/photo copy.jpg", bytes: 200_000, fill: 7)
    try t.file("c/different.jpg", bytes: 200_000, fill: 8)
    let groups = DuplicateFinder.find(in: [t.url])
    #expect(groups.count == 1)
    #expect(groups.first?.count == 2)
}

@Test func ignoresEmptyFiles() throws {
    let t = try TempDir()
    try t.file("a/empty1", bytes: 0)
    try t.file("b/empty2", bytes: 0)
    #expect(DuplicateFinder.find(in: [t.url]).isEmpty)
}

@Test func largeFileThreshold() throws {
    let t = try TempDir()
    try t.file("Movies/big.mov", bytes: 3_000_000)
    try t.file("Movies/small.mov", bytes: 100_000)
    let found = LargeFileScanner.scan(root: t.url, minSize: 1_000_000)
    #expect(found.map(\.name) == ["big.mov"])
}

@Test func spaceLensSortsBySize() throws {
    let t = try TempDir()
    try t.file("small/a", bytes: 10_000)
    try t.file("large/b", bytes: 400_000)
    let kids = SpaceLens.children(of: t.url)
    #expect(kids.first?.name == "large")
}

@Test func findsLeftoversByBundleID() throws {
    let t = try TempDir()
    try t.file("Library/Application Support/Fancy Editor/state.db", bytes: 5_000)
    try t.file("Library/Caches/com.fancy.editor/c.bin", bytes: 5_000)
    try t.file("Library/Preferences/com.fancy.editor.plist", bytes: 1_000)
    try t.file("Library/Preferences/com.fancy.editorhelper.other.plist", bytes: 1_000)
    let app = InstalledApp(url: URL(fileURLWithPath: "/Applications/Fancy Editor.app"), name: "Fancy Editor",
                           bundleID: "com.fancy.editor", size: 0)
    let names = Set(AppUninstaller(home: t.url).leftovers(for: app).map(\.name))
    #expect(names == ["Fancy Editor", "com.fancy.editor", "com.fancy.editor.plist"])
}

@Test func shortNameMatchesOnlyExactly() {
    #expect(AppUninstaller.matches(entry: "Go", name: "Go", bundleID: "org.golang.go"))
    #expect(!AppUninstaller.matches(entry: "Google", name: "Go", bundleID: "org.golang.go"))
    #expect(!AppUninstaller.matches(entry: "GoodNotes", name: "Go", bundleID: "org.golang.go"))
    #expect(AppUninstaller.matches(entry: "org.golang.go.plist", name: "Go", bundleID: "org.golang.go"))
}

@Test func flagsTempFolderBinary() {
    let reasons = LaunchItemScanner.suspicionReasons(
        programPath: "/private/tmp/.hidden/updater", signature: .unsigned, label: "com.random.agent", programExists: true)
    #expect(reasons.count >= 2)
    let clean = LaunchItemScanner.suspicionReasons(
        programPath: "/Applications/Foo.app/Contents/MacOS/Foo", signature: .valid(team: "ABCDE12345"),
        label: "com.foo.helper", programExists: true)
    #expect(clean.isEmpty)
}

@Test func resolvesBareCommandNames() {
    #expect(LaunchItemScanner.resolve("open") == "/usr/bin/open")
    #expect(LaunchItemScanner.resolve("/Applications/X.app/Contents/MacOS/X") == "/Applications/X.app/Contents/MacOS/X")
    #expect(LaunchItemScanner.resolve(nil) == nil)
}
