// Draws Resources/AppIcon.icns. Only needed if you change the icon:
//   swift scripts/make-icon.swift

import Cocoa

func draw(_ pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)

    let plate = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(starting: NSColor(white: 0.26, alpha: 1), ending: NSColor(white: 0.08, alpha: 1))!.draw(in: plate, angle: -90)
    plate.addClip()

    // The Touch Bar, running off the right edge as if it keeps scrolling.
    let bar = NSBezierPath(roundedRect: NSRect(x: 190, y: 382, width: 900, height: 260), xRadius: 74, yRadius: 74)
    NSColor.black.setFill(); bar.fill()
    NSColor(white: 1, alpha: 0.22).setStroke(); bar.lineWidth = 6; bar.stroke()

    NSColor.white.setFill()
    for (index, height) in [86, 158, 112].enumerated() {
        NSBezierPath(roundedRect: NSRect(x: 258 + index * 52, y: 512 - height / 2, width: 28, height: height), xRadius: 14, yRadius: 14).fill()
    }
    // A person, then the start of a line of text fading away.
    NSBezierPath(ovalIn: NSRect(x: 476, y: 518, width: 78, height: 78)).fill()
    let body = NSBezierPath()
    body.move(to: NSPoint(x: 447, y: 432))
    body.curve(to: NSPoint(x: 583, y: 432), controlPoint1: NSPoint(x: 447, y: 528), controlPoint2: NSPoint(x: 583, y: 528))
    body.close(); body.fill()
    let text = NSBezierPath(roundedRect: NSRect(x: 634, y: 482, width: 400, height: 60), xRadius: 30, yRadius: 30)
    NSGradient(starting: .white, ending: NSColor(white: 1, alpha: 0))!.draw(in: text, angle: 0)

    NSGraphicsContext.current = nil
    return rep.representation(using: .png, properties: [:])!
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let set = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
try? FileManager.default.removeItem(at: set)
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: set.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: set.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
try draw(256).write(to: root.appendingPathComponent("docs/icon.png"))
let tool = Process()
tool.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", set.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try tool.run()
tool.waitUntilExit()
print(tool.terminationStatus == 0 ? "Wrote Resources/AppIcon.icns" : "iconutil failed")
