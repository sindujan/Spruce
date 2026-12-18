import Foundation
import Observation
import SpruceCore

/// Shared scan → review → clean flow used by every list-based module.
@MainActor @Observable
final class ReviewModel {
    enum Phase: Equatable { case idle, scanning, ready, cleaning, done }

    var phase: Phase = .idle
    var groups: [CleanGroup] = []
    var selection: Set<URL> = []
    var expanded: Set<String> = []
    var lastResult: Trasher.Result?
    var lastScan: Date?
    /// Called after a clean that removed at least one item (the dashboard's history records it).
    var onCleaned: ((Trasher.Result) -> Void)?

    private let scanner: @Sendable () -> [CleanGroup]
    private let cleaner: @Sendable ([CleanItem]) -> Trasher.Result
    /// Reshapes the groups left after a clean (e.g. duplicates drops groups with a single copy left).
    private let afterClean: ([CleanGroup]) -> [CleanGroup]
    /// Duplicates: every group must keep one copy, so it can never be selected whole (see `KeepOneCopy`).
    let keepOnePerGroup: Bool

    init(scanner: @escaping @Sendable () -> [CleanGroup],
         cleaner: @escaping @Sendable ([CleanItem]) -> Trasher.Result = { Trasher.moveToTrash($0) },
         afterClean: @escaping ([CleanGroup]) -> [CleanGroup] = { $0 },
         keepOnePerGroup: Bool = false) {
        self.scanner = scanner
        self.cleaner = cleaner
        self.afterClean = afterClean
        self.keepOnePerGroup = keepOnePerGroup
    }

    var isBusy: Bool { phase == .scanning || phase == .cleaning }

    var allItems: [CleanItem] { groups.flatMap(\.items) }
    var totalSize: Int64 { groups.reduce(0) { $0 + $1.totalSize } }
    var selectedItems: [CleanItem] { allItems.filter { selection.contains($0.url) } }
    var selectedSize: Int64 { selectedItems.reduce(0) { $0 + $1.size } }

    func scan() async {
        guard !isBusy else { return }
        phase = .scanning
        lastResult = nil
        let seenBefore = Set(allItems.map(\.url))
        let previousSelection = selection
        let scanner = self.scanner
        let found = await Task.detached(priority: .userInitiated) { scanner() }.value
        groups = found.filter { !$0.items.isEmpty }
        // Keep the user's choices for items they've already reviewed; pre-select only new, recommended items.
        selection = Set(groups.flatMap(\.items).filter { seenBefore.contains($0.url) ? previousSelection.contains($0.url) : $0.recommended }.map(\.url))
        // A rescan must never show a duplicates group as wholly selected: what's ticked is what will go.
        if keepOnePerGroup { selection = KeepOneCopy.enforce(selection, in: groups) }
        lastScan = Date()
        phase = .ready
    }

    func clean() async {
        if keepOnePerGroup { selection = KeepOneCopy.enforce(selection, in: groups) }
        let items = selectedItems
        guard !items.isEmpty, !isBusy else { return }
        phase = .cleaning
        let cleaner = self.cleaner
        let result = await Task.detached(priority: .userInitiated) { cleaner(items) }.value
        let removed = Set(result.removed)
        groups = afterClean(groups.compactMap { g in
            let left = g.items.filter { !removed.contains($0.url) }
            return left.isEmpty ? nil : CleanGroup(id: g.id, title: g.title, subtitle: g.subtitle, icon: g.icon, items: left)
        })
        selection.formIntersection(Set(allItems.map(\.url)))
        // After regrouping, the copy each group now keeps must not stay ticked (e.g. after a failed removal).
        if keepOnePerGroup { for g in groups { if let k = KeepOneCopy.keeper(of: g) { selection.remove(k) } } }
        lastResult = result
        if !result.removed.isEmpty { onCleaned?(result) }
        phase = .done
    }

    func reset() { phase = .idle; groups = []; selection = []; lastResult = nil }

    // MARK: Selection helpers

    func toggle(_ item: CleanItem) {
        if selection.contains(item.url) { selection.remove(item.url); return }
        // Never let a duplicates group become fully selected: the last copy stays.
        if keepOnePerGroup, let g = groups.first(where: { $0.items.contains { $0.url == item.url } }),
           g.items.allSatisfy({ $0.url == item.url || selection.contains($0.url) }) { return }
        selection.insert(item.url)
    }

    /// Whether ticking this item is allowed (false for the last unticked copy in a duplicates group).
    func canSelect(_ item: CleanItem) -> Bool {
        guard keepOnePerGroup, !selection.contains(item.url),
              let g = groups.first(where: { $0.items.contains { $0.url == item.url } }) else { return true }
        return !g.items.allSatisfy { $0.url == item.url || selection.contains($0.url) }
    }

    func state(of group: CleanGroup) -> Checkbox.State {
        let n = group.items.filter { selection.contains($0.url) }.count
        return n == 0 ? .off : n == group.items.count ? .on : .mixed
    }

    func toggle(_ group: CleanGroup) {
        let urls = group.items.map(\.url)
        if keepOnePerGroup {
            // Toggle every copy except the one the group keeps.
            let removable = urls.filter { $0 != KeepOneCopy.keeper(of: group) }
            if removable.allSatisfy(selection.contains) { selection.subtract(urls) } else {
                selection.subtract(urls)
                selection.formUnion(removable)
            }
            return
        }
        if state(of: group) == .on { selection.subtract(urls) } else { selection.formUnion(urls) }
    }

    func selectedSize(in group: CleanGroup) -> Int64 {
        group.items.filter { selection.contains($0.url) }.reduce(0) { $0 + $1.size }
    }
}
