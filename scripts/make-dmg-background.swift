// Draws the DMG window background (660×470 pt, a little taller than the window's content so no edge shows) at the given scale, in Spruce's colours, with the Spruce icon
// beside the title so people can see what they're installing. It is light because Finder draws icon names in
// dark text on a window background picture.
// Usage: swift scripts/make-dmg-background.swift <output.png> <scale> <icon.png>
// Icon centres used by build-dmg.sh: Spruce (170,180), Applications (490,180), Uninstall (330,355).
import AppKit

let out = CommandLine.arguments[1]
let scale = CGFloat(Double(CommandLine.arguments[2]) ?? 1)
let icon = NSImage(contentsOfFile: CommandLine.arguments[3])!
let W: CGFloat = 660, H: CGFloat = 470

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * scale), pixelsHigh: Int(H * scale),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: W, height: H)  // points, so Finder treats the 2x file as Retina
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSGraphicsContext.current!.imageInterpolation = .high

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r, green: g, blue: b, alpha: a)
}
/// Converts a top-left based y (as Finder uses) to AppKit's bottom-left.
func y(_ top: CGFloat) -> CGFloat { H - top }

func attributed(_ s: String, size: CGFloat, weight: NSFont.Weight, color: NSColor) -> NSAttributedString {
    NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color])
}
func text(_ s: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, centreY: CGFloat) {
    let a = attributed(s, size: size, weight: weight, color: color)
    let sz = a.size()
    a.draw(at: NSPoint(x: (W - sz.width) / 2, y: y(centreY) - sz.height / 2))
}

let spruce = rgb(0.03, 0.30, 0.22)        // Spruce's deep green
let leaf = rgb(0.10, 0.62, 0.42)          // arrow

// Pale mint to white, with a soft mint glow in the top right.
NSGradient(colors: [rgb(0.86, 0.96, 0.91), rgb(0.99, 1.0, 0.995)], atLocations: [0, 1], colorSpace: .sRGB)!
    .draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: -45)
let glowCentre = NSPoint(x: W - 40, y: H + 20)
NSGradient(colors: [rgb(0.30, 0.82, 0.55, 0.28), rgb(0.30, 0.82, 0.55, 0)], atLocations: [0, 1], colorSpace: .sRGB)!
    .draw(fromCenter: glowCentre, radius: 0, toCenter: glowCentre, radius: 300, options: [])

// Header: the Spruce icon, then "Install Spruce", centred together.
let title = attributed("Install Spruce", size: 24, weight: .bold, color: spruce)
let iconSide: CGFloat = 52, gap: CGFloat = 12
let titleSize = title.size()
let headerX = (W - (iconSide + gap + titleSize.width)) / 2
let headerY: CGFloat = 40
icon.draw(in: NSRect(x: headerX, y: y(headerY) - iconSide / 2, width: iconSide, height: iconSide))
title.draw(at: NSPoint(x: headerX + iconSide + gap, y: y(headerY) - titleSize.height / 2))
text("Drag Spruce into your Applications folder", size: 13, weight: .regular, color: rgb(0.18, 0.36, 0.29), centreY: 78)

// Arrow from the app to Applications.
let arrowY: CGFloat = 180
let arrow = NSBezierPath()
arrow.move(to: NSPoint(x: 250, y: y(arrowY)))
arrow.line(to: NSPoint(x: 398, y: y(arrowY)))
arrow.lineWidth = 5
arrow.lineCapStyle = .round
leaf.setStroke()
arrow.setLineDash([2, 11], count: 2, phase: 0)
arrow.stroke()
let head = NSBezierPath()
head.move(to: NSPoint(x: 412, y: y(arrowY)))
head.line(to: NSPoint(x: 394, y: y(arrowY - 12)))
head.line(to: NSPoint(x: 394, y: y(arrowY + 12)))
head.close()
leaf.setFill()
head.fill()

// Divider and uninstall section.
rgb(0.03, 0.30, 0.22, 0.14).setFill()
NSRect(x: 60, y: y(268), width: W - 120, height: 1).fill()
text("To remove Spruce later, open Uninstall Spruce", size: 11.5, weight: .regular,
     color: rgb(0.30, 0.42, 0.36), centreY: 285)

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
