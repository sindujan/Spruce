import SwiftUI

// The "Mac checkup" animations: a heartbeat trace, pulse rings, a stethoscope listening to the Mac while it
// scans, and rising sparkles while it cleans. All are drawn with Canvas + TimelineView (no assets), capped at
// 30 frames a second, and stand still when Reduce Motion is on.

private let frameInterval = 1.0 / 30

/// One heartbeat, as height (-1...1, up is positive) at `phase` (0..<1) of the beat.
private func ecg(_ p: Double) -> Double {
    switch p {
    case 0.10..<0.20: return 0.12 * sin((p - 0.10) / 0.10 * .pi)          // P wave
    case 0.30..<0.34: return -0.15 * ((p - 0.30) / 0.04)                   // Q
    case 0.34..<0.38: return -0.15 + 1.15 * ((p - 0.34) / 0.04)            // R
    case 0.38..<0.43: return 1.0 - 1.35 * ((p - 0.38) / 0.05)              // S
    case 0.43..<0.47: return -0.35 + 0.35 * ((p - 0.43) / 0.04)
    case 0.60..<0.76: return 0.22 * sin((p - 0.60) / 0.16 * .pi)           // T wave
    default: return 0
    }
}

/// A scrolling ECG trace that fades in from the left, with a glowing point at its leading edge.
struct HeartbeatLine: View {
    var color: Color = .white
    /// How fast beats pass. Calm ≈ 55, busy ≈ 110.
    var beatsPerMinute: Double = 60
    /// Beats visible across the width.
    var beats: Double = 2
    var lineWidth: CGFloat = 2.5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: frameInterval, paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                guard size.width > 4 else { return }
                let period = size.width / beats
                let t = reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate
                let shift = (t * beatsPerMinute / 60).truncatingRemainder(dividingBy: 1)
                let mid = size.height / 2, amp = size.height * 0.44
                func y(_ x: CGFloat) -> CGFloat {
                    var p = (Double(x / period) + shift).truncatingRemainder(dividingBy: 1)
                    if p < 0 { p += 1 }
                    return mid - CGFloat(ecg(p)) * amp
                }
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y(0)))
                for x in stride(from: CGFloat(1.5), through: size.width, by: 1.5) { path.addLine(to: CGPoint(x: x, y: y(x))) }
                ctx.stroke(path, with: .linearGradient(Gradient(colors: [color.opacity(0), color.opacity(0.9), color]),
                                                      startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)),
                           style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
                let head = CGPoint(x: size.width - lineWidth, y: y(size.width - lineWidth))
                ctx.addFilter(.blur(radius: 3))
                ctx.fill(Path(ellipseIn: CGRect(x: head.x - 4, y: head.y - 4, width: 8, height: 8)), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Rings that grow out from the centre and fade, like a pulse.
struct PulseRings: View {
    var color: Color
    var count = 3
    /// Seconds for one ring to travel out.
    var period: Double = 2.6
    var lineWidth: CGFloat = 2
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: frameInterval, paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                let t = reduceMotion ? 0.4 * period : tl.date.timeIntervalSinceReferenceDate
                let maxR = min(size.width, size.height) / 2
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                for i in 0..<count {
                    let p = (t / period + Double(i) / Double(count)).truncatingRemainder(dividingBy: 1)
                    let r = maxR * CGFloat(0.4 + 0.6 * p)
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)),
                               with: .color(color.opacity(0.55 * (1 - p))), lineWidth: lineWidth)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Scanning: a stethoscope moving over a Mac inside pulse rings, with a heartbeat underneath.
struct ListeningAnimation: View {
    let module: Module
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                PulseRings(color: module.accent, count: 3, period: 2.2)
                Circle().fill(module.accent.opacity(0.16)).frame(width: 150, height: 150)
                Image(systemName: "laptopcomputer")
                    .font(.system(size: 78, weight: .light))
                    .foregroundStyle(LinearGradient(colors: [.white, .white.opacity(0.7)], startPoint: .top, endPoint: .bottom))
                TimelineView(.animation(minimumInterval: frameInterval, paused: reduceMotion)) { tl in
                    let t = reduceMotion ? 0.9 : tl.date.timeIntervalSinceReferenceDate
                    // The chest piece glides in a slow loop over the screen, tilting as it moves.
                    Image(systemName: "stethoscope")
                        .font(.system(size: 38, weight: .semibold))
                        .foregroundStyle(.white)
                        .shadow(color: module.accent, radius: 10)
                        .rotationEffect(.degrees(-12 + 10 * sin(t * 1.3)))
                        .offset(x: 46 * cos(t * 0.9), y: -14 + 18 * sin(t * 1.8))
                }
            }
            .frame(width: 250, height: 210)
            HeartbeatLine(color: module.accent.opacity(0.95), beatsPerMinute: 72, beats: 2.5, lineWidth: 3)
                .frame(width: 300, height: 46)
        }
    }
}

/// Cleaning: sparkles rising around a sweeping ring.
struct CleaningAnimation: View {
    let module: Module
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: frameInterval, paused: reduceMotion)) { tl in
            let t = reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate
            ZStack {
                Circle().stroke(.white.opacity(0.1), lineWidth: 10).frame(width: 150, height: 150)
                Circle().trim(from: 0, to: 0.28)
                    .stroke(LinearGradient(colors: module.colors, startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .frame(width: 150, height: 150)
                    .rotationEffect(.radians(t * 4.2))
                Image(systemName: "sparkles").font(.system(size: 50)).foregroundStyle(.white)
                Canvas { ctx, size in
                    guard let star = ctx.resolveSymbol(id: 0) else { return }
                    for i in 0..<14 {
                        let seed = Double(i) * 2.399      // golden angle spreads them evenly
                        let p = (t / 2.4 + Double(i) / 14).truncatingRemainder(dividingBy: 1)
                        let x = size.width / 2 + CGFloat(sin(seed) * (60 + 40 * cos(seed * 3)))
                        let y = size.height * CGFloat(0.85 - 0.75 * p)
                        var c = ctx
                        c.opacity = sin(p * .pi)
                        c.scaleBy(x: 1, y: 1)
                        c.draw(star, at: CGPoint(x: x, y: y))
                    }
                } symbols: {
                    Image(systemName: "sparkle").font(.system(size: 14, weight: .bold)).foregroundStyle(.white).tag(0)
                }
            }
        }
        .frame(width: 260, height: 220)
        .accessibilityHidden(true)
    }
}
