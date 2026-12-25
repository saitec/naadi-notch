//
//  LiveMoon.swift
//  NaadiUI
//
//  A lit Moon. The light comes from the real Sun-Moon angle, so the phase, the
//  crater shadows and the dark side are right. Drag to turn it; it swings back.
//

import NaadiKit
import SwiftUI

public struct LiveMoon: View {
    let elongation: Double
    var glow: Color
    /// Starts as a wireframe and turns solid.
    var arrives: Bool
    @State private var lean = CGPoint.zero

    public init(elongation: Double, glow: Color = Ink.gold, arrives: Bool = false) {
        (self.elongation, self.glow, self.arrives) = (elongation, glow, arrives)
    }

    public var body: some View {
        GeometryReader { geo in
            let side = max(min(geo.size.width, geo.size.height), 1)
            Group {
                if Renderer.shared == nil { MoonDisc(elongation: elongation).padding(side * 0.1) } else { surface }
            }
            .contentShape(Circle())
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
        .accessibilityLabel("Moon, \(Int((1 - cos(elongation * .pi / 180)) * 50)) percent lit")
    }

    private var surface: some View {
        let e = elongation * .pi / 180
        return Shaded(shader: .moon, inputs: Inputs(a: SIMD4(Float(cos(e)), Float(sin(e)), Float(lean.x), Float(lean.y)), b: glow.vector,
                                                    c: SIMD4(arrives ? 1 : 0, 0, 0, 0)), rate: 7, runsFor: arrives ? 2.8 : 0)
    }
}
