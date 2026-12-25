//
//  Cosmos.swift
//  NaadiUI
//
//  The one sky behind the whole of setup. Each step flies to another part of
//  it, and near things shift more than far things as the pointer moves.
//

import NaadiKit
import SwiftUI

struct Cosmos: View {
    let step: NaadiOnboarding.Step
    /// The Moon on the birthday, 0 new to 180 full.
    let elongation: Double
    /// Hour of birth, once typed.
    let hour: Double?
    /// The planets' places at birth, for the last screen.
    let longitudes: [Graha: Double]?
    let gaze: CGPoint

    @State private var arrived = false
    @Environment(\.naadiStill) private var still
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Where something hangs: points from the middle of the window, and size against the window's width.
    private struct Pose { var x: CGFloat, y: CGFloat, size: CGFloat, dim = 1.0 }
    private static let side: CGFloat = 520

    var body: some View {
        ZStack {
            sky
            ForEach(0..<3, id: \.self) { layer in
                Stars(seed: UInt64(layer + 1), count: [150, 70, 24][layer], size: [0.7, 1.1, 1.7][layer])
                    .offset(x: -CGFloat(step.rawValue) * [14, 34, 70][layer] + gaze.x * [3, 7, 14][layer], y: gaze.y * [3, 7, 14][layer])
                    .opacity(isDay ? 0.15 : step == .hello || step == .star ? 1 : 0.55)
            }
            if step == .star, longitudes != nil {
                Circle().stroke(.white.opacity(0.14), lineWidth: 1).frame(width: 2 * Self.orbit, height: 2 * Self.orbit).offset(y: Self.orbitY).transition(.opacity)
            }
            ForEach([Graha.jupiter, .mars, .saturn, .venus, .mercury, .rahu, .ketu, .sun], id: \.self) { graha in
                hang(pose(graha), depth: graha == .sun ? 16 : 26) {
                    Sphere(graha).environment(\.naadiStill, true)
                }
            }
            hang(pose(.moon), depth: 18) { Sphere(elongation: elongation, arrives: step == .hello, stars: false) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .animation(reduceMotion ? nil : .smooth(duration: 1.3), value: step)
        .animation(.smooth(duration: 0.9), value: hour)
        .animation(.smooth(duration: 0.7), value: gaze)
        .onAppear { withAnimation(.smooth(duration: 1.8).delay(1.2)) { arrived = true } }
        .accessibilityHidden(true)
    }

    private func hang(_ pose: Pose, depth: CGFloat, @ViewBuilder _ content: () -> some View) -> some View {
        content().frame(width: Self.side, height: Self.side)
            .scaleEffect(pose.size)
            .offset(x: pose.x + gaze.x * depth * pose.size, y: pose.y + gaze.y * depth * pose.size)
            .opacity(pose.dim)
    }

    private var isDay: Bool { step == .time && hour.map { (7..<17).contains($0) } == true }

    /// Flat, by the hour of birth: night, dawn or dusk, day.
    private var sky: some View {
        let space = Color(red: 0.025, green: 0.027, blue: 0.045)
        guard step == .time, let hour else { return space }
        if isDay { return Color(red: 0.10, green: 0.27, blue: 0.45) }
        return (5..<7).contains(hour) || (17..<19).contains(hour) ? Color(red: 0.30, green: 0.11, blue: 0.13) : space
    }

    // MARK: Where things are

    static let orbit: CGFloat = 166
    static let orbitY: CGFloat = -138

    /// The path a light takes across the birth-time screen: up on the left, down on the right.
    private func arc(_ part: Double) -> (x: CGFloat, y: CGFloat) {
        (-cos(part * .pi) * 140, 66 - sin(part * .pi) * 72)
    }

    private func pose(_ graha: Graha) -> Pose {
        let hour = hour ?? 12, sunUp = (6..<18).contains(hour)
        var pose: Pose = switch (step, graha) {
        case (.hello, .moon): Pose(x: -14, y: -72, size: 0.94)
        case (.hello, .jupiter): Pose(x: -196, y: -262, size: 0.16)
        case (.hello, .saturn): Pose(x: 165, y: 165, size: 0.46)
        case (.hello, .mars): Pose(x: -222, y: 62, size: 0.07)
        case (.hello, .venus): Pose(x: 226, y: -196, size: 0.05)

        case (.tour, .moon): Pose(x: 200, y: -168, size: 0.36)
        case (.tour, .jupiter): Pose(x: -330, y: -90, size: 0.55)
        case (.tour, .mars): Pose(x: 236, y: 150, size: 0.10)

        case (.date, .moon): Pose(x: 0, y: 18, size: 0.64)
        case (.date, .saturn): Pose(x: 205, y: -165, size: 0.28)
        case (.date, .mars): Pose(x: -215, y: 120, size: 0.08)

        case (.time, .sun): sunUp ? Pose(x: arc((hour - 6) / 12).x, y: arc((hour - 6) / 12).y, size: 0.42) : Pose(x: 0, y: 560, size: 0.62)
        case (.time, .moon): sunUp ? Pose(x: 0, y: 560, size: 0.5)
            : Pose(x: arc((hour + (hour < 12 ? 6 : -18)) / 12).x, y: arc((hour + (hour < 12 ? 6 : -18)) / 12).y, size: 0.40)

        case (.star, .moon): Pose(x: 0, y: Self.orbitY, size: 0.46)
        case (.star, _): around(graha)

        // Waiting beyond the edge, on the side it will come in from.
        case (_, .sun): Pose(x: 0, y: step.rawValue < NaadiOnboarding.Step.time.rawValue ? 640 : -640, size: 0.62)
        case (.place, .moon): Pose(x: -500, y: -200, size: 0.5)
        default: Pose(x: step.rawValue < 3 ? 420 : -420, y: CGFloat(graha.rawValue * 90 - 360), size: 0.2)
        }
        if step == .hello, graha != .moon, !arrived, !still { pose.dim = 0 }
        return pose
    }

    /// On the ring at its real longitude, nudged off any neighbour it would cover.
    private func around(_ graha: Graha) -> Pose {
        guard let longitudes else { return Pose(x: 0, y: -500, size: 0.1) }
        var last = -100.0, spots: [Graha: Double] = [:]
        for (one, longitude) in longitudes.filter({ $0.key != .moon }).sorted(by: { $0.value < $1.value }) {
            last = max(longitude, last + 14)
            spots[one] = last
        }
        let angle = (spots[graha] ?? 0) * .pi / 180
        return Pose(x: -cos(angle) * Self.orbit, y: Self.orbitY + sin(angle) * Self.orbit, size: graha == .saturn ? 0.13 : 0.078)
    }
}

/// Fixed points of light, the same every time.
private struct Stars: View {
    let seed: UInt64
    let count: Int
    let size: CGFloat

    var body: some View {
        Canvas { context, area in
            var state = seed &* 0x9E3779B97F4A7C15
            func next() -> CGFloat {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((state >> 33) % 10_000) / 10_000
            }
            for _ in 0..<count {
                let x = next() * area.width, y = next() * area.height, light = 0.25 + 0.7 * next()
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2 * size, height: 2 * size)), with: .color(.white.opacity(light)))
            }
        }
        // Wide enough to slide sideways through every step.
        .frame(width: 1100, height: 760)
    }
}
