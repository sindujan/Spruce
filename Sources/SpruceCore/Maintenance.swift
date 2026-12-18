import Foundation

public struct MaintenanceTask: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let summary: String
    public let icon: String
    public let command: String
    public let needsAdmin: Bool

    public func run() -> Shell.Output {
        needsAdmin ? Shell.runAsAdmin(command) : Shell.run("/bin/zsh", ["-c", command])
    }
}

public enum Maintenance {
    public static let tasks: [MaintenanceTask] = {
        var t: [MaintenanceTask] = [
            .init(id: "ram", title: "Free Up RAM", summary: "Clears inactive memory so busy apps get room.",
                  icon: "memorychip", command: "/usr/sbin/purge", needsAdmin: true),
            .init(id: "dns", title: "Flush DNS Cache", summary: "Fixes sites that won't load after network changes.",
                  icon: "network", command: "dscacheutil -flushcache; killall -HUP mDNSResponder", needsAdmin: true),
            .init(id: "spotlight", title: "Reindex Spotlight", summary: "Rebuilds the search index when results are wrong or missing.",
                  icon: "magnifyingglass", command: "mdutil -E /", needsAdmin: true),
            .init(id: "launchservices", title: "Rebuild Launch Services",
                  summary: "Fixes duplicate apps in \"Open With\" and wrong default apps.", icon: "square.stack.3d.up",
                  command: "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -kill -r -domain local -domain system -domain user",
                  needsAdmin: false),
            .init(id: "fonts", title: "Clear Font Caches", summary: "Fixes garbled or missing fonts.",
                  icon: "textformat", command: "atsutil databases -removeUser", needsAdmin: false),
            .init(id: "snapshots", title: "Thin Time Machine Snapshots",
                  summary: "Frees space held by local Time Machine snapshots.", icon: "clock.arrow.2.circlepath",
                  command: "tmutil thinlocalsnapshots / 999999999999 4", needsAdmin: true),
        ]
        if FileManager.default.fileExists(atPath: "/usr/sbin/periodic") {
            t.append(.init(id: "periodic", title: "Run Maintenance Scripts",
                           summary: "Runs the daily, weekly and monthly system housekeeping scripts.", icon: "gearshape.2",
                           command: "/usr/sbin/periodic daily weekly monthly", needsAdmin: true))
        }
        return t
    }()
}
