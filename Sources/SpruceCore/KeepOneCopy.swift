import Foundation

/// Duplicates must always leave one copy of every file in place, whatever the user ticks.
public enum KeepOneCopy {
    /// The copy a group keeps: its first item not recommended for removal (the newest copy), else its first item.
    public static func keeper(of group: CleanGroup) -> URL? {
        (group.items.first { !$0.recommended } ?? group.items.first)?.url
    }

    /// `selection` with each group's keeper taken out wherever every copy in that group is selected.
    public static func enforce(_ selection: Set<URL>, in groups: [CleanGroup]) -> Set<URL> {
        var result = selection
        for g in groups where !g.items.isEmpty && g.items.allSatisfy({ result.contains($0.url) }) {
            if let k = keeper(of: g) { result.remove(k) }
        }
        return result
    }
}
