import SpruceCore
import SwiftUI

struct MonitorView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let s = state.stats.snapshot
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Monitor").font(.largeTitle.bold())
                    Text(Module.monitor.tagline).foregroundStyle(.secondary)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 16)], spacing: 16) {
                    Gauge(title: "CPU", value: s.cpuUsage, text: "\(Int(s.cpuUsage * 100))%", icon: "cpu")
                    Gauge(title: "Memory", value: s.memoryPressure,
                          text: "\(formatMemory(s.memoryUsed)) of \(formatMemory(s.memoryTotal))", icon: "memorychip")
                    Gauge(title: "Disk", value: s.diskUsedFraction, text: "\(formatBytes(s.diskFree)) free", icon: "internaldrive")
                    if let b = s.batteryLevel {
                        Gauge(title: "Battery", value: b, text: "\(Int(b * 100))%\(s.isCharging ? " · charging" : "")",
                              icon: s.isCharging ? "battery.100.bolt" : "battery.75", invert: true)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("CPU, last 2 minutes").font(.headline)
                        Sparkline(values: state.stats.cpuHistory).frame(height: 70)
                    }
                }
                Card { ProcessList() }
            }
            .padding(24)
        }
    }
}

struct Gauge: View {
    let title: String
    let value: Double
    let text: String
    let icon: String
    var invert = false

    var color: Color {
        let v = invert ? 1 - value : value
        return v > 0.85 ? .red : v > 0.65 ? .orange : .green
    }

    var body: some View {
        Card {
            VStack(spacing: 10) {
                ZStack {
                    Circle().stroke(.white.opacity(0.1), lineWidth: 10)
                    Circle().trim(from: 0, to: min(max(value, 0.001), 1))
                        .stroke(color, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut, value: value)
                    Image(systemName: icon).font(.title)
                }
                .frame(width: 96, height: 96)
                Text(title).font(.headline)
                Text(text).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct Sparkline: View {
    let values: [Double]
    var body: some View {
        GeometryReader { geo in
            Path { p in
                guard values.count > 1 else { return }
                let step = geo.size.width / CGFloat(max(values.count - 1, 1))
                for (i, v) in values.enumerated() {
                    let pt = CGPoint(x: CGFloat(i) * step, y: geo.size.height * (1 - CGFloat(min(max(v, 0), 1))))
                    if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
            }
            .stroke(Module.monitor.accent, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
        }
    }
}

struct ProcessList: View {
    @Environment(AppState.self) private var state
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Heaviest Processes").font(.headline)
            ForEach(state.stats.processes) { p in
                HStack {
                    Text(p.name).lineLimit(1)
                    Spacer()
                    Text(String(format: "%.0f%%", p.cpu)).monospacedDigit().foregroundStyle(.secondary).frame(width: 50, alignment: .trailing)
                    if !compact { Text(formatMemory(p.memory)).monospacedDigit().foregroundStyle(.secondary).frame(width: 80, alignment: .trailing) }
                    Button("Quit") { state.stats.quit(p) }.controlSize(.small)
                }
                .font(compact ? .caption : .body)
            }
        }
    }
}
