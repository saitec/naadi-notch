//
//  DayDial.swift
//  NaadiUI
//

import NaadiKit
import SwiftUI

enum Ink {
    static let ivory = Color(red: 0.95, green: 0.92, blue: 0.85)
    static let muted = Color(red: 0.68, green: 0.64, blue: 0.57)
    static let line = Color.white.opacity(0.12)
    static let gold = Color(red: 0.91, green: 0.71, blue: 0.31)
    static let vermilion = Color(red: 0.93, green: 0.39, blue: 0.29)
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

    /// Dial angle in degrees, clockwise from three o'clock. Sunrise sits on the
    /// left, the day arches over the top, sunset is on the right.
    func dialAngle(_ date: Date) -> Double {
        if date < sunset {
            return 180 + 180 * max(0, date.timeIntervalSince(sunrise) / sunset.timeIntervalSince(sunrise))
        }
        return 360 + 180 * min(1, date.timeIntervalSince(sunset) / nextSunrise.timeIntervalSince(sunset))
    }
}

/// The Moon as it looks tonight, drawn from the real elongation.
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
                let y = -1 + 2 * CGFloat(i) / CGFloat(steps)
                let point = CGPoint(x: center.x + side * r * sqrt(max(0, 1 - y * y)), y: center.y + r * y)
                i == 0 ? lit.move(to: point) : lit.addLine(to: point)
            }
            for i in (0...steps).reversed() {
                let y = -1 + 2 * CGFloat(i) / CGFloat(steps)
                lit.addLine(to: CGPoint(x: center.x + side * edge * r * sqrt(max(0, 1 - y * y)), y: center.y + r * y))
            }
            lit.closeSubpath()
            context.fill(lit, with: .linearGradient(Gradient(colors: [Color(red: 0.99, green: 0.96, blue: 0.88), Color(red: 0.86, green: 0.80, blue: 0.68)]),
                                                    startPoint: CGPoint(x: center.x, y: center.y - r), endPoint: CGPoint(x: center.x, y: center.y + r)))
        }
        .accessibilityLabel("Moon, \(Int((1 - cos(elongation * .pi / 180)) * 50)) percent lit")
    }
}

/// The whole day as one ring: gold windows help, red windows don't, and the
/// bead is now.
struct DayDial: View {
    let panchang: Panchang
    let now: Date

    var body: some View {
        ZStack {
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = min(size.width, size.height) / 2 - 5
                func arc(_ from: Double, _ to: Double, _ radius: CGFloat) -> Path {
                    Path { $0.addArc(center: center, radius: radius, startAngle: .degrees(from), endAngle: .degrees(to), clockwise: false) }
                }
                context.stroke(arc(180, 360, r), with: .color(.white.opacity(0.26)), style: StrokeStyle(lineWidth: 3))
                context.stroke(arc(0, 180, r), with: .color(.white.opacity(0.10)), style: StrokeStyle(lineWidth: 3))
                // Good first, so a clash reads as red.
                for muhurta in panchang.muhurtas.sorted(by: { $0.kind.isGood && !$1.kind.isGood }) where muhurta.kind.isOnDial {
                    let end = min(muhurta.window.end, panchang.nextSunrise)
                    context.stroke(arc(panchang.dialAngle(muhurta.window.start), panchang.dialAngle(end), r),
                                   with: .color(muhurta.kind.isGood ? Ink.gold : Ink.vermilion), style: StrokeStyle(lineWidth: 5))
                }
                // Horizon ticks at sunrise and sunset.
                for x in [center.x - r, center.x + r] {
                    context.stroke(Path { $0.move(to: CGPoint(x: x - 4, y: center.y)); $0.addLine(to: CGPoint(x: x + 4, y: center.y)) },
                                   with: .color(Ink.ivory.opacity(0.7)), lineWidth: 1)
                }
                let angle = panchang.dialAngle(now) * .pi / 180
                let bead = CGPoint(x: center.x + r * cos(angle), y: center.y + r * sin(angle))
                context.fill(Path(ellipseIn: CGRect(x: bead.x - 5, y: bead.y - 5, width: 10, height: 10)), with: .color(.black))
                context.fill(Path(ellipseIn: CGRect(x: bead.x - 3.5, y: bead.y - 3.5, width: 7, height: 7)), with: .color(Ink.ivory))
            }
            MoonDisc(elongation: panchang.elongation(at: now)).padding(19)
        }
        .accessibilityElement(children: .combine)
    }
}

extension Muhurta.Kind {
    /// The dial shows only what people plan around. The rest is under Timings.
    var isOnDial: Bool { [.rahu, .bhadra, .abhijit, .amrit].contains(self) }
}
