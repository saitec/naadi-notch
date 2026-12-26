// Cuts the render to Apple's icon shape and writes every size the app needs.
//   swiftc design/finish_icon.swift -o finish && ./finish render.png boringNotch/Assets.xcassets
import AppKit
import SwiftUI

let render = NSImage(contentsOfFile: CommandLine.arguments[1])!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
let assets = URL(fileURLWithPath: CommandLine.arguments[2])

func icon(_ pixels: Int) -> Data {
    let side = CGFloat(pixels), k = side / 1024
    let c = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.interpolationQuality = .high
    c.addPath(RoundedRectangle(cornerRadius: 185 * k, style: .continuous).path(in: CGRect(x: 100 * k, y: 100 * k, width: 824 * k, height: 824 * k)).cgPath)
    c.clip()
    c.draw(render, in: CGRect(x: 0, y: 0, width: side, height: side))
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}

struct Catalog: Decodable { struct Image: Decodable { let filename: String?, scale: String?, size: String? }; let images: [Image] }
let set = assets.appendingPathComponent("AppIcon.appiconset")
for image in try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: set.appendingPathComponent("Contents.json"))).images {
    let points = Int(image.size!.split(separator: "x")[0])!, scale = Int(image.scale!.prefix(1))!
    try icon(points * scale).write(to: set.appendingPathComponent(image.filename!))
}
try icon(512).write(to: assets.appendingPathComponent("logo2.imageset/BoringNotch icon.png"))
