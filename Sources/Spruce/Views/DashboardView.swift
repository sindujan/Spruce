import SpruceCore
import SwiftUI

/// The start screen: health, live stats, the last checkup's findings, cleanup history and shortcuts.
/// It never scans or removes anything by itself: "Scan now" starts Checkup's scan, and every other
/// button only opens a module, where the usual confirmations apply.
struct DashboardView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let activity = state.activity.activity
        let s = state.stats.snapshot
        let health = Health.assess(diskFree: s.diskFree, diskTotal: s.diskTotal, scan: activity.lastScan, now: Date())
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header(health: health, scan: activity.lastScan)
                liveStrip(s)
                section("To review") { toReview(activity.lastScan, disk: s) }
                section("Cleaned so far") { CleanedCard(activity: activity) }
                section("Quick actions") { quickActions }
            }
            .padding(28)
        }
    }

    // MARK: Header

    private func header(health: (level: Health.Level, reasons: [String]), scan: ScanSummary?) -> some View {
        let busy = state.smartCarePhase == .scanning || state.smartCarePhase == .cleaning
        return HStack(alignment: .top, spacing: 18) {
            HealthBadge(level: health.level)
            VStack(alignment: .leading, spacing: 6) {
                Text(health.level.title).font(.system(size: 30, weight: .bold))
                if health.reasons.isEmpty {
                    Text("Nothing needs your attention right now.").foregroundStyle(.secondary)
                } else {
                    ForEach(health.reasons, id: \.self) { r in
                        Label(r, systemImage: "circle.fill").labelStyle(DotLabel()).foregroundStyle(.secondary)
                    }
                }
                // The Mac's "pulse": calm when all is well, quicker when it needs attention.
                HeartbeatLine(color: health.level.color, beatsPerMinute: health.level.beatsPerMinute, beats: 3)
                    .frame(width: 280, height: 30)
                    .padding(.top, 2)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 8) {
                Button {
                    state.module = .smartCare
                    Task { await state.smartScan() }
                } label: {
                    Label(busy ? "Scanning…" : "Scan now", systemImage: "stethoscope").padding(.horizontal, 6)
                }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
                .tint(Module.smartCare.accent)
                .disabled(busy)
                Text(scan.map { "Last checkup \(formatRelative(min($0.date, Date())))" } ?? "No checkup yet")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Live strip

    private func liveStrip(_ s: SystemSnapshot) -> some View {
        Button { state.module = .monitor } label: {
            Card {
                HStack(spacing: 22) {
                    MiniBar(label: "Disk", value: s.diskUsedFraction,
                            text: s.diskTotal > 0 ? "\(formatBytes(s.diskFree)) free" : "…")
                    MiniBar(label: "Memory", value: s.memoryPressure,
                            text: s.memoryTotal > 0 ? "\(Int(s.memoryPressure * 100))% of \(formatMemory(s.memoryTotal))" : "…")
                    MiniBar(label: "CPU", value: s.cpuUsage, text: "\(Int(s.cpuUsage * 100))%")
                    if let b = s.batteryLevel {
                        MiniBar(label: "Battery", value: b, text: "\(Int(b * 100))%\(s.isCharging ? " · charging" : "")", highIsGood: true)
                    }
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }
                .font(.callout)
                .contentShape(Rectangle())
            }
        }
        .buttonStyle(.plain)
        .help("Open Monitor")
    }

    // MARK: To review

    @ViewBuilder private func toReview(_ scan: ScanSummary?, disk: SystemSnapshot) -> some View {
        if let s = scan {
            TileGrid(tiles: [
                Tile(module: .systemJunk, value: formatBytes(s.junkBytes), caption: "of junk found"),
                Tile(module: .trash, title: "Trash", value: formatBytes(s.trashBytes),
                     caption: "in the Trash (\(s.trashItems) item\(s.trashItems == 1 ? "" : "s"))"),
                Tile(module: .protection, value: "\(s.suspicious)",
                     caption: s.suspicious == 0 ? "suspicious startup items: all clear" : s.suspicious == 1 ? "suspicious startup item to review" : "suspicious startup items to review",
                     warn: s.suspicious > 0),
                Tile(module: .uninstaller, title: "App Leftovers", value: formatBytes(s.leftoversBytes),
                     caption: "in leftovers from removed apps"),
                Tile(module: .largeFiles, title: "Large Files", value: "\(s.largeFiles)",
                     caption: "large files (\(formatBytes(s.largeFilesBytes)))"),
                // Live, not from the checkup: free space now, opening Disk Map to see what uses it.
                Tile(module: .spaceLens, title: "Disk Space", value: disk.diskTotal > 0 ? formatBytes(disk.diskFree) : "…",
                     caption: disk.diskTotal > 0 ? "free of \(formatBytes(disk.diskTotal)), right now" : "measuring…"),
            ])
        } else {
            Card {
                HStack {
                    Image(systemName: "stethoscope").foregroundStyle(Module.smartCare.accent)
                    Text("Run a checkup to see what can be cleaned.").foregroundStyle(.secondary)
                    Spacer()
                }
            }
        }
    }

    // MARK: Quick actions

    private var quickActions: some View {
        HStack(spacing: 12) {
            QuickAction(module: .smartCare, title: "Checkup")
            QuickAction(module: .trash, title: "Empty Trash…")
            QuickAction(module: .uninstaller, title: "Uninstaller")
            QuickAction(module: .spaceLens, title: "Disk Map")
        }
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.bold())
            content()
        }
    }
}

private extension Health.Level {
    var title: String {
        switch self {
        case .good: "Your Mac looks good"
        case .attention: "Needs attention"
        case .lowSpace: "Low on space"
        }
    }
    var icon: String {
        switch self {
        case .good: "heart.fill"
        case .attention: "exclamationmark.circle.fill"
        case .lowSpace: "externaldrive.fill.badge.exclamationmark"
        }
    }
    var color: Color {
        switch self {
        case .good: .green
        case .attention: .orange
        case .lowSpace: .red
        }
    }
    var beatsPerMinute: Double {
        switch self {
        case .good: 55
        case .attention: 85
        case .lowSpace: 115
        }
    }
}

/// The health icon in a soft disc, with pulse rings in the health colour (quicker when something's wrong).
private struct HealthBadge: View {
    let level: Health.Level
    var body: some View {
        ZStack {
            PulseRings(color: level.color, count: 2, period: 60 / level.beatsPerMinute * 2.4, lineWidth: 2)
            Circle().fill(level.color.opacity(0.18)).frame(width: 64, height: 64)
            Image(systemName: level.icon)
                .font(.system(size: 34))
                .foregroundStyle(level.color)
                .shadow(color: level.color.opacity(0.5), radius: 10)
        }
        .frame(width: 92, height: 92)
        .accessibilityElement()
        .accessibilityLabel(level.title)
    }
}

/// A small bullet before each health reason.
private struct DotLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon.font(.system(size: 5))
            configuration.title
        }
    }
}

/// Totals and 30 daily bars. "Cleaned up" is what was moved to the Trash; "freed for good" is what was
/// deleted from the Trash, so the two are shown apart and never added together.
private struct CleanedCard: View {
    let activity: Activity

    var body: some View {
        let now = Date()
        let monthStart = Calendar.current.dateInterval(of: .month, for: now)?.start ?? now
        Card {
            if activity.cleanups.isEmpty {
                HStack {
                    Image(systemName: "chart.bar").foregroundStyle(.secondary)
                    Text("Nothing cleaned yet. Cleanups you confirm will be counted here.").foregroundStyle(.secondary)
                    Spacer()
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 36) {
                        stat("Cleaned up this month", formatBytes(activity.total(.trashed, since: monthStart)),
                             "\(formatBytes(activity.total(.trashed))) all time · moved to the Trash")
                        stat("Freed for good this month", formatBytes(activity.total(.deleted, since: monthStart)),
                             "\(formatBytes(activity.total(.deleted))) all time · deleted from the Trash")
                        stat("Cleanups", "\(activity.cleanups.count)",
                             activity.cleanups.last.map { "last \(formatRelative(min($0.date, now)))" } ?? "")
                        Spacer()
                    }
                    DailyBars(days: activity.dailyTotals(days: 30, endingAt: now)).frame(height: 70)
                    HStack(spacing: 14) {
                        legend(.teal, "Moved to Trash")
                        legend(.purple, "Deleted from Trash")
                        Spacer()
                        Text("Last 30 days").foregroundStyle(.secondary)
                    }
                    .font(.caption)
                }
            }
        }
    }

    private func stat(_ title: String, _ value: String, _ note: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(size: 26, weight: .bold))
            Text(note).font(.caption).foregroundStyle(.secondary)
        }
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 10, height: 10)
            Text(text).foregroundStyle(.secondary)
        }
    }
}

/// One stacked bar per day: moved to Trash (teal) under deleted from Trash (purple).
private struct DailyBars: View {
    let days: [DayTotal]

    var body: some View {
        let peak = max(days.map { $0.trashed + $0.deleted }.max() ?? 0, 1)
        GeometryReader { geo in
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(days, id: \.day) { d in
                    let h = geo.size.height
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        Rectangle().fill(.purple).frame(height: h * CGFloat(d.deleted) / CGFloat(peak))
                        Rectangle().fill(.teal).frame(height: h * CGFloat(d.trashed) / CGFloat(peak))
                        Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
                    }
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                    .help("\(d.day.formatted(date: .abbreviated, time: .omitted)): \(formatBytes(d.trashed)) moved to Trash, \(formatBytes(d.deleted)) deleted")
                }
            }
        }
    }
}

/// A shortcut that only opens a module.
private struct QuickAction: View {
    @Environment(AppState.self) private var state
    let module: Module
    let title: String

    var body: some View {
        Button { state.module = module } label: {
            HStack(spacing: 8) {
                Image(systemName: module.icon)
                    .foregroundStyle(LinearGradient(colors: module.colors, startPoint: .top, endPoint: .bottom))
                Text(title)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.08)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
