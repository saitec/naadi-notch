//
//  Sphere.swift
//  NaadiUI
//
//  The nine grahas as lit spheres. The Moon's light comes from the real
//  Sun-Moon angle, so its phase and crater shadows are right. Rahu and Ketu are
//  the points where eclipses happen, so they are drawn as eclipses.
//  Drag to turn one; it swings back.
//

import NaadiKit
import SwiftUI

public struct Sphere: View {
    let graha: Graha
    let elongation: Double
    /// The Moon starts as a wireframe and turns solid.
    var arrives: Bool
    var stars: Bool
    @State private var lean = CGPoint.zero

    public init(_ graha: Graha = .moon, elongation: Double = 110, arrives: Bool = false, stars: Bool = true) {
        (self.graha, self.elongation, self.arrives, self.stars) = (graha, elongation, arrives, stars)
    }

    public var body: some View {
        GeometryReader { geo in
            let side = max(min(geo.size.width, geo.size.height), 1)
            Group {
                if Renderer.shared != nil { surface }
                else if graha == .moon { MoonDisc(elongation: elongation).padding(side * 0.1) }
                else { Circle().fill(Color(graha.colour)).padding(side * 0.05) }
            }
            .contentShape(Circle()).background { Touchable(name: "sphere") }
            .onContinuousHover { phase in
                if case .active(let p) = phase {
                    lean = CGPoint(x: (p.x - geo.size.width / 2) / side * 0.6, y: (geo.size.height / 2 - p.y) / side * 0.45)
                } else { lean = .zero }
            }
            .gesture(DragGesture(minimumDistance: 2)
                .onChanged { lean = CGPoint(x: $0.translation.width / side * 2.4, y: -$0.translation.height / side * 2.4) }
                .onEnded { _ in lean = .zero })
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(graha == .moon ? "Moon, \(Int((1 - cos(elongation * .pi / 180)) * 50)) percent lit" : graha.english)
    }

    private var surface: some View {
        let e = elongation * .pi / 180, x = Float(lean.x), y = Float(lean.y)
        return graha == .moon
            ? Shaded(shader: .moon, inputs: Inputs(a: SIMD4(Float(cos(e)), Float(sin(e)), x, y), b: SIMD4(0.91, 0.71, 0.31, 1), c: SIMD4(arrives ? 1 : 0, stars ? 1 : 0, 0, 0)),
                     rate: 7, runsFor: arrives ? 2.8 : 0)
            : Shaded(shader: .planet, inputs: Inputs(a: SIMD4(Float(graha.rawValue), 0, x, y)), rate: 7)
    }
}

private struct BirthMoonKey: EnvironmentKey { static let defaultValue = 110.0 }
extension EnvironmentValues {
    /// How far the Moon stood from the Sun at birth, for every small Moon drawn without a date of its own.
    var birthMoon: Double {
        get { self[BirthMoonKey.self] }
        set { self[BirthMoonKey.self] = newValue }
    }
}

extension BirthChart {
    var moonAngle: Double { (longitudes[.moon]! - longitudes[.sun]! + 360).truncatingRemainder(dividingBy: 360) }
}

/// A small sphere drawn once and kept as a picture. For charts and marks.
struct SmallSphere: View {
    let graha: Graha
    /// The Moon's angle from the Sun. Left out, it is the Moon of the chart being read.
    var elongation: Double?
    let size: CGFloat
    @Environment(\.birthMoon) private var birthMoon

    var body: some View {
        // The drawings leave room in their frame for glow, stars and rings.
        // A small Saturn is measured across its rings, so it keeps to its place in a list.
        let frame = size / (graha == .saturn ? (size > 48 ? 0.56 : 0.80) : graha == .sun ? 0.72 : 0.80)
        Sphere(graha, elongation: elongation ?? birthMoon).environment(\.naadiStill, true)
            .frame(width: frame, height: frame).frame(width: size, height: size)
            .allowsHitTesting(false)
    }
}
