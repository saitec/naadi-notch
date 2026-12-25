//
//  Ink.swift
//  NaadiUI
//

import NaadiKit
import SwiftUI

/// The same quiet set as Gibbon: white on black at three strengths, one wash for
/// every surface, the Mac's own accent for what to press, and its red, orange and
/// green for how things are going. Colour otherwise belongs to the planets.
public enum Ink {
    static let words = Color.white.opacity(0.92)
    static let soft = Color.white.opacity(0.55)
    static let line = Color.white.opacity(0.22)
    static let wash = Color.white.opacity(0.08)
    /// The wash made solid, for cards with something behind them.
    static let card = Color(red: 0.135, green: 0.135, blue: 0.15).opacity(0.92)
    static let panel = Color(red: 0.118, green: 0.118, blue: 0.118)
    static let accent = Color(nsColor: .controlAccentColor)
    static let good = Color(nsColor: .systemGreen)
    static let mild = Color(nsColor: .systemOrange)
    static let bad = Color(nsColor: .systemRed)
}

extension Font {
    /// Rozha One (SIL OFL): a high-contrast Devanagari display face with a
    /// matching Latin. Used for every large word.
    static func display(_ size: CGFloat) -> Font {
        _ = DisplayFace.registered
        return .custom("RozhaOne-Regular", fixedSize: size)
    }
}

private enum DisplayFace {
    static let registered: Bool = {
        let file = "RozhaOne-Regular.ttf", bundle = "NaadiKit_NaadiUI.bundle"
        // Same lookup as the ephemeris files: `Bundle.module` misses
        // Contents/Resources in a hand-assembled app and then traps.
        let roots = [Bundle.main.resourceURL, Bundle.main.bundleURL].compactMap { $0?.appendingPathComponent(bundle) }
        let found = roots.flatMap { [$0.appendingPathComponent(file), $0.appendingPathComponent("Contents/Resources/" + file)] }
            .first { FileManager.default.fileExists(atPath: $0.path) }
        guard let url = found ?? Bundle.module.url(forResource: "RozhaOne-Regular", withExtension: "ttf") else { return false }
        return CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }()
}

extension Color {
    init(_ colour: DayColour) {
        self.init(red: Double(colour.hex >> 16 & 255) / 255, green: Double(colour.hex >> 8 & 255) / 255, blue: Double(colour.hex & 255) / 255)
    }
}

extension Panchang {
    /// Sun to Moon angle at `date`, 0 = new, 180 = full.
    func elongation(at date: Date) -> Double {
        let span = Panchang.current(tithis, at: date)
        let part = date.timeIntervalSince(span.start) / span.end.timeIntervalSince(span.start)
        return (Double(span.index) + min(max(part, 0), 1)) * 12
    }
}

/// The small, flat Moon for the closed notch, drawn from the real elongation.
public struct MoonDisc: View {
    let elongation: Double

    public init(elongation: Double) { self.elongation = elongation }

    public var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let disc = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r))
            context.fill(disc, with: .color(Color(white: 0.17)))
            let waxing = elongation < 180
            let side: CGFloat = waxing ? 1 : -1
            let edge = CGFloat(cos(elongation * .pi / 180))
            var lit = Path()
            let steps = 48
            for i in 0...steps {
                let y = -cos(.pi * CGFloat(i) / CGFloat(steps))
                let point = CGPoint(x: center.x + side * r * sqrt(max(0, 1 - y * y)), y: center.y + r * y)
                i == 0 ? lit.move(to: point) : lit.addLine(to: point)
            }
            for i in (0...steps).reversed() {
                let y = -cos(.pi * CGFloat(i) / CGFloat(steps))
                lit.addLine(to: CGPoint(x: center.x + side * edge * r * sqrt(max(0, 1 - y * y)), y: center.y + r * y))
            }
            lit.closeSubpath()
            context.fill(lit, with: .color(Color(red: 0.95, green: 0.90, blue: 0.80)))
        }
        .accessibilityLabel("Moon, \(Int((1 - cos(elongation * .pi / 180)) * 50)) percent lit")
    }
}

extension Muhurta.Kind {
    /// The few windows people plan around.
    var isOnDial: Bool { [.rahu, .bhadra, .abhijit, .amrit].contains(self) }
}
