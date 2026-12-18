import SpruceCore
import SwiftUI

struct UninstallerView: View {
    @Environment(AppState.self) private var state
    @State private var tab = 0

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $tab) {
                Text("Applications").tag(0)
                Text("Leftovers").tag(1)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 280)
            .padding(.top, 14)
            if tab == 0 { AppsPane() } else {
                ReviewModuleView(module: .uninstaller, model: state.leftovers, actionTitle: "Remove",
                                 heroNote: "Finds support files left behind by apps you already deleted. Nothing is pre-selected.")
            }
        }
    }
}

private struct AppsPane: View {
    @Environment(AppState.self) private var state
    @State private var confirm = false

    var body: some View {
        @Bindable var model = state.apps
        Group {
            switch model.phase {
            case .idle, .scanning, .cleaning:
                ScanningView(module: .uninstaller, message: "Finding your apps…")
            case .ready, .done:
                HSplitView {
                    VStack(spacing: 0) {
                        TextField("Search apps", text: $model.search).textFieldStyle(.roundedBorder).padding(10)
                        List(model.filtered, selection: Binding(
                            get: { model.selectedApp?.url },
                            set: { url in if let app = model.apps.first(where: { $0.url == url }) { Task { await model.select(app) } } })
                        ) { app in
                            HStack {
                                Image(nsImage: Finder.icon(app.url)).resizable().frame(width: 28, height: 28)
                                VStack(alignment: .leading) {
                                    Text(app.name).lineLimit(1)
                                    Text(app.version.map { "Version \($0)" } ?? app.bundleID).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(formatBytes(app.size)).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                            }
                            .tag(app.url)
                        }
                        .scrollContentBackground(.hidden)
                    }
                    .frame(minWidth: 280, idealWidth: 320)
                    detail(model)
                        .frame(minWidth: 380, maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .task { if model.phase == .idle { await model.load() } }
    }

    @ViewBuilder
    private func detail(_ model: UninstallerModel) -> some View {
        if let app = model.selectedApp {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 14) {
                    Image(nsImage: Finder.icon(app.url)).resizable().frame(width: 64, height: 64)
                    VStack(alignment: .leading) {
                        Text(app.name).font(.title.bold())
                        Text(app.bundleID).font(.caption).foregroundStyle(.secondary)
                        if model.isRunning(app) { Label("Running: it will be quit first", systemImage: "play.circle").font(.caption).foregroundStyle(.orange) }
                    }
                }
                Text("The app and these related files will be moved to the Trash:").foregroundStyle(.secondary)
                List {
                    row(CleanItem(url: app.url, size: app.size, name: app.name, detail: "Application"), model)
                    ForEach(model.leftovers) { row($0, model) }
                    if model.loadingLeftovers {
                        HStack { ProgressView().controlSize(.small); Text("Looking for related files…").foregroundStyle(.secondary) }
                    }
                }
                .scrollContentBackground(.hidden)
                if let m = model.message { Text(m).font(.callout).foregroundStyle(.secondary) }
                HStack {
                    Spacer()
                    Text(formatBytes(model.removalItems.reduce(0) { $0 + $1.size })).font(.headline)
                    Button("Uninstall") { confirm = true }
                        .buttonStyle(.borderedProminent).tint(Module.uninstaller.accent).controlSize(.large)
                        .disabled(model.removalItems.isEmpty || model.loadingLeftovers || model.phase == .cleaning)
                }
            }
            .padding(20)
            .confirmationDialog("Uninstall \(app.name)? \(model.removalItems.count) items go to the Trash.", isPresented: $confirm) {
                Button("Uninstall", role: .destructive) { Task { await model.uninstall() } }
            }
        } else {
            VStack(spacing: 10) {
                Image(systemName: "square.grid.2x2").font(.system(size: 60)).foregroundStyle(Module.uninstaller.accent)
                Text("Choose an app to see everything it installed.").foregroundStyle(.secondary)
                if let m = model.message { Text(m).font(.callout).foregroundStyle(.secondary).padding(.top) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func row(_ item: CleanItem, _ model: UninstallerModel) -> some View {
        HStack {
            Checkbox(state: model.selection.contains(item.url) ? .on : .off) {
                if model.selection.contains(item.url) { model.selection.remove(item.url) } else { model.selection.insert(item.url) }
            }
            Image(nsImage: Finder.icon(item.url)).resizable().frame(width: 18, height: 18)
            VStack(alignment: .leading) {
                Text(item.name).lineLimit(1)
                if let d = item.detail { Text(d).font(.caption).foregroundStyle(.secondary) }
            }
            Spacer()
            Text(formatBytes(item.size)).monospacedDigit().foregroundStyle(.secondary)
        }
        .contextMenu { Button("Reveal in Finder") { Finder.reveal(item.url) } }
    }
}
