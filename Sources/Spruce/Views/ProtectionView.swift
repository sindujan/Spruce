import SpruceCore
import SwiftUI

struct ProtectionView: View {
    @Environment(AppState.self) private var state
    @State private var showAll = false

    var body: some View {
        content.task { if state.autoScan && state.protection.phase == .idle { await state.protection.scan() } }
    }

    @ViewBuilder private var content: some View {
        let model = state.protection
        switch model.phase {
        case .idle:
            HeroView(module: .protection,
                     note: "This is a heuristic check of what starts with your Mac. It is not a signature-based antivirus.") {
                Task { await model.scan() }
            }
        case .scanning, .cleaning:
            ScanningView(module: .protection, message: "Checking startup agents and daemons…")
        case .ready, .done:
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(model.suspicious.isEmpty ? "Nothing suspicious found" : model.suspicious.count == 1 ? "1 item needs a look" : "\(model.suspicious.count) items need a look")
                            .font(.largeTitle.bold())
                        Text(model.items.count == 1 ? "Checked 1 launch agent or daemon." : "Checked \(model.items.count) launch agents and daemons.").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("Show all items", isOn: $showAll).toggleStyle(.switch)
                    Button { Task { await model.scan() } } label: { Label("Rescan", systemImage: "arrow.clockwise") }
                }
                .padding(24)
                if let m = model.message { Text(m).foregroundStyle(.orange).padding(.horizontal, 24) }
                List {
                    ForEach(showAll ? model.items : model.suspicious) { item in
                        LaunchItemRow(item: item, model: model)
                    }
                }
                .scrollContentBackground(.hidden)
                .overlay {
                    if !showAll && model.suspicious.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "checkmark.shield.fill").font(.system(size: 60)).foregroundStyle(.green)
                            Text("No warning signs in your launch agents and daemons.").foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }
}

struct LaunchItemRow: View {
    let item: LaunchItem
    let model: ProtectionModel
    @State private var confirmRemove = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: item.suspicionReasons.isEmpty ? "checkmark.shield" : "exclamationmark.shield.fill")
                .font(.title2)
                .foregroundStyle(item.suspicionReasons.isEmpty ? .green : .orange)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(item.label).font(.headline)
                    if item.isDisabled { Text("Disabled").font(.caption).padding(.horizontal, 6).background(.gray.opacity(0.3), in: Capsule()) }
                }
                Text("\(item.scope.rawValue) · \(item.signature.label)").font(.caption).foregroundStyle(.secondary)
                if let p = item.programPath { Text(p).font(.caption.monospaced()).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
                ForEach(item.suspicionReasons, id: \.self) { r in
                    Label(r, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 6) {
                if model.busy.contains(item.label) { ProgressView().controlSize(.small) }
                if item.canToggle {
                    Button(item.isDisabled ? "Enable" : "Disable") { Task { await model.setDisabled(item, !item.isDisabled) } }
                }
                Button("Remove…") { confirmRemove = true }
                Button("Reveal") { Finder.reveal(item.plist) }.buttonStyle(.link)
            }
            .disabled(model.busy.contains(item.label))
        }
        .padding(.vertical, 6)
        .confirmationDialog("Move \(item.plist.lastPathComponent) to the Trash?", isPresented: $confirmRemove) {
            Button("Move to Trash", role: .destructive) { Task { await model.remove(item) } }
        } message: {
            Text(item.scope == .userAgent ? "It will stop launching at login." :
                    "System-wide items need an administrator; if this fails, use Reveal and delete it in Finder.")
        }
    }
}
