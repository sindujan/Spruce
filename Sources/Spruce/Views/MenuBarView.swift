import AppKit
import SpruceCore
import SwiftUI

struct MenuBarView: View {
    @Environment(AppState.self) private var state
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let s = state.stats.snapshot
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "stethoscope").foregroundStyle(LinearGradient(colors: Module.smartCare.colors, startPoint: .top, endPoint: .bottom))
                Text("Spruce").font(.headline)
                Spacer()
            }
            MiniBar(label: "CPU", value: s.cpuUsage, text: "\(Int(s.cpuUsage * 100))%")
            MiniBar(label: "Memory", value: s.memoryPressure, text: "\(formatMemory(s.memoryUsed)) of \(formatMemory(s.memoryTotal))")
            MiniBar(label: "Disk", value: s.diskUsedFraction, text: "\(formatBytes(s.diskFree)) free")
            if let b = s.batteryLevel {
                MiniBar(label: "Battery", value: b, text: "\(Int(b * 100))%\(s.isCharging ? " ⚡︎" : "")", highIsGood: true)
            }
            Divider()
            ProcessList(compact: true)
            Divider()
            HStack {
                Button("Open Spruce") {
                    NSApp.activate(ignoringOtherApps: true)
                    if let w = NSApp.windows.first(where: { $0.title == "Spruce" || $0.identifier?.rawValue.contains("Spruce") == true }) {
                        w.makeKeyAndOrderFront(nil)
                    } else {
                        openWindow(id: "Spruce")
                    }
                }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
            }
        }
        .padding(14)
        .frame(width: 300)
        .task { await state.stats.start() }
    }
}
