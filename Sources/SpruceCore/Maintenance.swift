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
            .init(id: "ram", title: "Free Up RAM", summary: "Purges inactive memory and disk caches. Rarely needed; things may be slower for a moment afterwards.",
                  icon: "memorychip", command: "/usr/sbin/purge", needsAdmin: true),
            .init(id: "dns", title: "Flush DNS Cache", summary: "Can help when sites won't load after network changes.",
                  icon: "network", command: "dscacheutil -flushcache; killall -HUP mDNSResponder", needsAdmin: true),
            .init(id: "spotlight", title: "Reindex Spotlight", summary: "Rebuilds the search index when results are wrong or missing. Takes a while.",
                  icon: "magnifyingglass", command: "mdutil -E /", needsAdmin: true),
            .init(id: "launchservices", title: "Rebuild Launch Services",
                  summary: "Can help with duplicate apps in \"Open With\" or wrong default apps.", icon: "square.stack.3d.up",
                  command: "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -kill -r -domain local -domain system -domain user",
                  needsAdmin: false),
            .init(id: "fonts", title: "Clear Font Caches", summary: "Can help with garbled or missing fonts.",
                  icon: "textformat", command: "atsutil databases -removeUser", needsAdmin: false),
            .init(id: "snapshots", title: "Thin Time Machine Snapshots",
                  summary: "Permanently deletes local Time Machine snapshots on this Mac to free space. Backups on your backup disk aren't touched.", icon: "clock.arrow.2.circlepath",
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
