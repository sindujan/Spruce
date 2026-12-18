import Foundation

/// A single file or folder the user can choose to remove.
public struct CleanItem: Identifiable, Hashable, Sendable {
    public var id: URL { url }
    public let url: URL
    public let size: Int64
    public let name: String
    /// Secondary text, e.g. "Last opened 3 months ago".
    public let detail: String?
    /// Whether the item should be pre-selected in review lists.
    public let recommended: Bool

    public init(url: URL, size: Int64, name: String? = nil, detail: String? = nil, recommended: Bool = true) {
        self.url = url
        self.size = size
        self.name = name ?? url.lastPathComponent
        self.detail = detail
        self.recommended = recommended
    }
}

/// A named category of items (e.g. "User Cache Files").
public struct CleanGroup: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let subtitle: String
    /// SF Symbol name.
    public let icon: String
    public let items: [CleanItem]
    public var totalSize: Int64 { items.reduce(0) { $0 + $1.size } }

    public init(id: String, title: String, subtitle: String, icon: String, items: [CleanItem]) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.icon = icon
        self.items = items.sorted { $0.size > $1.size }
    }
}

/// Test mode: `--home=<folder>` makes Spruce treat that folder as the home folder, so cleanup flows can be
/// exercised on throwaway files. System-wide items and real apps are left out while it is on.
public enum TestMode {
    public static let home: URL? = ProcessInfo.processInfo.arguments
        .first { $0.hasPrefix("--home=") }
        .map { URL(fileURLWithPath: String($0.dropFirst("--home=".count))).resolvingSymlinksInPath() }
    public static var isOn: Bool { home != nil }
    /// `--screenshot` hides the test-mode banner, for README screenshots of a demo home. It has an effect only
    /// together with `--home=`, so Spruce stays confined to that folder either way.
    public static var hidesBanner: Bool { isOn && ProcessInfo.processInfo.arguments.contains("--screenshot") }
}

public extension URL {
    /// The current user's home folder (or the test-mode folder).
    static var userHome: URL { TestMode.home ?? FileManager.default.homeDirectoryForCurrentUser }
}
