import AppKit
import Foundation
import Observation
import SpruceCore

@MainActor @Observable
final class AppState {
    var module: Module = .dashboard
    /// Developer flags: `--module=<name>` opens a module, `--scan` starts its (read-only) scan on launch.
    let autoScan = ProcessInfo.processInfo.arguments.contains("--scan")

    init() {
        if let arg = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("--module=") }),
           let m = Module(rawValue: String(arg.dropFirst("--module=".count))) { module = m }

        // Record every confirmed cleanup for the dashboard, then bring the saved checkup's figures up to date.
        // Runs in a Task so the cleaning model has finished (and is no longer busy) before anything rescans.
        let wiring: [(ReviewModel, String, CleanupRecord.Kind)] = [
            (junk, "System Junk", .trashed), (trash, "Trash", .deleted), (privacy, "Privacy", .trashed),
            (largeFiles, "Large Files", .trashed), (duplicates, "Duplicates", .trashed),
            (leftovers, "App Leftovers", .trashed),
        ]
        for (model, area, kind) in wiring {
            model.onCleaned = { [weak self] result in self?.cleaned(area: area, kind: kind, result: result) }
        }
        apps.onCleaned = { [weak self] result in self?.cleaned(area: "Uninstaller", kind: .trashed, result: result) }
        protection.onCleaned = { [weak self] result in self?.cleaned(area: "Malware Check", kind: .trashed, result: result) }
    }

    let activity = ActivityModel()

    private func cleaned(area: String, kind: CleanupRecord.Kind, result: Trasher.Result) {
        activity.record(area: area, kind: kind, result: result)
        // Anything moved to the Trash changes the Trash's size, so list it again before updating the checkup.
        Task { await refreshScanSummary(rescanTrash: kind == .trashed) }
    }

    private var scanModels: [ReviewModel] { [junk, trash, leftovers, largeFiles] }

    /// Checkup's scan: read-only, runs every area's scanner and saves a summary for the dashboard.
    /// If an area is already scanning or cleaning on its own screen, waits for it first, so every figure saved
    /// comes from a scan that actually ran.
    func smartScan() async {
        guard smartCarePhase != .scanning, smartCarePhase != .cleaning else { return }
        smartCarePhase = .scanning
        while scanModels.contains(where: \.isBusy) || protection.phase == .scanning {
            try? await Task.sleep(for: .milliseconds(200))
        }
        async let a: Void = junk.scan()
        async let b: Void = trash.scan()
        async let c: Void = protection.scan()
        async let d: Void = leftovers.scan()
        async let e: Void = largeFiles.scan()
        _ = await (a, b, c, d, e)
        saveScanSummary()
        smartCarePhase = .ready
    }

    /// Saves what the scanned areas hold as a new "last checkup", dated now. Only a full Checkup scan does this.
    private func saveScanSummary() {
        activity.saveScan(ScanSummary(
            junkBytes: junk.totalSize, trashBytes: trash.totalSize, trashItems: trash.allItems.count,
            suspicious: protection.suspicious.count, leftoversBytes: leftovers.totalSize,
            largeFiles: largeFiles.allItems.count, largeFilesBytes: largeFiles.totalSize))
    }

    /// After a cleanup: updates the saved checkup's figures for the areas scanned in this session, keeping the
    /// checkup's date (a cleanup isn't a checkup, so the "older than 14 days" rule still applies).
    func refreshScanSummary(rescanTrash: Bool = false) async {
        guard var s = activity.activity.lastScan else { return }
        if rescanTrash { await trash.scan() }
        if junk.phase != .idle { s.junkBytes = junk.totalSize }
        if trash.phase != .idle { s.trashBytes = trash.totalSize; s.trashItems = trash.allItems.count }
        if protection.phase != .idle { s.suspicious = protection.suspicious.count }
        if leftovers.phase != .idle { s.leftoversBytes = leftovers.totalSize }
        if largeFiles.phase != .idle { s.largeFiles = largeFiles.allItems.count; s.largeFilesBytes = largeFiles.totalSize }
        activity.saveScan(s)
    }

    let junk = ReviewModel(scanner: { JunkScanner().scan().filter { $0.id != "trash" } })
    /// Deletes only the Trash items the user reviewed and left ticked.
    let trash = ReviewModel(scanner: { [JunkScanner().trash()] }, cleaner: { Trasher.deleteFromTrash($0) })
    /// Checkup's state lives here so it survives switching modules.
    var smartCarePhase: ReviewModel.Phase = .idle
    let privacy = ReviewModel(scanner: { PrivacyScanner().scan() })
    let largeFiles = ReviewModel(scanner: { AppState.largeFileGroups() })
    let duplicates = ReviewModel(scanner: { AppState.duplicateGroups() }, afterClean: AppState.regroupDuplicates,
                                 keepOnePerGroup: true)
    let leftovers = ReviewModel(scanner: {
        let u = AppUninstaller()
        let items = u.orphanedLeftovers(installed: u.installedApps())
        return [CleanGroup(id: "orphans", title: "Leftovers of Removed Apps",
                           subtitle: "Support files whose app is no longer installed. Review before removing.",
                           icon: "puzzlepiece.extension", items: items)]
    })

    let protection = ProtectionModel()
    let stats = StatsModel()
    let apps = UninstallerModel()

    var hasFullDiskAccess: Bool {
        let probe = URL.userHome.appendingPathComponent("Library/Safari")
        return (try? FileManager.default.contentsOfDirectory(atPath: probe.path)) != nil
    }

    /// Large files grouped by kind.
    nonisolated static func largeFileGroups() -> [CleanGroup] {
        let files = LargeFileScanner.scan(minSize: 50_000_000)
        let kinds: [(String, String, String, Set<String>)] = [
            ("video", "Movies", "film", ["mov", "mp4", "m4v", "mkv", "avi", "webm"]),
            ("archive", "Archives & Disk Images", "archivebox", ["zip", "dmg", "pkg", "iso", "tar", "gz", "rar", "7z", "xip"]),
            ("audio", "Music & Audio", "music.note", ["mp3", "wav", "aiff", "flac", "m4a", "logicx"]),
            ("image", "Pictures", "photo", ["jpg", "jpeg", "png", "heic", "tiff", "psd", "raw", "dng"]),
            ("doc", "Documents", "doc.richtext", ["pdf", "key", "pages", "numbers", "docx", "pptx", "xlsx"]),
        ]
        var remaining = files
        var groups: [CleanGroup] = []
        for (id, title, icon, exts) in kinds {
            let match = remaining.filter { exts.contains($0.url.pathExtension.lowercased()) }
            remaining.removeAll { exts.contains($0.url.pathExtension.lowercased()) }
            groups.append(CleanGroup(id: id, title: title, subtitle: "Files over 50 MB", icon: icon, items: match))
        }
        groups.append(CleanGroup(id: "other", title: "Other", subtitle: "Files over 50 MB", icon: "doc", items: remaining))
        return groups
    }

    nonisolated static func duplicateGroups() -> [CleanGroup] {
        let home = URL.userHome
        let roots = ["Desktop", "Documents", "Downloads", "Pictures", "Movies", "Music"].map { home.appendingPathComponent($0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        return DuplicateFinder.find(in: roots, minSize: 100_000).prefix(300).enumerated().map { i, items in
            CleanGroup(id: "dup\(i)", title: items[0].name,
                       subtitle: "\(items.count) copies · \(formatBytes(items[0].size)) each", icon: "doc.on.doc", items: items)
        }
    }

    /// After a clean: a group with one copy left is no longer a duplicate, and every remaining group must keep
    /// one copy that isn't pre-selected, so "Select Recommended" can never pick every copy.
    nonisolated static func regroupDuplicates(_ groups: [CleanGroup]) -> [CleanGroup] {
        groups.filter { $0.items.count >= 2 }.map { g in
            var items = g.items
            if items.allSatisfy(\.recommended) {
                let k = items[0]
                items[0] = CleanItem(url: k.url, size: k.size, name: k.name, detail: "Copy to keep", recommended: false)
            }
            return CleanGroup(id: g.id, title: g.title, subtitle: "\(items.count) copies · \(formatBytes(items[0].size)) each",
                              icon: g.icon, items: items)
        }
    }
}

/// The dashboard's memory: last checkup and cleanup history, kept in `activity.json` (sizes and counts only).
@MainActor @Observable
final class ActivityModel {
    private(set) var activity: Activity
    private let url: URL
    /// False when an existing file couldn't be read or moved aside: then this session keeps its history in
    /// memory only, rather than writing over the old file.
    private let canSave: Bool

    init(url: URL = ActivityStore.url()) {
        self.url = url
        let loaded = ActivityStore.load(from: url)
        activity = loaded.activity
        canSave = loaded.safeToSave
    }

    func record(area: String, kind: CleanupRecord.Kind, result: Trasher.Result) {
        guard !result.removed.isEmpty else { return }
        activity.record(CleanupRecord(area: area, kind: kind, items: result.removed.count, bytes: result.freedBytes))
        save()
    }

    func saveScan(_ s: ScanSummary) {
        activity.lastScan = s
        save()
    }

    /// A failed save is ignored: the dashboard still shows the in-memory copy for this session.
    private func save() { if canSave { try? ActivityStore.save(activity, to: url) } }
}

@MainActor @Observable
final class ProtectionModel {
    var phase: ReviewModel.Phase = .idle
    var items: [LaunchItem] = []
    var message: String?
    /// Called after a removal that moved the item's file to the Trash.
    var onCleaned: ((Trasher.Result) -> Void)?
    var suspicious: [LaunchItem] { items.filter { !$0.suspicionReasons.isEmpty } }

    func scan() async {
        phase = .scanning
        items = await Task.detached(priority: .userInitiated) { LaunchItemScanner().scan() }.value
        phase = .ready
    }

    /// Labels with a disable/enable/remove in flight (their buttons are disabled meanwhile).
    var busy: Set<String> = []

    func setDisabled(_ item: LaunchItem, _ disabled: Bool) async {
        guard !busy.contains(item.label) else { return }
        busy.insert(item.label)
        defer { busy.remove(item.label) }
        // launchctl can wait for the job to exit, so keep it off the main thread.
        let error = await Task.detached { () -> String? in
            do { try LaunchItemScanner().setDisabled(item, disabled); return nil } catch { return error.localizedDescription }
        }.value
        message = error.map { "Couldn't \(disabled ? "disable" : "enable") \(item.label): \($0)" }
        await scan()
    }

    func remove(_ item: LaunchItem) async {
        guard !busy.contains(item.label) else { return }
        busy.insert(item.label)
        defer { busy.remove(item.label) }
        let r = await Task.detached { LaunchItemScanner().remove(item) }.value
        message = r.failed.first.map { "Couldn't remove \(item.label): \($0.reason)" }
        await scan()
        if !r.removed.isEmpty { onCleaned?(r) }
    }
}

@MainActor @Observable
final class StatsModel {
    var snapshot = SystemSnapshot()
    var processes: [ProcessUsage] = []
    var cpuHistory: [Double] = []
    private let monitor = SystemMonitor()
    private var running = false

    func start() async {
        guard !running else { return }
        running = true
        defer { running = false }
        while !Task.isCancelled {
            let monitor = self.monitor
            let (snap, procs) = await Task.detached { (monitor.sample(), SystemMonitor.topProcesses(limit: 6)) }.value
            snapshot = snap
            processes = procs
            cpuHistory = Array((cpuHistory + [snap.cpuUsage]).suffix(60))
            try? await Task.sleep(for: .seconds(2))
        }
    }

    func quit(_ p: ProcessUsage) {
        if let app = NSRunningApplication(processIdentifier: p.pid) { app.terminate() }
        else { kill(p.pid, SIGTERM) }
    }
}

@MainActor @Observable
final class UninstallerModel {
    var phase: ReviewModel.Phase = .idle
    var apps: [InstalledApp] = []
    var selectedApp: InstalledApp?
    var leftovers: [CleanItem] = []
    var selection: Set<URL> = []
    var search = ""
    var message: String?
    /// Called after an uninstall that moved anything to the Trash (the app and its files as one result).
    var onCleaned: ((Trasher.Result) -> Void)?

    var filtered: [InstalledApp] {
        search.isEmpty ? apps : apps.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    func load() async {
        phase = .scanning
        apps = await Task.detached(priority: .userInitiated) { AppUninstaller().installedApps() }.value
        phase = .ready
    }

    var loadingLeftovers = false

    func select(_ app: InstalledApp) async {
        guard phase != .cleaning else { return }
        selectedApp = app
        leftovers = []
        selection = []
        loadingLeftovers = true
        let others = apps
        let found = await Task.detached { AppUninstaller().leftovers(for: app, otherApps: others) }.value
        // The user may have picked another app while this one was loading: drop stale results.
        guard selectedApp?.url == app.url else { return }
        leftovers = found
        selection = Set([app.url] + found.filter(\.recommended).map(\.url))
        loadingLeftovers = false
    }

    var removalItems: [CleanItem] {
        guard let app = selectedApp else { return [] }
        return ([CleanItem(url: app.url, size: app.size, name: app.name)] + leftovers).filter { selection.contains($0.url) }
    }

    func isRunning(_ app: InstalledApp) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID).isEmpty
    }

    func uninstall() async {
        // Snapshot exactly what the user confirmed, before anything can change.
        guard let app = selectedApp, phase != .cleaning, !loadingLeftovers else { return }
        let items = removalItems
        guard !items.isEmpty else { return }
        phase = .cleaning
        defer { phase = .ready }
        let removingBundle = items.contains { $0.url == app.url }
        var bundleResult = Trasher.Result()

        if removingBundle {
            // Quit the app, and stop if it won't quit: never trash a running app's live data.
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleID)
            running.forEach { $0.terminate() }
            for _ in 0..<20 where running.contains(where: { !$0.isTerminated }) { try? await Task.sleep(for: .milliseconds(250)) }
            if running.contains(where: { !$0.isTerminated }) {
                message = "\(app.name) didn't quit, so nothing was removed. Quit it and try again."
                return
            }
            // Trash the app first; if that fails, leave its data alone.
            let bundle = items.filter { $0.url == app.url }
            let rb = await Task.detached { Trasher.moveToTrash(bundle) }.value
            if let f = rb.failed.first {
                message = "Couldn't move \(app.name) to the Trash (\(f.reason)). Its support files were left alone."
                return
            }
            bundleResult = rb
        }
        let rest = items.filter { $0.url != app.url }
        let r = await Task.detached { Trasher.moveToTrash(rest) }.value
        var combined = r
        combined.removed += bundleResult.removed
        combined.freedBytes += bundleResult.freedBytes
        if !combined.removed.isEmpty { onCleaned?(combined) }
        let failures = r.failed.isEmpty ? "" :
            " \(r.failed.count) couldn't be removed: \(r.failed.map { $0.url.lastPathComponent }.joined(separator: ", "))."
        message = removingBundle
            ? "\(app.name) and \(r.removed.count) related items moved to Trash.\(failures)"
            : "\(r.removed.count) items of \(app.name) moved to Trash; the app itself was kept.\(failures)"
        if removingBundle { apps.removeAll { $0.url == app.url }; selectedApp = nil; leftovers = []; selection = [] }
        else { phase = .ready; await select(app) }
    }
}
