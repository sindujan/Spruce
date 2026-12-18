import Foundation

/// Human-readable size, e.g. "1.5 GB".
public func formatBytes(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}

/// Memory size in binary units, so 36 GB of RAM reads "36 GB".
public func formatMemory(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: bytes, countStyle: .memory)
}

/// Relative date text, e.g. "3 months ago".
public func formatRelative(_ date: Date?) -> String {
    guard let date else { return "never" }
    let f = RelativeDateTimeFormatter()
    f.unitsStyle = .full
    return f.localizedString(for: date, relativeTo: Date())
}
