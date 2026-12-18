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

    init(scanner: @escaping @Sendable () -> [CleanGroup],
         cleaner: @escaping @Sendable ([CleanItem]) -> Trasher.Result = { Trasher.moveToTrash($0) },
         afterClean: @escaping ([CleanGroup]) -> [CleanGroup] = { $0 }) {
        self.scanner = scanner
        self.cleaner = cleaner
        self.afterClean = afterClean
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
        lastScan = Date()
        phase = .ready
    }

    func clean() async {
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
        lastResult = result
        if !result.removed.isEmpty { onCleaned?(result) }
        phase = .done
    }

    func reset() { phase = .idle; groups = []; selection = []; lastResult = nil }

    // MARK: Selection helpers

    func toggle(_ item: CleanItem) {
        if selection.contains(item.url) { selection.remove(item.url) } else { selection.insert(item.url) }
    }

    func state(of group: CleanGroup) -> Checkbox.State {
        let n = group.items.filter { selection.contains($0.url) }.count
        return n == 0 ? .off : n == group.items.count ? .on : .mixed
    }

    func toggle(_ group: CleanGroup) {
        let urls = group.items.map(\.url)
        if state(of: group) == .on { selection.subtract(urls) } else { selection.formUnion(urls) }
    }

    func selectedSize(in group: CleanGroup) -> Int64 {
        group.items.filter { selection.contains($0.url) }.reduce(0) { $0 + $1.size }
    }
}
