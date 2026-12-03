import AppKit

guard CommandLine.arguments.count == 2 else { fatalError("Pass an output PNG path") }
let size = NSSize(width: 720, height: 440)
let image = NSImage(size: size)
image.lockFocus()
NSColor(calibratedRed: 0.065, green: 0.055, blue: 0.085, alpha: 1).setFill()
NSBezierPath(rect: NSRect(origin: .zero, size: size)).fill()
let glow = NSGradient(colors: [NSColor(calibratedRed: 0.28, green: 0.20, blue: 0.39, alpha: 0.65), NSColor.clear])!
glow.draw(in: NSBezierPath(ovalIn: NSRect(x: -150, y: 20, width: 750, height: 650)), relativeCenterPosition: NSPoint(x: 0, y: 0))
func text(_ value: String, y: CGFloat, size: CGFloat, color: NSColor, weight: NSFont.Weight = .regular) {
    let paragraph = NSMutableParagraphStyle(); paragraph.alignment = .center
    (value as NSString).draw(in: NSRect(x: 30, y: y, width: 660, height: 50), withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: paragraph])
}
text("NEWTV1  /  FOR YOUR MAC", y: 369, size: 11, color: NSColor(calibratedRed: 0.75, green: 0.65, blue: 0.88, alpha: 1), weight: .semibold)
text("One drag. A little superpower.", y: 321, size: 28, color: .white, weight: .semibold)
text("Drag Newtv1 into Applications to install.", y: 289, size: 14, color: .white.withAlphaComponent(0.58))
let arrow = NSBezierPath(); arrow.move(to: NSPoint(x: 330, y: 227)); arrow.line(to: NSPoint(x: 390, y: 227))
arrow.move(to: NSPoint(x: 378, y: 239)); arrow.line(to: NSPoint(x: 390, y: 227)); arrow.line(to: NSPoint(x: 378, y: 215))
arrow.lineWidth = 2.5; arrow.lineCapStyle = .round; NSColor.white.withAlphaComponent(0.6).setStroke(); arrow.stroke()
text("Then open Newtv1 from Applications.", y: 99, size: 14, color: .white.withAlphaComponent(0.75))
text("Eject this disk image after installation.", y: 73, size: 11, color: .white.withAlphaComponent(0.4))
image.unlockFocus()
guard let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff), let data = bitmap.representation(using: .png, properties: [:]) else { fatalError("Cannot render background") }
try data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
