import SpruceCore
import SwiftUI

enum Banner { case fullDiskAccess, quitBrowsers }

/// Hero → scanning → checklist → result, shared by list-style modules.
struct ReviewModuleView: View {
    let module: Module
    let model: ReviewModel
    var actionTitle = "Clean"
    var banners: [Banner] = []
    var confirm: String?
    var heroNote: String?
    var doneVerb = "moved to Trash"
    @State private var confirming = false
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(spacing: 0) {
            ForEach(banners, id: \.self) { BannerView(kind: $0) }
            switch model.phase {
            case .idle:
                HeroView(module: module, note: heroNote) { Task { await model.scan() } }
            case .scanning:
                ScanningView(module: module)
            case .cleaning:
                ScanningView(module: module, message: "Cleaning…", cleaning: true)
            case .ready, .done:
                results
            }
        }
        .task { if state.autoScan && model.phase == .idle { await model.scan() } }
    }

    private var results: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(module.title).font(.largeTitle.bold())
                    Text(model.groups.isEmpty ? "Nothing to clean here. Nice." :
                            "Found \(formatBytes(model.totalSize)) in \(model.allItems.count) items")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { Task { await model.scan() } } label: { Label("Rescan", systemImage: "arrow.clockwise") }
            }
            .padding([.horizontal, .top], 24)
            .padding(.bottom, 12)

            if let r = model.lastResult { ResultBanner(result: r, verb: doneVerb) }

            ReviewList(model: model)

            HStack {
                Button("Select Recommended") {
                    model.selection = Set(model.allItems.filter(\.recommended).map(\.url))
                }
                Button("Deselect All") { model.selection = [] }
                Spacer()
                Text("\(formatBytes(model.selectedSize)) selected").font(.headline)
                Button {
                    confirming = true
                } label: {
                    Text(actionTitle).frame(minWidth: 90)
                }
                .buttonStyle(.borderedProminent)
                .tint(module.accent)
                .controlSize(.large)
                .disabled(model.selection.isEmpty)
            }
            .padding(16)
            .background(.ultraThinMaterial)
        }
        .confirmationDialog(confirm ?? "Move \(model.selectedItems.count) items (\(formatBytes(model.selectedSize))) to the Trash?",
                            isPresented: $confirming) {
            Button(actionTitle, role: .destructive) { Task { await model.clean() } }
        } message: {
            Text(confirm == nil ? "You can restore them from the Trash until you empty it." : "")
        }
    }
}

struct ReviewList: View {
    let model: ReviewModel

    var body: some View {
        List {
            ForEach(model.groups) { group in
                DisclosureGroup(isExpanded: Binding(
                    get: { model.expanded.contains(group.id) || model.groups.count == 1 },
                    set: { if $0 { model.expanded.insert(group.id) } else { model.expanded.remove(group.id) } })
                ) {
                    ForEach(group.items) { item in ItemRow(item: item, model: model) }
                } label: {
                    HStack(spacing: 10) {
                        Checkbox(state: model.state(of: group)) { model.toggle(group) }
                        Image(systemName: group.icon).frame(width: 22).foregroundStyle(.secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.title).font(.headline)
                            Text(group.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Text(formatBytes(model.selectedSize(in: group)))
                            .monospacedDigit().foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .listStyle(.inset)
    }
}

struct ItemRow: View {
    let item: CleanItem
    let model: ReviewModel
    var body: some View {
        HStack(spacing: 10) {
            Checkbox(state: model.selection.contains(item.url) ? .on : .off) { model.toggle(item) }
                .disabled(!model.canSelect(item))
                .help(model.canSelect(item) ? "" : "Spruce always keeps one copy of each file")
            Image(nsImage: Finder.icon(item.url)).resizable().frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.name).lineLimit(1).truncationMode(.middle)
                if let d = item.detail { Text(d).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
            }
            Spacer()
            Text(formatBytes(item.size)).monospacedDigit().foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button("Reveal in Finder") { Finder.reveal(item.url) }
        }
        .help(item.url.path)
    }
}

struct ResultBanner: View {
    let result: Trasher.Result
    var verb = "moved to Trash"
    @State private var showFailures = false
    var body: some View {
        HStack {
            Image(systemName: result.failed.isEmpty ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(result.failed.isEmpty ? .green : .yellow)
            Text("\(formatBytes(result.freedBytes)) \(verb).")
            if !result.failed.isEmpty {
                Button("\(result.failed.count) items skipped") { showFailures.toggle() }
                    .buttonStyle(.link)
                    .popover(isPresented: $showFailures) {
                        List(result.failed, id: \.url) { f in
                            VStack(alignment: .leading) {
                                Text(f.url.lastPathComponent).bold()
                                Text(f.reason).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .frame(width: 420, height: 260)
                    }
            }
            Spacer()
        }
        .padding(10)
        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 24)
    }
}

struct BannerView: View {
    let kind: Banner
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: kind == .fullDiskAccess ? "lock.shield" : "exclamationmark.circle")
            switch kind {
            case .fullDiskAccess:
                Text("Without Full Disk Access, the Trash, Mail downloads, Safari data and recent-items lists look empty to Spruce.")
                Spacer()
                Button("Open Settings") { Finder.openFullDiskAccessSettings() }
            case .quitBrowsers:
                Text("Quit your browsers before removing their data.")
                Spacer()
            }
        }
        .font(.callout)
        .padding(10)
        .background(.yellow.opacity(0.12))
    }
}
