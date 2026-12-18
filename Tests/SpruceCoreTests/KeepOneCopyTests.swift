import Foundation
import Testing
@testable import SpruceCore

private func dupes(_ names: [String], keepFirst: Bool = true) -> CleanGroup {
    let items = names.enumerated().map { i, n in
        CleanItem(url: URL(fileURLWithPath: "/Users/tester/\(n)"), size: 1_000, recommended: keepFirst ? i != 0 : true)
    }
    return CleanGroup(id: names[0], title: names[0], subtitle: "", icon: "doc", items: items)
}

@Test func fullySelectedGroupKeepsNewestCopy() {
    let g = dupes(["new.jpg", "old1.jpg", "old2.jpg"])
    let all = Set(g.items.map(\.url))
    let kept = KeepOneCopy.enforce(all, in: [g])
    #expect(kept.count == 2)
    #expect(!kept.contains(g.items[0].url))   // the newest copy stays
}

@Test func partlySelectedGroupIsUnchanged() {
    let g = dupes(["new.jpg", "old.jpg"])
    let one: Set<URL> = [g.items[1].url]
    #expect(KeepOneCopy.enforce(one, in: [g]) == one)
}

@Test func groupWithEveryCopyRecommendedStillKeepsOne() {
    let g = dupes(["a.jpg", "b.jpg"], keepFirst: false)
    let kept = KeepOneCopy.enforce(Set(g.items.map(\.url)), in: [g])
    #expect(kept.count == 1)
    #expect(KeepOneCopy.keeper(of: g) == g.items[0].url)
}

@Test func lastRemainingCopyIsNeverSelected() {
    let g = dupes(["only.jpg"])
    #expect(KeepOneCopy.enforce([g.items[0].url], in: [g]).isEmpty)
}

@Test func firefoxAutofillIsNotPreselected() throws {
    let t = try TempDir()
    try t.file("Library/Application Support/Firefox/Profiles/abc.default/formhistory.sqlite", bytes: 2_000)
    let firefox = try #require(PrivacyScanner(home: t.url).scan().first { $0.id == "firefox" })
    let form = try #require(firefox.items.first { $0.url.lastPathComponent == "formhistory.sqlite" })
    #expect(!form.recommended)
}
