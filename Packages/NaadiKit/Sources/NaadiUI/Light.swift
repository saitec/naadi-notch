//
//  Light.swift
//  NaadiUI
//
//  The wall behind everything: one planet's colour, as if its light fell across
//  silk. Each is worked out once, small, and stretched. After that it is only a
//  picture, so moving through the menu never draws it again.
//

import AppKit
import NaadiKit
import SwiftUI

extension Graha {
    /// Its light on a wall. Deep enough that white words read on all of it.
    var wall: SIMD3<Double> {
        let hex: UInt32 = [0xC4620A, 0x47699C, 0xA8301C, 0x2C7A63, 0xA65C38, 0xAE4F6B, 0x8F7020, 0x5A3F9E, 0x24697F][rawValue]
        return SIMD3(Double(hex >> 16 & 255), Double(hex >> 8 & 255), Double(hex & 255)) / 255
    }
    /// The same, darker: what shows for a moment while one light gives way to the next.
    var shade: Color { Color(red: wall.x * 0.6, green: wall.y * 0.6, blue: wall.z * 0.6) }
}

@MainActor
enum Wall {
    private static var kept: [Graha: CGImage] = [:]
    private static let wide = 320, tall = 208

    static func picture(_ graha: Graha) -> CGImage? {
        if let one = kept[graha] { return one }
        let one = draw(graha.wall)
        kept[graha] = one
        return one
    }

    private static func draw(_ tint: SIMD3<Double>) -> CGImage? {
        let black = SIMD3<Double>.zero, white = SIMD3<Double>(1, 1, 1)
        func mix(_ to: SIMD3<Double>, _ part: Double) -> SIMD3<Double> { tint + (to - tint) * part }
        let pools: [(at: SIMD2<Double>, colour: SIMD3<Double>)] = [
            (SIMD2(0.05, 0.00), mix(black, 0.66)), (SIMD2(0.88, 0.02), mix(black, 0.34)), (SIMD2(1.00, 0.95), mix(white, 0.14)),
            (SIMD2(0.16, 1.00), mix(black, 0.40)), (SIMD2(0.42, 0.52), tint),
        ]
        var bytes = [UInt8](repeating: 255, count: wide * tall * 4)
        var seed: UInt64 = 7
        for row in 0..<tall {
            let v = Double(row) / Double(tall - 1)
            for column in 0..<wide {
                let u = Double(column) / Double(wide - 1)
                // A slow bend, so no edge of colour runs straight.
                let at = SIMD2(u + 0.11 * sin(2 * .pi * (0.7 * v + 0.12)) + 0.03 * sin(2 * .pi * (1.6 * v + u)), v + 0.10 * sin(2 * .pi * (0.8 * u + 0.35)))
                var sum = SIMD3<Double>.zero, weight = 0.0
                for pool in pools {
                    let gap = at - pool.at, near = 1 / pow(gap.x * gap.x + gap.y * gap.y + 0.05, 1.6)
                    sum += pool.colour * near
                    weight += near
                }
                var colour = sum / weight
                // Two folds: sharp above, soft below.
                for (base, height, speed, light) in [(0.66, 0.10, 0.85, 0.11), (0.80, 0.07, 1.15, 0.07)] {
                    let drop = v - (base + height * sin(2 * .pi * (speed * u + base)))
                    colour += (white - colour) * light * (drop < 0 ? exp(drop / 0.012) : exp(-drop / 0.15)) * (0.35 + 0.65 * u)
                }
                // A grain finer than one step of colour, so the long blends don't band.
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                let grain = Double(seed >> 40 & 1023) / 1023 - 0.5
                let i = (row * wide + column) * 4
                for channel in 0..<3 { bytes[i + channel] = UInt8(min(max(colour[channel] * 255 + grain + 0.5, 0), 255)) }
            }
        }
        guard let data = CGDataProvider(data: Data(bytes) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: wide, height: tall, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: wide * 4, space: space,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// One planet's light, filling whatever it is behind.
struct Backdrop: View {
    let graha: Graha
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            graha.shade
            if let picture = Wall.picture(graha) {
                Image(decorative: picture, scale: 1).resizable().interpolation(.high).id(graha).transition(.opacity)
            }
        }
        .animation(reduceMotion ? nil : Glide.wash, value: graha)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}
