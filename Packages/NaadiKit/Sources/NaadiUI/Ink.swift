//
//  Ink.swift
//  NaadiUI
//

import AppKit
import NaadiKit
import SwiftUI

/// White, then Apple's own dark-mode label and fill colours for words and surfaces, and the system green, orange, red and blue for what they say.
public enum Ink {
    public static let words = Color.white
    public static let soft = Color(nsColor: .secondaryLabelColor)
    public static let line = Color(nsColor: .tertiaryLabelColor)
    /// What a group of things sits on.
    public static let wash = Color.white.opacity(0.08)
    /// What can be pressed on a wash, the empty part of a gauge, and every hairline.
    public static let raised = Color.white.opacity(0.16)
    /// The wash made solid, for what covers something: a list over a field, a card in a fan, the face of a picture.
    static let card = Color(red: 0.118, green: 0.118, blue: 0.133)
    /// The dark in frosted glass.
    static let slab = Color(red: 0.082, green: 0.082, blue: 0.098)
    public static let page = Color(red: 0.027, green: 0.027, blue: 0.035)
    public static let accent = Color(nsColor: .systemBlue)
    /// Moonlight, for the Moon and nothing else.
    static let moon = Color(red: 0.93, green: 0.90, blue: 0.83)
    public static let good = Color(nsColor: .systemGreen)
    public static let mild = Color(nsColor: .systemOrange)
    public static let bad = Color(nsColor: .systemRed)
}

extension View {
    /// A lit thing: its own colour spilling softly onto the black around it.
    public func bloom(_ colour: Color, _ size: CGFloat = 8, _ strength: Double = 1) -> some View {
        shadow(color: colour.opacity(0.50 * strength), radius: size * 0.5).shadow(color: colour.opacity(0.28 * strength), radius: size * 1.8)
    }
}

extension Font {
    /// The large words. English is San Francisco. Tamil is set in Noto Serif Tamil Black, Hindi in Rozha One.
    /// Both are SIL OFL, and each keeps to its own script.
    static func display(_ size: CGFloat, _ tradition: Tradition) -> Font {
        if tradition.isPlain { return .system(size: size * 0.68, weight: .bold) }
        _ = DisplayFace.registered
        return .custom(tradition == .tamil ? "NaadiTamilDisplay" : "RozhaOne-Regular", fixedSize: tradition == .tamil ? size * 0.74 : size)
    }
}

/// A large word, in English, Tamil or Hindi. Tamil letters are wide, so it squeezes before it cuts.
public struct Word: View {
    let text: String
    let size: CGFloat
    @Environment(\.tradition) private var tradition

    public init(_ text: String, _ size: CGFloat) { (self.text, self.size) = (text, size) }

    public var body: some View {
        Text(text).font(.display(size, tradition)).tracking(tradition.isPlain ? size * -0.012 : 0).lineLimit(1).minimumScaleFactor(0.4)
    }
}

private struct TraditionKey: EnvironmentKey { static let defaultValue = Tradition.english }
extension EnvironmentValues {
    public var tradition: Tradition {
        get { self[TraditionKey.self] }
        set { self[TraditionKey.self] = newValue }
    }
}

private enum DisplayFace {
    static let registered: Bool = {
        for name in ["RozhaOne-Regular", "NaadiTamilDisplay"] {
            guard let url = Files.url(name, "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        return true
    }()
}

enum Files {
    /// Same lookup as the ephemeris files: `Bundle.module` misses
    /// Contents/Resources in a hand-assembled app and then traps.
    static func url(_ name: String, _ type: String) -> URL? {
        let file = name + "." + type, bundle = "NaadiKit_NaadiUI.bundle"
        let roots = [Bundle.main.resourceURL, Bundle.main.bundleURL].compactMap { $0?.appendingPathComponent(bundle) }
        return roots.flatMap { [$0.appendingPathComponent(file), $0.appendingPathComponent("Contents/Resources/" + file)] }
            .first { FileManager.default.fileExists(atPath: $0.path) } ?? Bundle.module.url(forResource: name, withExtension: type)
    }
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
