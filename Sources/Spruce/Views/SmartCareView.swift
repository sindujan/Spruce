import SpruceCore
import SwiftUI

struct SmartCareView: View {
    @Environment(AppState.self) private var state
    @State private var emptyTrashConfirm = false
    @State private var runConfirm = false
    /// The Trash items listed when the user asked to empty it: exactly these are deleted.
    @State private var trashToDelete: [CleanItem] = []
    @State private var trashResult: Trasher.Result?

    private var phase: ReviewModel.Phase {
        get { state.smartCarePhase }
        nonmutating set { state.smartCarePhase = newValue }
    }
    private var busy: Bool { phase == .scanning || phase == .cleaning }

    var body: some View {
        VStack(spacing: 0) {
            if !state.hasFullDiskAccess { BannerView(kind: .fullDiskAccess) }
            content
        }
        .task { if state.autoScan && phase == .idle { await scanAll() } }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .idle:
            HeroView(module: .smartCare) { Task { await scanAll() } }
        case .scanning:
            ScanningView(module: .smartCare, message: "Looking for junk, suspicious startup items and clutter…")
        case .cleaning:
            ScanningView(module: .smartCare, message: "Cleaning…", cleaning: true)
        case .ready, .done:
            summary
        }
    }

    private func scanAll() async {
        guard !busy else { return }
        trashResult = nil
        await state.smartScan()
    }

    private var headline: (String, String) {
        if phase == .done, let r = state.junk.lastResult {
            if r.removed.isEmpty { return ("Nothing was moved", "\(r.failed.count) items couldn't be moved to the Trash. See the details below.") }
            return (r.failed.isEmpty ? "All done" : "Mostly done",
                    "\(formatBytes(r.freedBytes)) of junk moved to Trash. Empty the Trash to get the space back.")
        }
        return ("Your Mac checkup is ready", "Review any area before running, or press Run to clean the selected junk.")
    }

    /// One line per System Junk group with something selected, for the Run confirmation.
    private var runSummary: String {
        state.junk.groups.compactMap { g in
            let n = g.items.filter { state.junk.selection.contains($0.url) }.count
            return n == 0 ? nil : "• \(g.title): \(n) item\(n == 1 ? "" : "s"), \(formatBytes(state.junk.selectedSize(in: g)))"
        }.joined(separator: "\n")
    }

    private var summary: some View {
        let junkSelected = state.junk.selectedSize
        // The tiles scroll; the action bar is pinned below them so it's never pushed off-screen.
        return ScrollView {
          VStack(spacing: 20) {
            VStack(spacing: 6) {
                Text(headline.0).font(.system(size: 30, weight: .bold))
                Text(headline.1)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 30)

            TileGrid(tiles: [
                Tile(module: .systemJunk, value: formatBytes(junkSelected), caption: "of junk selected for cleanup"),
                Tile(module: .trash, title: "Trash", value: formatBytes(state.trash.totalSize), caption: "sitting in the Trash"),
                Tile(module: .protection, value: "\(state.protection.suspicious.count)",
                     caption: state.protection.suspicious.isEmpty ? "suspicious startup items: all clear"
                                                                  : state.protection.suspicious.count == 1 ? "suspicious startup item to review"
                                                                  : "suspicious startup items to review",
                     warn: !state.protection.suspicious.isEmpty),
                Tile(module: .monitor, title: "Memory", value: "\(Int(state.stats.snapshot.memoryPressure * 100))%",
                     caption: "memory in use right now"),
                Tile(module: .uninstaller, title: "App Leftovers", value: formatBytes(state.leftovers.totalSize),
                     caption: "in leftovers from removed apps"),
                Tile(module: .largeFiles, title: "Large Files", value: "\(state.largeFiles.allItems.count)",
                     caption: "large files (\(formatBytes(state.largeFiles.totalSize)))"),
            ], spacing: 16)
            .padding(.horizontal, 30)

            if let r = state.junk.lastResult, phase == .done { ResultBanner(result: r).padding(.horizontal, 30) }
            if let r = trashResult { ResultBanner(result: r, verb: "deleted permanently from the Trash").padding(.horizontal, 30) }
          }
          .padding(.bottom, 20)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 40) {
                Button("Rescan") { Task { await scanAll() } }.controlSize(.large).disabled(busy)
                RoundActionButton(title: "Run", module: .smartCare, isBusy: phase == .cleaning) { runConfirm = true }
                .disabled(junkSelected == 0 || busy)
                Button("Empty Trash…") {
                    Task {
                        // List the Trash afresh so the dialog shows exactly what will be deleted.
                        await state.trash.scan()
                        trashToDelete = state.trash.allItems
                        if !trashToDelete.isEmpty { emptyTrashConfirm = true }
                    }
                }
                .controlSize(.large)
                .disabled(state.trash.totalSize == 0 || busy)
            }
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity)
            .background(.ultraThinMaterial.opacity(0.6))
        }
        .confirmationDialog("Move \(formatBytes(junkSelected)) of junk (\(state.junk.selectedItems.count) items) to the Trash?",
                            isPresented: $runConfirm) {
            Button("Move to Trash") {
                Task {
                    phase = .cleaning
                    await state.junk.clean()
                    await state.trash.scan()
                    await state.refreshScanSummary()
                    phase = .done
                }
            }
            Button("Review First") { state.module = .systemJunk }
        } message: {
            Text(runSummary + "\n\nYou can restore anything from the Trash until you empty it.")
        }
        .confirmationDialog("Permanently delete \(trashToDelete.count) items (\(formatBytes(trashToDelete.reduce(0) { $0 + $1.size }))) from the Trash?",
                            isPresented: $emptyTrashConfirm) {
            Button("Delete Permanently", role: .destructive) {
                let items = trashToDelete
                Task {
                    phase = .cleaning
                    let result = await Task.detached { Trasher.deleteFromTrash(items) }.value
                    trashResult = result
                    state.activity.record(area: "Trash", kind: .deleted, result: result)
                    await state.trash.scan()
                    await state.refreshScanSummary()
                    phase = .ready
                }
            }
            Button("Review Trash") { state.module = .trash }
        } message: {
            Text("This can't be undone. Anything put in the Trash after this list was made is left alone.")
        }
    }
}

/// A summary card that opens its module. Every tile has the same shape: a one-line title, a one-line value and
/// two reserved caption lines, so tiles line up in a `TileGrid` whatever their text.
struct Tile: View {
    @Environment(AppState.self) private var state
    let module: Module
    /// Shorter title when the module's own name is too long for a tile.
    var title: String? = nil
    let value: String
    let caption: String
    var warn = false

    var body: some View {
        Button { state.module = module } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: module.icon).font(.title2)
                        .foregroundStyle(LinearGradient(colors: [.white, module.accent], startPoint: .top, endPoint: .bottom))
                        .frame(width: 26, height: 24)
                    Text(title ?? module.title).font(.headline).lineLimit(1).minimumScaleFactor(0.85)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                }
                Text(value).font(.system(size: 30, weight: .bold)).foregroundStyle(warn ? .orange : .primary)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(caption).font(.callout).foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: true)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(18)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(.white.opacity(0.08)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Review \(module.title)")
    }
}

/// Lays tiles out in equal columns: three across when the measured width gives each at least `minTileWidth`,
/// otherwise two. Every cell in a row stretches to the row's height, so all tiles share one size.
struct TileGrid: View {
    let tiles: [Tile]
    var spacing: CGFloat = 14
    var minTileWidth: CGFloat = 200
    @State private var width: CGFloat?

    private var columns: Int {
        guard let width else { return 3 }
        return width >= 3 * minTileWidth + 2 * spacing ? 3 : 2
    }

    var body: some View {
        let n = columns
        let rows = stride(from: 0, to: tiles.count, by: n).map { Array(tiles[$0..<min($0 + n, tiles.count)]) }
        Grid(horizontalSpacing: spacing, verticalSpacing: spacing) {
            ForEach(rows.indices, id: \.self) { r in
                GridRow {
                    ForEach(rows[r].indices, id: \.self) { i in
                        rows[r][i].frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(GeometryReader { g in
            Color.clear
                .onAppear { width = g.size.width }
                .onChange(of: g.size.width) { _, w in width = w }
        })
    }
}
