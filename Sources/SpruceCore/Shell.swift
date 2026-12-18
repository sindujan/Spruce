import Foundation

public enum Shell {
    public struct Output: Sendable { public let status: Int32; public let text: String; public var ok: Bool { status == 0 } }

    /// Runs a program synchronously and captures stdout + stderr.
    @discardableResult
    public static func run(_ launchPath: String, _ args: [String]) -> Output {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: launchPath)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        do { try p.run() } catch { return Output(status: -1, text: error.localizedDescription) }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return Output(status: p.terminationStatus, text: String(decoding: data, as: UTF8.self))
    }

    /// Runs a shell command with an administrator password prompt shown by macOS.
    public static func runAsAdmin(_ command: String) -> Output {
        let escaped = command.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return run("/usr/bin/osascript", ["-e", "do shell script \"\(escaped)\" with administrator privileges"])
    }
}
