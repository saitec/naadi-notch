// Writes the words on the installer's wall, at 1x and 2x.
//   python design/installer_wall.py wall.png 1440 80
//   swiftc background.swift -o draw && ./draw wall.png <out folder>
//   tiffutil -cathidpicheck background.png background@2x.png -out .background/background.tiff
import AppKit

let size = NSSize(width: 720, height: 460), middle = 560.0
let wall = NSImage(contentsOfFile: CommandLine.arguments[1])!, out = URL(fileURLWithPath: CommandLine.arguments[2])

func write(_ text: String, _ font: NSFont, _ white: Double, top: Double, tight: Double = 0) {
    let line = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor(white: white, alpha: 1), .kern: tight])
    let wide = line.size().width
    precondition(middle + wide / 2 < size.width - 12, "\(text) runs off the window")
    line.draw(at: NSPoint(x: middle - wide / 2, y: size.height - top - line.size().height))
}

for scale in [1, 2] {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 720 * scale, pixelsHigh: 460 * scale, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = size
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.imageInterpolation = .high
    wall.draw(in: NSRect(origin: .zero, size: size))
    write("Bring the sky in", .systemFont(ofSize: 29, weight: .bold), 0.08, top: 58, tight: -0.6)
    write("Drag Naadi Notch into Applications.", .systemFont(ofSize: 14, weight: .medium), 0.36, top: 98)
    write("If macOS blocks it the first time, open System", .systemFont(ofSize: 11, weight: .medium), 0.45, top: 396)
    write("Settings, Privacy & Security, and press Open Anyway.", .systemFont(ofSize: 11, weight: .medium), 0.45, top: 412)
    try! rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(scale == 1 ? "background.png" : "background@2x.png"))
}
