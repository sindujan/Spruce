import SpruceCore
import SwiftUI

struct PerformanceView: View {
    @Environment(AppState.self) private var state
    @State private var selectedTasks: Set<String> = ["dns", "ram"]
    @State private var running: String?
    @State private var log: [String] = []
    @State private var confirmRun = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Performance").font(.largeTitle.bold())
                    Text(Module.performance.tagline).foregroundStyle(.secondary)
                }

                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Maintenance Tasks").font(.title3.bold())
                            Spacer()
                            Button {
                                confirmRun = true
                            } label: {
                                if running != nil { ProgressView().controlSize(.small) } else { Text("Run Selected") }
                            }
                            .buttonStyle(.borderedProminent).tint(Module.performance.accent)
                            .disabled(selectedTasks.isEmpty || running != nil || TestMode.isOn)
                            .help(TestMode.isOn ? "Maintenance tasks act on the whole system, so they're off in test mode" : "")
                        }
                        ForEach(Maintenance.tasks) { task in
                            HStack(spacing: 12) {
                                Checkbox(state: selectedTasks.contains(task.id) ? .on : .off) {
                                    if selectedTasks.contains(task.id) { selectedTasks.remove(task.id) } else { selectedTasks.insert(task.id) }
                                }
                                Image(systemName: task.icon).frame(width: 24).foregroundStyle(Module.performance.accent)
                                VStack(alignment: .leading) {
                                    Text(task.title).font(.headline)
                                    Text(task.summary).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if task.needsAdmin { Image(systemName: "lock").foregroundStyle(.secondary).help("Asks for your password") }
                                if running == task.id { ProgressView().controlSize(.small) }
                            }
                        }
                        if !log.isEmpty {
                            Divider()
                            ForEach(log, id: \.self) { Text($0).font(.caption.monospaced()).foregroundStyle(.secondary) }
                        }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("Background & Login Items").font(.title3.bold())
                            Spacer()
                            Button("Login Items Settings…") { Finder.openLoginItemsSettings() }
                            Button { Task { await state.protection.scan() } } label: { Image(systemName: "arrow.clockwise") }
                        }
                        Text("Launch agents start helpers in the background. Disable the ones you don't need (your own agents only; system-wide ones need Settings).")
                            .font(.caption).foregroundStyle(.secondary)
                        if let m = state.protection.message { Text(m).font(.callout).foregroundStyle(.orange) }
                        ForEach(state.protection.items) { item in
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(item.label).lineLimit(1)
                                    Text(item.scope.rawValue).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                if item.canToggle {
                                    Toggle("", isOn: Binding(get: { !item.isDisabled },
                                                             set: { on in Task { await state.protection.setDisabled(item, !on) } }))
                                        .toggleStyle(.switch).labelsHidden()
                                        .disabled(state.protection.busy.contains(item.label))
                                } else {
                                    Button("Reveal") { Finder.reveal(item.plist) }.buttonStyle(.link)
                                }
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .confirmationDialog("Run \(chosenTasks.count) maintenance task\(chosenTasks.count == 1 ? "" : "s")?", isPresented: $confirmRun) {
            Button("Run") { Task { await runSelected() } }
        } message: {
            Text(runWarning)
        }
        .task { if state.protection.phase == .idle { await state.protection.scan() } }
    }

    private var chosenTasks: [MaintenanceTask] { Maintenance.tasks.filter { selectedTasks.contains($0.id) } }

    /// Lists the chosen tasks, and says plainly which ones can't be undone.
    private var runWarning: String {
        var lines = chosenTasks.map { "• \($0.title)" }
        // Every task that changes something for good says so here, before it runs.
        let notes: [(String, String)] = [
            ("snapshots", "Thinning Time Machine snapshots deletes local snapshots permanently. They don't go to the Trash and can't be restored. Backups on your backup disk aren't touched."),
            ("spotlight", "Reindexing Spotlight erases the search index and rebuilds it. Searches are incomplete until it finishes."),
            ("launchservices", "Rebuilding Launch Services resets which apps open which files. You may need to choose some default apps again."),
            ("fonts", "Clearing font caches deletes them. macOS rebuilds them; a restart may be needed."),
            ("periodic", "The maintenance scripts delete old temporary files and rotate old system logs."),
        ]
        let chosenNotes = notes.filter { selectedTasks.contains($0.0) }.map(\.1)
        if !chosenNotes.isEmpty { lines.append("\nThese can't be undone:\n" + chosenNotes.map { "• \($0)" }.joined(separator: "\n")) }
        if chosenTasks.contains(where: \.needsAdmin) { lines.append("\nmacOS will ask for your administrator password.") }
        return lines.joined(separator: "\n")
    }

    private func runSelected() async {
        log = []
        for task in Maintenance.tasks where selectedTasks.contains(task.id) {
            running = task.id
            let out = await Task.detached { task.run() }.value
            log.append(out.ok ? "✓ \(task.title)" : "✗ \(task.title): \(out.text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(160))")
        }
        running = nil
    }
}
