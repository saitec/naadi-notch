// Draws the installer window's backdrop, at 1x and 2x.
//   swiftc -O background.swift -o draw && ./draw <NaadiTamilDisplay.ttf> <out folder>
//   tiffutil -cathidpicheck background.png background@2x.png -out .background/background.tiff
import AppKit

let size = (w: 380.0, h: 540.0)
let font = URL(fileURLWithPath: CommandLine.arguments[1]), out = URL(fileURLWithPath: CommandLine.arguments[2])
CTFontManagerRegisterFontsForURL(font as CFURL, .process, nil)
let name = (CTFontManagerCreateFontDescriptorsFromURL(font as CFURL) as! [CTFontDescriptor]).first!

func ease(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
func mix(_ a: [Double], _ b: [Double], _ t: Double) -> [Double] { (0..<3).map { a[$0] + (b[$0] - a[$0]) * t } }

let paper = [1.0, 0.995, 0.98], saffron = [1.0, 0.62, 0.22], gold = [1.0, 0.86, 0.48]

for scale in [1, 2] {
    let w = Int(size.w) * scale, h = Int(size.h) * scale
    var noise = SystemRandomNumberGenerator()
    var pixels = [UInt8](repeating: 255, count: w * h * 4)
    for py in 0..<h {
        let y = (Double(py) + 0.5) / Double(scale)
        // Light pours in wide at the top and gathers on the Applications folder.
        let half = 165 - 118 * ease(150, 430, y)
        let strength = ease(40, 215, y) * (1 - ease(395, 462, y))
        for px in 0..<w {
            let u = abs((Double(px) + 0.5) / Double(scale) - size.w / 2) / half
            let sides = exp(-pow((u - 0.74) / 0.36, 2)) * strength, middle = exp(-pow(u / 0.72, 2)) * strength
            // Grain only where there is colour, so it reads as light and not as a smooth fill.
            let grain = Double.random(in: -0.11...0.11, using: &noise)
            let light = max(sides, middle)
            var c = mix(paper, gold, min(1, max(0, middle * 0.95 + grain * light)))
            c = mix(c, saffron, min(1, max(0, sides * 0.86 * (1 - middle * 0.35) + grain * light)))
            for i in 0..<3 { pixels[(py * w + px) * 4 + i] = UInt8(min(1, max(0, c[i])) * 255) }
        }
    }
    let context = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    context.scaleBy(x: CGFloat(scale), y: CGFloat(scale))

    let word = NSAttributedString(string: "நாடி", attributes: [.font: CTFontCreateWithFontDescriptor(name, 40, nil), .foregroundColor: NSColor(white: 0.1, alpha: 1)])
    let line = CTLineCreateWithAttributedString(word), wide = CTLineGetTypographicBounds(line, nil, nil, nil)
    context.textPosition = CGPoint(x: (size.w - wide) / 2, y: size.h - 74)
    CTLineDraw(line, context)

    // Three arrows, each a little brighter than the last.
    context.setLineWidth(5); context.setLineCap(.round); context.setLineJoin(.round)
    for (i, y) in [276.0, 303, 330].enumerated() {
        context.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.62 + 0.18 * Double(i)))
        context.move(to: CGPoint(x: size.w / 2 - 13, y: size.h - y))
        context.addLine(to: CGPoint(x: size.w / 2, y: size.h - y - 13))
        context.addLine(to: CGPoint(x: size.w / 2 + 13, y: size.h - y))
        context.strokePath()
    }
    let rep = NSBitmapImageRep(cgImage: context.makeImage()!)
    rep.size = NSSize(width: size.w, height: size.h)
    try! rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(scale == 1 ? "background.png" : "background@2x.png"))
}
