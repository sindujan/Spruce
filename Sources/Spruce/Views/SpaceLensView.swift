import SpruceCore
import SwiftUI

struct SpaceLensView: View {
    @State private var path: [URL] = []
    @State private var items: [CleanItem] = []
    @State private var loading = false
    @State private var started = false
    @State private var trashTarget: CleanItem?
    @State private var message: String?
    @Environment(AppState.self) private var state

    private var current: URL { path.last ?? .userHome }

    var body: some View {
        content.task { if state.autoScan && !started { started = true; await load() } }
    }

    @ViewBuilder private var content: some View {
        if !started {
            HeroView(module: .spaceLens, buttonTitle: "Scan", note: "Starts in your home folder. Click any folder to look inside.") {
                started = true
                Task { await load() }
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button { path.removeLast(); Task { await load() } } label: { Image(systemName: "chevron.left") }
                        .disabled(path.isEmpty)
                    Text(current.path).font(.headline).lineLimit(1).truncationMode(.head)
                    Spacer()
                    Button("Choose Folder…") { choose() }
                    Button("Reveal") { Finder.reveal(current) }
                }
                if let message { Text(message).font(.callout).foregroundStyle(.orange) }
                if loading {
                    ScanningView(module: .spaceLens, message: "Measuring folders…")
                } else {
                    let total = max(items.reduce(0) { $0 + $1.size }, 1)
                    Text("\(formatBytes(total)) in \(items.count) items").foregroundStyle(.secondary)
                    ScrollView {
                        LazyVStack(spacing: 6) {
                            ForEach(items) { item in
                                LensRow(item: item, fraction: Double(item.size) / Double(total)) {
                                    if item.url.hasDirectoryPath || isDirectory(item.url) {
                                        path.append(item.url); Task { await load() }
                                    } else { Finder.reveal(item.url) }
                                }
                                .contextMenu {
                                    Button("Reveal in Finder") { Finder.reveal(item.url) }
                                    Button("Move to Trash…", role: .destructive) { trashTarget = item }
                                        .disabled(!SafetyGuard.isRemovable(item.url))
                                }
                            }
                        }
                    }
                }
            }
            .padding(24)
            .confirmationDialog("Move \(trashTarget?.name ?? "") (\(formatBytes(trashTarget?.size ?? 0))) to the Trash?",
                                isPresented: Binding(get: { trashTarget != nil }, set: { if !$0 { trashTarget = nil } })) {
                Button("Move to Trash", role: .destructive) {
                    if let t = trashTarget {
                        let r = Trasher.moveToTrash([t])
                        message = r.failed.first?.reason
                        items.removeAll { r.removed.contains($0.url) }
                    }
                    trashTarget = nil
                }
            }
        }
    }

    private func isDirectory(_ url: URL) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
            && !["app", "bundle", "photoslibrary"].contains(url.pathExtension)
    }

    private func load() async {
        loading = true
        message = nil
        let folder = current
        items = await Task.detached(priority: .userInitiated) { SpaceLens.children(of: folder) }.value
        loading = false
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        if panel.runModal() == .OK, let url = panel.url { path = [url]; Task { await load() } }
    }
}

private struct LensRow: View {
    let item: CleanItem
    let fraction: Double
    let open: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: open) {
            HStack(spacing: 10) {
                Image(nsImage: Finder.icon(item.url)).resizable().frame(width: 22, height: 22)
                Text(item.name).lineLimit(1).frame(width: 220, alignment: .leading)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.06))
                        Capsule().fill(LinearGradient(colors: Module.spaceLens.colors, startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(4, geo.size.width * fraction))
                    }
                }
                .frame(height: 12)
                Text(formatBytes(item.size)).monospacedDigit().frame(width: 80, alignment: .trailing)
                Text(String(format: "%.1f%%", fraction * 100)).font(.caption).foregroundStyle(.secondary).frame(width: 48, alignment: .trailing)
            }
            .padding(.vertical, 6).padding(.horizontal, 10)
            .background(hover ? .white.opacity(0.06) : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover = $0 }
    }
}
