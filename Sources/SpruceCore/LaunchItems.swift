import Foundation
import Security

public enum SignatureStatus: Hashable, Sendable {
    case valid(team: String?)
    case adHoc
    case unsigned
    case invalid
    case missing

    public var label: String {
        switch self {
        case .valid(let team): return team.map { "Signed (\($0))" } ?? "Signed"
        case .adHoc: return "Ad-hoc signed"
        case .unsigned: return "Not signed"
        case .invalid: return "Invalid signature"
        case .missing: return "Program missing"
        }
    }
}

public struct LaunchItem: Identifiable, Hashable, Sendable {
    public enum Scope: String, Sendable { case userAgent = "User Agent", globalAgent = "Global Agent", globalDaemon = "System Daemon" }
    public var id: URL { plist }
    public let plist: URL
    public let label: String
    public let programPath: String?
    public let scope: Scope
    public let signature: SignatureStatus
    public let suspicionReasons: [String]
    public let isDisabled: Bool
    public var canToggle: Bool { scope == .userAgent }
}

/// Lists launch agents/daemons and applies heuristic checks for adware-style persistence.
public struct LaunchItemScanner: Sendable {
    public let home: URL
    public init(home: URL = .userHome) { self.home = home }

    public static let disabledFolderName = "Disabled by Spruce"
    static let adwareHints = ["mughthesec", "genieo", "vsearch", "pirrit", "shlayer", "bundlore", "adload", "crossrider",
                              "mackeeper", "searchmine", "spigot", "installmac", "conduit", "advancedmaccleaner",
                              "chumsearch", "searchbaron", "cleanup.helper", "mmsetup", "safefinder", "weknow"]

    var userAgents: URL { home.appendingPathComponent("Library/LaunchAgents") }
    var disabledFolder: URL { userAgents.appendingPathComponent(Self.disabledFolderName) }

    public func scan() -> [LaunchItem] {
        var items: [LaunchItem] = []
        var sources: [(URL, LaunchItem.Scope, Bool)] = [
            (userAgents, .userAgent, false),
            (disabledFolder, .userAgent, true),
        ]
        if !TestMode.isOn {
            sources += [(URL(fileURLWithPath: "/Library/LaunchAgents"), .globalAgent, false),
                        (URL(fileURLWithPath: "/Library/LaunchDaemons"), .globalDaemon, false)]
        }
        for (dir, scope, disabled) in sources {
            for name in (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? [] where name.hasSuffix(".plist") {
                let url = dir.appendingPathComponent(name)
                guard let dict = NSDictionary(contentsOf: url) as? [String: Any] else { continue }
                let label = dict["Label"] as? String ?? (name as NSString).deletingPathExtension
                let args = (dict["ProgramArguments"] as? [String]) ?? []
                let program = Self.resolve((dict["Program"] as? String) ?? args.first)
                // `open -a /Applications/Foo.app` style agents: the app they launch must exist too.
                let launchedApps = args.dropFirst().filter { $0.hasPrefix("/") && ($0.hasSuffix(".app") || $0.hasSuffix(".app/")) }
                let programExists = program.map { FileManager.default.fileExists(atPath: $0) } ?? false
                let exists = programExists && launchedApps.allSatisfy { FileManager.default.fileExists(atPath: $0) }
                let sig: SignatureStatus = program.flatMap { programExists ? Self.signature(of: $0) : .missing } ?? .missing
                items.append(LaunchItem(plist: url, label: label, programPath: program, scope: scope, signature: sig,
                                        suspicionReasons: Self.suspicionReasons(programPath: program, signature: sig,
                                                                                label: label, programExists: exists),
                                        isDisabled: disabled))
            }
        }
        return items.sorted { ($0.suspicionReasons.count, $1.label) > ($1.suspicionReasons.count, $0.label) }
    }

    /// Turns a bare command name such as `open` into its full path, the way launchd's default PATH would.
    static func resolve(_ program: String?) -> String? {
        guard let program, !program.isEmpty, !program.hasPrefix("/") else { return program }
        for dir in ["/usr/bin", "/bin", "/usr/sbin", "/sbin", "/usr/local/bin", "/opt/homebrew/bin"] {
            let candidate = dir + "/" + program
            if FileManager.default.fileExists(atPath: candidate) { return candidate }
        }
        return program
    }

    /// Heuristics only: this is not signature-based malware detection.
    public static func suspicionReasons(programPath: String?, signature: SignatureStatus, label: String,
                                        programExists: Bool) -> [String] {
        var reasons: [String] = []
        let path = programPath ?? ""
        let isHomebrew = path.hasPrefix("/opt/homebrew/") || path.hasPrefix("/usr/local/")
        let tempRoots = ["/tmp/", "/private/tmp/", "/private/var/folders/", "/var/folders/", "/Users/Shared/"]
        if tempRoots.contains(where: path.hasPrefix) { reasons.append("Runs from a temporary or shared folder") }
        if path.split(separator: "/").dropLast().contains(where: { $0.hasPrefix(".") }) {
            reasons.append("Program is inside a hidden folder")
        }
        if programPath != nil && !programExists { reasons.append("Program file is missing (leftover of a removed app)") }
        switch signature {
        case .unsigned: reasons.append("Program is not code-signed")
        case .invalid: reasons.append("Code signature is broken")
        case .adHoc where !isHomebrew: reasons.append("Program is only ad-hoc signed")
        default: break
        }
        let hay = (label + " " + path).lowercased()
        if adwareHints.contains(where: hay.contains) { reasons.append("Name matches a known adware family") }
        return reasons
    }

    public static func signature(of path: String) -> SignatureStatus {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(URL(fileURLWithPath: path) as CFURL, [], &code) == errSecSuccess, let code
        else { return .unsigned }
        var info: CFDictionary?
        SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info)
        let dict = info as? [String: Any] ?? [:]
        if dict[kSecCodeInfoIdentifier as String] == nil { return .unsigned }
        let flags = (dict[kSecCodeInfoFlags as String] as? UInt32) ?? 0
        if flags & 0x0002 != 0 { return .adHoc } // kSecCodeSignatureAdhoc
        let status = SecStaticCodeCheckValidity(code, [], nil)
        if status != errSecSuccess { return .invalid }
        return .valid(team: dict[kSecCodeInfoTeamIdentifier as String] as? String)
    }

    /// Disables or re-enables a user launch agent by unloading it and moving its plist aside.
    public func setDisabled(_ item: LaunchItem, _ disable: Bool) throws {
        guard item.canToggle else { return }
        let fm = FileManager.default
        let uid = getuid()
        let dest = (disable ? disabledFolder : userAgents).appendingPathComponent(item.plist.lastPathComponent)
        // Check for a name clash before unloading anything, so the agent is never left half-disabled.
        if fm.fileExists(atPath: dest.path) { throw LaunchError("\(dest.lastPathComponent) already exists in \(dest.deletingLastPathComponent().lastPathComponent)") }
        if disable {
            try fm.createDirectory(at: disabledFolder, withIntermediateDirectories: true)
            if !TestMode.isOn { _ = Shell.run("/bin/launchctl", ["bootout", "gui/\(uid)/\(item.label)"]) }
            try fm.moveItem(at: item.plist, to: dest)
        } else {
            try fm.moveItem(at: item.plist, to: dest)
            if !TestMode.isOn { _ = Shell.run("/bin/launchctl", ["bootstrap", "gui/\(uid)", dest.path]) }
        }
    }

    /// Unloads a user agent and moves its plist to the Trash. The agent is unloaded by label first,
    /// so it doesn't keep running from a plist that is already in the Trash.
    public func remove(_ item: LaunchItem) -> Trasher.Result {
        if item.scope == .userAgent && !item.isDisabled && !TestMode.isOn {
            _ = Shell.run("/bin/launchctl", ["bootout", "gui/\(getuid())/\(item.label)"])
        }
        return Trasher.moveToTrash([CleanItem(url: item.plist, size: 0)], home: home)
    }
}

struct LaunchError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}
