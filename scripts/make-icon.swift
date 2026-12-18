// Draws the Spruce app icon (1024×1024 PNG) with Core Graphics: a white stethoscope giving the Mac a checkup,
// on a spruce-green squircle, with two small cleaning sparkles.
// Usage: swift scripts/make-icon.swift <output.png>
import AppKit
import CoreGraphics

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }

// macOS icon grid: 824pt body centred in the 1024 canvas, corner radius ≈ 185.
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let squircle = CGPath(roundedRect: body, cornerWidth: 185, cornerHeight: 185, transform: nil)

// Drop shadow.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: color(0, 0, 0, 0.35))
ctx.addPath(squircle)
ctx.setFillColor(color(0.03, 0.25, 0.18))
ctx.fillPath()
ctx.restoreGState()

// Background: deep spruce → green → fresh mint (top right).
ctx.saveGState()
ctx.addPath(squircle)
ctx.clip()
let bg = CGGradient(colorsSpace: space,
                    colors: [color(0.02, 0.20, 0.17), color(0.06, 0.50, 0.38), color(0.42, 0.88, 0.62)] as CFArray,
                    locations: [0, 0.6, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 160, y: 100), end: CGPoint(x: 880, y: 924), options: [])

// Soft glow behind the chest piece.
let glow = CGGradient(colorsSpace: space, colors: [color(0.75, 1, 0.88, 0.45), color(0.75, 1, 0.88, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 650, y: 400), startRadius: 0,
                       endCenter: CGPoint(x: 650, y: 400), endRadius: 360, options: [])

// A faint heartbeat line across the lower body.
ctx.setStrokeColor(color(1, 1, 1, 0.16))
ctx.setLineWidth(22)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
let ecg: [CGPoint] = [(150, 185), (235, 185), (265, 235), (300, 120), (335, 275), (365, 185), (874, 185)].map { CGPoint(x: $0.0, y: $0.1) }
ctx.addLines(between: ecg)
ctx.strokePath()
ctx.restoreGState()

// The stethoscope, in white with a soft shadow.
let white = color(1, 1, 1)
let shadow = color(0.0, 0.15, 0.10, 0.45)
let tube: CGFloat = 46

// Headset: a U from the two earpieces down to where the tubes meet.
let headset = CGMutablePath()
headset.move(to: CGPoint(x: 300, y: 790))
headset.addCurve(to: CGPoint(x: 430, y: 520), control1: CGPoint(x: 280, y: 640), control2: CGPoint(x: 330, y: 540))
headset.addCurve(to: CGPoint(x: 560, y: 790), control1: CGPoint(x: 530, y: 540), control2: CGPoint(x: 580, y: 640))
// Tube from the joint down and round to the chest piece.
let hose = CGMutablePath()
hose.move(to: CGPoint(x: 430, y: 520))
hose.addCurve(to: CGPoint(x: 660, y: 250), control1: CGPoint(x: 430, y: 300), control2: CGPoint(x: 560, y: 230))
hose.addCurve(to: CGPoint(x: 690, y: 320), control1: CGPoint(x: 690, y: 260), control2: CGPoint(x: 700, y: 290))

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: shadow)
ctx.setStrokeColor(white)
ctx.setLineWidth(tube)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.addPath(headset)
ctx.addPath(hose)
ctx.strokePath()
// Earpieces.
for p in [CGPoint(x: 300, y: 790), CGPoint(x: 560, y: 790)] {
    ctx.addEllipse(in: CGRect(x: p.x - 38, y: p.y - 38, width: 76, height: 76))
}
ctx.setFillColor(white)
ctx.fillPath()
// Chest piece: a ring around a mint disc.
let chest = CGPoint(x: 690, y: 410)
ctx.addEllipse(in: CGRect(x: chest.x - 118, y: chest.y - 118, width: 236, height: 236))
ctx.fillPath()
ctx.restoreGState()

let disc = CGGradient(colorsSpace: space, colors: [color(0.55, 0.95, 0.75), color(0.08, 0.55, 0.42)] as CFArray, locations: [0, 1])!
ctx.saveGState()
ctx.addEllipse(in: CGRect(x: chest.x - 78, y: chest.y - 78, width: 156, height: 156))
ctx.clip()
ctx.drawLinearGradient(disc, start: CGPoint(x: chest.x, y: chest.y + 78), end: CGPoint(x: chest.x, y: chest.y - 78), options: [])
// A tiny heartbeat on the disc.
ctx.setStrokeColor(white)
ctx.setLineWidth(14)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.addLines(between: [(-62, 0), (-26, 0), (-12, 28), (6, -34), (22, 14), (32, 0), (62, 0)]
    .map { CGPoint(x: chest.x + $0.0, y: chest.y + $0.1) })
ctx.strokePath()
ctx.restoreGState()

/// Four-point sparkle built from quadratic curves.
func sparkle(center c: CGPoint, radius r: CGFloat, pinch: CGFloat = 0.18) -> CGPath {
    let p = CGMutablePath()
    let pts = [CGPoint(x: c.x, y: c.y + r), CGPoint(x: c.x + r, y: c.y), CGPoint(x: c.x, y: c.y - r), CGPoint(x: c.x - r, y: c.y)]
    p.move(to: pts[0])
    for i in 0..<4 {
        let next = pts[(i + 1) % 4]
        let ctrl = CGPoint(x: c.x + (pts[i].x - c.x + next.x - c.x) * pinch, y: c.y + (pts[i].y - c.y + next.y - c.y) * pinch)
        p.addQuadCurve(to: next, control: ctrl)
    }
    p.closeSubpath()
    return p
}

for (c, r) in [(CGPoint(x: 780, y: 720), CGFloat(78)), (CGPoint(x: 690, y: 820), CGFloat(40))] {
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 22, color: shadow)
    ctx.addPath(sparkle(center: c, radius: r))
    ctx.setFillColor(white)
    ctx.fillPath()
    ctx.restoreGState()
}

// Top highlight for depth.
ctx.saveGState()
ctx.addPath(squircle)
ctx.clip()
let sheen = CGGradient(colorsSpace: space, colors: [color(1, 1, 1, 0.20), color(1, 1, 1, 0)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(sheen, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 600), options: [])
ctx.restoreGState()

let image = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("Wrote \(out)")
