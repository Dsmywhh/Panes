// Draws the Panes app icon (1024×1024 PNG) on the macOS icon grid (824 pt rounded square):
// a window split into a left half and two right quarters — the layouts Panes snaps windows into.
// Usage: swift make_icon.swift <out.png>
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
let space = CGColorSpaceCreateDeviceRGB()

func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
func rounded(_ r: CGRect, _ radius: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil) }

let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = rounded(body, 185)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: color(0x000000, 0.35))
ctx.addPath(bodyPath); ctx.setFillColor(color(0xD9465F)); ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addPath(bodyPath); ctx.clip()
let bg = CGGradient(colorsSpace: space, colors: [color(0xC2185B), color(0xF0565A), color(0xFFA24C)] as CFArray,
                    locations: [0, 0.55, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 280, y: 100), end: CGPoint(x: 744, y: 924),
                       options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
let hl = CGGradient(colorsSpace: space, colors: [color(0xFFFFFF, 0.22), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(hl, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 560), options: [])

// The window.
let win = CGRect(x: 222, y: 262, width: 580, height: 480)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: color(0x6B0F2A, 0.4))
ctx.addPath(rounded(win, 56)); ctx.setFillColor(color(0xFFFFFF)); ctx.fillPath()
ctx.restoreGState()
// Title-bar dots.
for (i, c) in ([0xFF5F57, 0xFEBC2E, 0x28C840] as [UInt32]).enumerated() {
    ctx.addEllipse(in: CGRect(x: win.minX + 40 + CGFloat(i) * 44, y: win.maxY - 66, width: 28, height: 28))
    ctx.setFillColor(color(c)); ctx.fillPath()
}
// Panes: left half, two right quarters.
let inner = CGRect(x: win.minX + 32, y: win.minY + 32, width: win.width - 64, height: win.height - 120)
let gap: CGFloat = 20
let leftPane = CGRect(x: inner.minX, y: inner.minY, width: (inner.width - gap) / 2, height: inner.height)
let rx = leftPane.maxX + gap, rw = inner.maxX - rx, rh = (inner.height - gap) / 2
let paneGrad = CGGradient(colorsSpace: space, colors: [color(0xF0565A), color(0xFF8A4C)] as CFArray, locations: [0, 1])!
ctx.saveGState()
ctx.addPath(rounded(leftPane, 28)); ctx.clip()
ctx.drawLinearGradient(paneGrad, start: CGPoint(x: leftPane.minX, y: leftPane.minY),
                       end: CGPoint(x: leftPane.maxX, y: leftPane.maxY), options: [])
ctx.restoreGState()
ctx.addPath(rounded(CGRect(x: rx, y: inner.minY + rh + gap, width: rw, height: rh), 28))
ctx.setFillColor(color(0xFFD9CF)); ctx.fillPath()
ctx.addPath(rounded(CGRect(x: rx, y: inner.minY, width: rw, height: rh), 28))
ctx.setFillColor(color(0xFFE9C9)); ctx.fillPath()
ctx.restoreGState()

ctx.addPath(bodyPath); ctx.setStrokeColor(color(0xFFFFFF, 0.18)); ctx.setLineWidth(3); ctx.strokePath()
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("wrote \(out)")
