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

    var body: some View {
        GeometryReader { space in scene(Room(space.size, step)) }
            .animation(reduceMotion ? nil : .smooth(duration: 1.1), value: step)
            .animation(.smooth(duration: 0.9), value: hour)
            .animation(.smooth(duration: 0.7), value: gaze)
            .onAppear { withAnimation(.smooth(duration: 1.6).delay(0.5)) { arrived = true } }
            .accessibilityHidden(true)
    }

    /// The screen, measured so the sky fills it: everything below is placed on
    /// a 1300 by 820 stage and scaled. After hello the questions take the left,
    /// so the sky's middle moves right.
    private struct Room {
        let size: CGSize, k: CGFloat, shift: CGFloat
        /// Just past the edges, in stage points.
        var out: CGFloat { (size.width / 2 + shift) / k + 330 }
        var down: CGFloat { size.height / 2 / k + 330 }

        init(_ size: CGSize, _ step: NaadiOnboarding.Step) {
            self.size = size
            k = max(min(size.width / 1300, size.height / 820), 0.5)
            shift = step == .hello ? 0 : size.width * 0.22
        }
    }

    private func scene(_ room: Room) -> some View {
        ZStack {
            sky
            ForEach(0..<3, id: \.self) { layer in
                Stars(seed: UInt64(layer + 1), count: [420, 180, 60][layer], size: [0.7, 1.1, 1.7][layer], area: CGSize(width: room.size.width * 1.5, height: room.size.height * 1.15))
                    .offset(x: -CGFloat(step.rawValue) * [14, 34, 70][layer] + gaze.x * [3, 7, 14][layer], y: gaze.y * [3, 7, 14][layer])
                    .opacity(isDay ? 0.15 : step == .hello || step == .star ? 1 : 0.55)
            }
            if step == .star, longitudes != nil {
                Circle().stroke(.white.opacity(0.14), lineWidth: 1).frame(width: 2 * Self.orbit * room.k, height: 2 * Self.orbit * room.k).offset(x: room.shift).transition(.opacity)
            }
            ForEach([Graha.jupiter, .mars, .saturn, .venus, .mercury, .rahu, .ketu, .sun], id: \.self) { graha in
                hang(pose(graha, room), largest: Self.largest[graha] ?? 0.2, depth: graha == .sun ? 16 : 26, room) {
                    Sphere(graha).environment(\.naadiStill, true)
                }
            }
            hang(pose(.moon, room), largest: 0.9, depth: 18, room) { Sphere(elongation: elongation, arrives: step == .hello, stars: false) }
        }
        .frame(width: room.size.width, height: room.size.height)
        .clipped()
    }

    /// How big each one ever gets. It is drawn once at that size and only scaled after.
    private static let largest: [Graha: CGFloat] = [.jupiter: 0.24, .saturn: 0.46, .sun: 0.62]

    private func hang(_ pose: Pose, largest: CGFloat, depth: CGFloat, _ room: Room, @ViewBuilder _ content: () -> some View) -> some View {
        content().frame(width: 520 * room.k * largest, height: 520 * room.k * largest)
            .scaleEffect(pose.size / largest)
            .offset(x: room.shift + (pose.x + gaze.x * depth * pose.size) * room.k, y: (pose.y + gaze.y * depth * pose.size) * room.k)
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

    static let orbit: CGFloat = 270

    /// The path a light takes across the birth-time screen: up on the left, down on the right.
    private func arc(_ part: Double) -> (x: CGFloat, y: CGFloat) {
        (-cos(part * .pi) * 250, 190 - sin(part * .pi) * 290)
    }

    private func pose(_ graha: Graha, _ room: Room) -> Pose {
        let hour = hour ?? 12, sunUp = (6..<18).contains(hour)
        var pose: Pose = switch (step, graha) {
        case (.hello, .moon): Pose(x: 0, y: -120, size: 0.86)
        case (.hello, .jupiter): Pose(x: -430, y: -210, size: 0.22)
        case (.hello, .saturn): Pose(x: 455, y: 40, size: 0.46)
        case (.hello, .mars): Pose(x: -330, y: 60, size: 0.08)
        case (.hello, .venus): Pose(x: 330, y: -270, size: 0.06)

        case (.tour, .moon): Pose(x: 110, y: -110, size: 0.66)
        case (.tour, .jupiter): Pose(x: 270, y: 200, size: 0.24)
        case (.tour, .mars): Pose(x: 20, y: 250, size: 0.09)

        case (.date, .moon): Pose(x: 0, y: 0, size: 0.90)
        case (.date, .saturn): Pose(x: 270, y: -240, size: 0.26)
        case (.date, .mars): Pose(x: -230, y: 230, size: 0.08)

        case (.time, .sun): sunUp ? Pose(x: arc((hour - 6) / 12).x, y: arc((hour - 6) / 12).y, size: 0.60) : Pose(x: 0, y: room.down, size: 0.62)
        case (.time, .moon): sunUp ? Pose(x: 0, y: room.down, size: 0.5)
            : Pose(x: arc((hour + (hour < 12 ? 6 : -18)) / 12).x, y: arc((hour + (hour < 12 ? 6 : -18)) / 12).y, size: 0.60)

        case (.star, .moon): Pose(x: 0, y: 0, size: 0.72)
        case (.star, _): around(graha, room)

        // Waiting beyond the edge, on the side it will come in from.
        case (_, .sun): Pose(x: 0, y: step.rawValue < NaadiOnboarding.Step.time.rawValue ? room.down : -room.down, size: 0.62)
        case (.place, .moon): Pose(x: -room.out, y: -200, size: 0.5)
        default: Pose(x: step.rawValue < 3 ? room.out : -room.out, y: CGFloat(graha.rawValue * 90 - 360), size: 0.2)
        }
        if step == .hello, graha != .moon, !arrived, !still { pose.dim = 0 }
        return pose
    }

    /// On the ring at its real longitude, nudged off any neighbour it would cover.
    private func around(_ graha: Graha, _ room: Room) -> Pose {
        guard let longitudes else { return Pose(x: 0, y: -room.down, size: 0.1) }
        var last = -100.0, spots: [Graha: Double] = [:]
        for (one, longitude) in longitudes.filter({ $0.key != .moon }).sorted(by: { $0.value < $1.value }) {
            last = max(longitude, last + 14)
            spots[one] = last
        }
        let angle = (spots[graha] ?? 0) * .pi / 180
        return Pose(x: -cos(angle) * Self.orbit, y: sin(angle) * Self.orbit, size: graha == .saturn ? 0.19 : 0.115)
    }
}

/// Fixed points of light, the same every time.
private struct Stars: View {
    let seed: UInt64
    let count: Int
    let size: CGFloat
    /// Wide enough to slide sideways through every step.
    let area: CGSize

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
        .frame(width: area.width, height: area.height)
    }
}
