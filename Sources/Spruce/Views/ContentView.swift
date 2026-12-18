import SpruceCore
import SwiftUI

struct ContentView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state
        NavigationSplitView {
            List(selection: $state.module) {
                ForEach(Module.sections, id: \.self) { section in
                    let modules = Module.allCases.filter { $0.section == section }
                    if section.isEmpty {
                        ForEach(modules) { row($0) }
                    } else {
                        Section(section) { ForEach(modules) { row($0) } }
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
            .safeAreaInset(edge: .bottom) { SidebarStats().padding(10) }
        } detail: {
            ZStack {
                ModuleBackground(module: state.module)
                detail(for: state.module)
                    .id(state.module)
                    .transition(.opacity)
            }
            .animation(.easeInOut(duration: 0.2), value: state.module)
            .preferredColorScheme(.dark)
            .safeAreaInset(edge: .top, spacing: 0) {
                if let home = TestMode.home, !TestMode.hidesBanner {
                    Label("TEST MODE: working only on \(home.path)", systemImage: "testtube.2")
                        .font(.callout.bold())
                        .frame(maxWidth: .infinity)
                        .padding(8)
                        .background(.orange.opacity(0.85))
                }
            }
        }
        .preferredColorScheme(.dark)
        .task { await state.stats.start() }
    }

    private func row(_ m: Module) -> some View {
        Label {
            Text(m.title)
        } icon: {
            Image(systemName: m.icon)
                .foregroundStyle(LinearGradient(colors: m.colors, startPoint: .top, endPoint: .bottom))
        }
        .tag(m)
    }

    @ViewBuilder
    private func detail(for m: Module) -> some View {
        switch m {
        case .dashboard: DashboardView()
        case .smartCare: SmartCareView()
        case .systemJunk:
            ReviewModuleView(module: m, model: state.junk, actionTitle: "Clean",
                             banners: state.hasFullDiskAccess ? [] : [.fullDiskAccess])
        case .trash:
            ReviewModuleView(module: m, model: state.trash, actionTitle: "Empty",
                             banners: state.hasFullDiskAccess ? [] : [.fullDiskAccess],
                             confirm: "Empty the Trash? Items will be deleted permanently and can't be recovered.",
                             doneVerb: "deleted permanently")
        case .privacy:
            ReviewModuleView(module: m, model: state.privacy, actionTitle: "Remove",
                             banners: [.quitBrowsers] + (state.hasFullDiskAccess ? [] : [.fullDiskAccess]),
                             confirm: "Quit your browsers first. Remove the selected browsing data?")
        case .protection: ProtectionView()
        case .performance: PerformanceView()
        case .monitor: MonitorView()
        case .uninstaller: UninstallerView()
        case .largeFiles:
            ReviewModuleView(module: m, model: state.largeFiles, actionTitle: "Remove",
                             heroNote: "Nothing is pre-selected: tick only what you're sure you don't need.")
        case .duplicates:
            ReviewModuleView(module: m, model: state.duplicates, actionTitle: "Remove",
                             heroNote: "Checks Desktop, Documents, Downloads, Pictures, Movies and Music for files over 100 KB. The newest copy is never pre-selected, and Spruce always keeps at least one copy of each file.")
        case .spaceLens: SpaceLensView()
        }
    }
}

struct SidebarStats: View {
    @Environment(AppState.self) private var state
    var body: some View {
        let s = state.stats.snapshot
        VStack(alignment: .leading, spacing: 6) {
            MiniBar(label: "Disk", value: s.diskUsedFraction, text: "\(formatBytes(s.diskFree)) free")
            MiniBar(label: "Memory", value: s.memoryPressure, text: "\(formatMemory(s.memoryUsed)) of \(formatMemory(s.memoryTotal))")
        }
        .font(.caption)
    }
}

struct MiniBar: View {
    let label: String
    let value: Double
    let text: String
    /// For battery: a full bar is good, so it is tinted red only when low.
    var highIsGood = false
    private var alarming: Bool { highIsGood ? value < 0.15 : value > 0.85 }
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack { Text(label).foregroundStyle(.secondary); Spacer(minLength: 6); Text(text).layoutPriority(1) }
                .lineLimit(1)
            ProgressView(value: min(max(value, 0), 1)).tint(alarming ? .red : .accentColor)
        }
    }
}
