import AppKit
import SpruceCore
import SwiftUI

enum Module: String, CaseIterable, Identifiable, Hashable {
    case dashboard, smartCare, systemJunk, trash, protection, privacy, performance, monitor, uninstaller, largeFiles, duplicates, spaceLens
    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: "Dashboard"
        case .smartCare: "Checkup"
        case .systemJunk: "System Junk"
        case .trash: "Trash"
        case .protection: "Malware Check"
        case .privacy: "Privacy"
        case .performance: "Performance"
        case .monitor: "Monitor"
        case .uninstaller: "Uninstaller"
        case .largeFiles: "Large Files"
        case .duplicates: "Duplicates"
        case .spaceLens: "Disk Map"
        }
    }

    var icon: String {
        switch self {
        case .dashboard: "heart.text.square"
        case .smartCare: "stethoscope"
        case .systemJunk: "internaldrive"
        case .trash: "trash"
        case .protection: "cross.case"
        case .privacy: "eye.slash"
        case .performance: "bolt.heart"
        case .monitor: "waveform.path.ecg"
        case .uninstaller: "square.grid.2x2"
        case .largeFiles: "doc.on.doc"
        case .duplicates: "square.on.square"
        case .spaceLens: "circle.hexagongrid"
        }
    }

    var tagline: String {
        switch self {
        case .dashboard: "Your Mac at a glance: health, findings and what you've cleaned."
        case .smartCare: "Check your whole Mac in one go: junk, suspicious startup items, leftovers and large files."
        case .systemJunk: "Clear caches, logs and developer leftovers that apps rebuild on their own."
        case .trash: "See what's sitting in your Trash and empty it for good."
        case .protection: "Check startup agents and daemons for signs of adware or broken leftovers."
        case .privacy: "Remove browsing history, web caches and recent-items lists."
        case .performance: "Run maintenance tasks and control what launches in the background."
        case .monitor: "Live CPU, memory, disk and battery, plus the apps using the most."
        case .uninstaller: "Remove apps completely, with all the files they leave behind."
        case .largeFiles: "Find big files you may have forgotten about."
        case .duplicates: "Find identical copies of the same file and keep just one."
        case .spaceLens: "See which folders take up your disk, and drill in."
        }
    }

    var section: String {
        switch self {
        case .dashboard, .smartCare: ""
        case .systemJunk, .trash: "Cleanup"
        case .protection, .privacy: "Protection"
        case .performance, .monitor: "Speed"
        case .uninstaller: "Applications"
        case .largeFiles, .duplicates, .spaceLens: "Files"
        }
    }

    var colors: [Color] {
        switch section {
        case "Cleanup": [Color(red: 0.05, green: 0.55, blue: 0.45), Color(red: 0.02, green: 0.25, blue: 0.35)]
        case "Protection": [Color(red: 0.75, green: 0.18, blue: 0.40), Color(red: 0.30, green: 0.07, blue: 0.25)]
        case "Speed": [Color(red: 0.90, green: 0.45, blue: 0.10), Color(red: 0.45, green: 0.12, blue: 0.18)]
        case "Applications": [Color(red: 0.15, green: 0.45, blue: 0.90), Color(red: 0.08, green: 0.15, blue: 0.45)]
        case "Files": [Color(red: 0.50, green: 0.30, blue: 0.90), Color(red: 0.18, green: 0.10, blue: 0.40)]
        // Dashboard and Checkup: spruce green, mint to deep spruce.
        default: [Color(red: 0.30, green: 0.82, blue: 0.55), Color(red: 0.03, green: 0.30, blue: 0.22)]
        }
    }

    var accent: Color { colors[0] }
    static let sections = ["", "Cleanup", "Protection", "Speed", "Applications", "Files"]
}

struct ModuleBackground: View {
    let module: Module
    var body: some View {
        LinearGradient(colors: [module.colors[1].opacity(0.95), Color(white: 0.07)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay(alignment: .topTrailing) {
                Circle().fill(module.colors[0].opacity(0.35)).frame(width: 520).blur(radius: 120).offset(x: 160, y: -200)
            }
            .ignoresSafeArea()
    }
}

/// The big round action button.
struct RoundActionButton: View {
    let title: String
    let module: Module
    var isBusy = false
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: module.colors.map { $0.opacity(0.9) }, startPoint: .top, endPoint: .bottom))
                    .overlay(Circle().stroke(.white.opacity(0.35), lineWidth: 2))
                    .shadow(color: module.accent.opacity(hover ? 0.8 : 0.4), radius: hover ? 24 : 12)
                if isBusy { ProgressView().controlSize(.large).tint(.white) }
                else { Text(title).font(.title3.weight(.semibold)).foregroundStyle(.white) }
            }
            .frame(width: 110, height: 110)
            .scaleEffect(hover ? 1.04 : 1)
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .onHover { h in withAnimation(.easeOut(duration: 0.15)) { hover = h } }
    }
}

struct HeroView: View {
    let module: Module
    var buttonTitle = "Scan"
    var note: String?
    let action: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                PulseRings(color: module.accent, count: 2, period: 3.2, lineWidth: 1.5).frame(width: 230, height: 230)
                Image(systemName: module.icon)
                    .font(.system(size: 84, weight: .light))
                    .foregroundStyle(LinearGradient(colors: [.white, module.accent], startPoint: .top, endPoint: .bottom))
                    .shadow(color: module.accent.opacity(0.6), radius: 20)
            }
            .frame(height: 150)
            Text(module.title).font(.system(size: 34, weight: .bold))
            Text(module.tagline).font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 520)
            if let note { Text(note).font(.callout).foregroundStyle(.secondary).frame(maxWidth: 520) }
            Spacer()
            RoundActionButton(title: buttonTitle, module: module, action: action)
            Spacer().frame(height: 40)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Scanning shows the stethoscope "listening" to the Mac; cleaning shows sparkles.
struct ScanningView: View {
    let module: Module
    var message = "Scanning…"
    var cleaning = false
    var body: some View {
        VStack(spacing: 18) {
            if cleaning { CleaningAnimation(module: module) } else { ListeningAnimation(module: module) }
            Text(message).font(.title2.weight(.medium))
            if !cleaning { Text("Listening to your Mac…").foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct Card<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        content
            .padding(16)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.08)))
    }
}

struct Checkbox: View {
    enum State { case on, off, mixed }
    let state: State
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: state == .on ? "checkmark.circle.fill" : state == .mixed ? "minus.circle.fill" : "circle")
                .font(.system(size: 17))
                .foregroundStyle(state == .off ? Color.secondary : Color.accentColor)
        }
        .buttonStyle(.plain)
    }
}

enum Finder {
    static func reveal(_ url: URL) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    static func icon(_ url: URL) -> NSImage { NSWorkspace.shared.icon(forFile: url.path) }
    static func openFullDiskAccessSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!)
    }
    static func openLoginItemsSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension")!)
    }
}
