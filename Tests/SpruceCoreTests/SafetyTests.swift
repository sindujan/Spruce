import Foundation
import Testing
@testable import SpruceCore

// These tests only check decisions; none of them removes anything.

@Test func symlinkedParentCannotReachLibrary() throws {
    let t = try TempDir()
    try t.file("Library/Caches/x/blob", bytes: 10)
    try FileManager.default.createSymbolicLink(at: t.url.appendingPathComponent("lib"),
                                               withDestinationURL: t.url.appendingPathComponent("Library"))
    // ~/lib/Caches is really ~/Library/Caches, which is protected.
    #expect(!SafetyGuard.isRemovable(t.url.appendingPathComponent("lib/Caches"), home: t.url))
    #expect(SafetyGuard.isRemovable(t.url.appendingPathComponent("lib/Caches/x"), home: t.url))
}

@Test func libraryCheckIgnoresCase() throws {
    let t = try TempDir()
    #expect(!SafetyGuard.isRemovable(t.url.appendingPathComponent("library/Caches"), home: t.url))
    #expect(!SafetyGuard.isRemovable(t.url.appendingPathComponent("LIBRARY/Preferences"), home: t.url))
}

@Test func credentialAndAppleDataFoldersAreProtected() throws {
    let t = try TempDir()
    let h = t.url
    #expect(!SafetyGuard.isRemovable(h.appendingPathComponent("Library/Keychains/login.keychain-db"), home: h))
    #expect(!SafetyGuard.isRemovable(h.appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs"), home: h))
    #expect(!SafetyGuard.isRemovable(h.appendingPathComponent("Library/Group Containers/group.com.apple.notes"), home: h))
    #expect(!SafetyGuard.isRemovable(h.appendingPathComponent("Library/Containers/com.apple.mail/Data/Library/Mail"), home: h))
    // …but Apple apps' caches and Mail's downloaded attachments may go.
    #expect(SafetyGuard.isRemovable(h.appendingPathComponent("Library/Containers/com.apple.mail/Data/Library/Mail Downloads/a.pdf"), home: h))
    #expect(SafetyGuard.isRemovable(h.appendingPathComponent("Library/Containers/com.apple.Safari/Data/Library/Caches"), home: h))
}

@Test func siblingAppsDataIsNotMatched() {
    let others: Set<String> = ["com.google.chrome", "com.google.chrome.canary"]
    #expect(AppUninstaller.match(entry: "com.google.Chrome.canary", name: "Google Chrome",
                                 bundleID: "com.google.Chrome", otherIDs: others) == .none)
    #expect(AppUninstaller.match(entry: "com.google.Chrome.helper", name: "Google Chrome",
                                 bundleID: "com.google.Chrome", otherIDs: others) == .bundleID)
    #expect(AppUninstaller.match(entry: "Google Chrome", name: "Google Chrome", bundleID: "com.google.Chrome") == .name)
}

@Test func nameOnlyLeftoversAreNotPreselected() throws {
    let t = try TempDir()
    try t.file("Library/Application Support/Foo/data", bytes: 100)
    try t.file("Library/Preferences/com.example.foo.plist", bytes: 100)
    let app = InstalledApp(url: t.url.appendingPathComponent("Applications/Foo.app"), name: "Foo", bundleID: "com.example.foo", size: 1)
    let items = AppUninstaller(home: t.url).leftovers(for: app)
    #expect(items.first { $0.name == "com.example.foo.plist" }?.recommended == true)
    #expect(items.first { $0.name == "Foo" }?.recommended == false)
}

@Test func trashDeletionRefusesItemsOutsideTrash() throws {
    let t = try TempDir()
    try t.file(".Trash/keep-me", bytes: 10)
    try t.file("Documents/notes.txt", bytes: 10)
    let outside = CleanItem(url: t.url.appendingPathComponent("Documents/notes.txt"), size: 10)
    let r = Trasher.deleteFromTrash([outside], home: t.url)
    #expect(r.removed.isEmpty && r.failed.count == 1)
    #expect(FileManager.default.fileExists(atPath: outside.url.path))
    #expect(FileManager.default.fileExists(atPath: t.url.appendingPathComponent(".Trash/keep-me").path))
}

@Test func onlyRecentListsArePrivacyItems() throws {
    let t = try TempDir()
    let dir = "Library/Application Support/com.apple.sharedfilelist/"
    try t.file(dir + "com.apple.LSSharedFileList.RecentDocuments.sfl3", bytes: 10)
    try t.file(dir + "com.apple.LSSharedFileList.FavoriteItems.sfl3", bytes: 10)
    let recents = try #require(PrivacyScanner(home: t.url).scan().first { $0.id == "recents" })
    #expect(recents.items.map(\.name) == ["com.apple.LSSharedFileList.RecentDocuments.sfl3"])
}
