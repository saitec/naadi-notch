//
//  PetalWheel.swift
//  NaadiUI
//
//  Twelve houses as twelve petals. The dim petal is the room there is, the lit
//  part is how well supported the house is. They arrive as a ring of dots and
//  open. Pick one and the rest go dark.
//

import NaadiKit
import SwiftUI

extension House {
    /// Twelve hues, evenly round the circle.
    static func hue(_ number: Int, saturation: Double = 0.62, brightness: Double = 0.95) -> Color {
        Color(hue: (0.07 + Double(number - 1) / 12).truncatingRemainder(dividingBy: 1), saturation: saturation, brightness: brightness)
    }
    var colour: Color { Self.hue(number) }
    /// The whole page behind an open house.
    var room: Color { Self.hue(number, saturation: 0.42, brightness: 0.125) }
    var name: HouseName { HouseName.all[number - 1] }
}

/// A rounded slice of a ring, from a dot (`open` 0) to its full size (1).
struct Petal: Shape {
    /// Degrees, clockwise from the top.
    let middle: Double
    let sweep: Double
    /// Parts of the wheel's radius.
    let inner: Double
    let outer: Double
    var fill: Double
    var open: Double

    var animatableData: AnimatablePair<Double, Double> {
        get { .init(fill, open) }
        set { (fill, open) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2, centre = CGPoint(x: rect.midX, y: rect.midY)
        let part = max(0, open), dot = 0.075
        // From a dot at the ring's middle to the slice, whose length is `fill` of its room.
        let mid = (inner + outer) / 2, far = inner + (outer - inner) * fill
        let r0 = mid - dot / 2 + (inner - (mid - dot / 2)) * part, r1 = mid + dot / 2 + (far - (mid + dot / 2)) * part
        let round = min(0.030, (r1 - r0) / 2.05) * radius
        let a = (r0 * radius + round), b = max(r1 * radius - round, a + 0.01)
        func half(_ r: CGFloat) -> Double { max((sweep / 2 * part + 1.6 * (1 - part)) * .pi / 180 - Double(round / r), 0.004) }
        let up = (middle - 90) * .pi / 180
        var core = Path()
        core.addArc(center: centre, radius: a, startAngle: .radians(up - half(a)), endAngle: .radians(up + half(a)), clockwise: false)
        core.addArc(center: centre, radius: b, startAngle: .radians(up + half(b)), endAngle: .radians(up - half(b)), clockwise: true)
        core.closeSubpath()
        return core.union(core.strokedPath(StrokeStyle(lineWidth: 2 * round, lineCap: .round, lineJoin: .round)))
    }
}

struct PetalWheel: View {
    let houses: [House]
    @Binding var picked: Int?
    @State private var opened = false
    @State private var under: Int?
    @Environment(\.naadiStill) private var still
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                ForEach(houses) { house in
                    let angle = Double(house.number - 1) * 30, lit = picked == nil || picked == house.number
                    let open: Double = opened || still ? 1 : 0
                    ZStack {
                        petal(angle, 1, open).fill(house.colour.opacity(lit ? 0.17 : 0.07))
                        petal(angle, 0.30 + 0.70 * house.fill, open).fill(house.colour.opacity(lit ? 1 : 0.13))
                            .bloom(house.colour, lit ? 9 : 0, lit ? 0.75 : 0)
                        icon(house, side, lit)
                    }
                    .scaleEffect(under == house.number && picked == nil ? 1.035 : 1)
                    .animation(reduceMotion ? nil : .spring(duration: 0.8, bounce: 0.28).delay(0.25 + Double(house.number) * 0.045), value: opened)
                    .animation(.easeOut(duration: 0.14), value: under)
                }
                centre(side)
            }
            .frame(width: side, height: side)
            .rotationEffect(.degrees(opened || still || reduceMotion ? 0 : -50)).animation(.smooth(duration: 1.3), value: opened)
            .contentShape(Circle()).background { Touchable(name: "wheel") }
            .onContinuousHover { phase in
                if case .active(let p) = phase { under = house(at: p, side) } else { under = nil }
            }
            .onTapGesture { p in
                guard let hit = house(at: p, side) else { return }
                withAnimation(.smooth(duration: 0.45)) { picked = picked == hit ? nil : hit }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .onAppear { opened = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(houses.map { "\($0.name.title): \($0.level.label)" }.joined(separator: ". "))
    }

    private func petal(_ angle: Double, _ fill: Double, _ open: Double) -> Petal {
        Petal(middle: angle, sweep: 27.2, inner: 0.42, outer: 0.985, fill: fill, open: open)
    }

    private func icon(_ house: House, _ side: CGFloat, _ lit: Bool) -> some View {
        let angle = Double(house.number - 1) * .pi / 6, r = side * 0.267
        return Image(systemName: house.name.icon).font(.system(size: side * 0.036, weight: .bold))
            .foregroundStyle(lit ? Color.black.opacity(0.78) : .white.opacity(0.22))
            .offset(x: sin(angle) * r, y: -cos(angle) * r)
    }

    private func house(at p: CGPoint, _ side: CGFloat) -> Int? {
        let x = p.x - side / 2, y = side / 2 - p.y, reach = hypot(x, y) / (side / 2)
        guard (0.38...1).contains(reach) else { return nil }
        let angle = (atan2(x, y) * 180 / .pi + 375).truncatingRemainder(dividingBy: 360)
        return Int(angle / 30) + 1
    }

    @ViewBuilder private func centre(_ side: CGFloat) -> some View {
        let shown = under.flatMap { picked == nil ? $0 : nil } ?? picked
        VStack(spacing: 2) {
            if let shown {
                Text("\(shown)").font(.system(size: side * 0.11, weight: .bold)).contentTransition(.numericText())
                Text(HouseName.all[shown - 1].short).font(.system(size: max(12, side * 0.036), weight: .semibold)).foregroundStyle(House.hue(shown))
            } else {
                Text("12").font(.system(size: side * 0.11, weight: .bold))
                Text("houses").font(.system(size: max(12, side * 0.036), weight: .semibold)).foregroundStyle(Ink.soft)
            }
        }
        .monospacedDigit().foregroundStyle(Ink.words)
        .animation(.smooth(duration: 0.2), value: shown)
    }
}

/// Nine life periods round a ring, the one running now lit. Birth is at the top.
struct LifeRing: View {
    let periods: [LifePeriod]
    let now: Date

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height), whole = periods.last!.ageTo
            let here = periods.first { $0.window.contains(now) } ?? periods[0]
            ZStack {
                ForEach(periods) { one in
                    let lit = one == here, colour = Color(one.lord.colour)
                    let from = one.ageFrom / whole, to = one.ageTo / whole
                    Circle().trim(from: from + 0.007, to: max(to - 0.007, from + 0.009))
                        .stroke(colour.opacity(lit ? 1 : 0.24), style: StrokeStyle(lineWidth: side * (lit ? 0.075 : 0.05), lineCap: .round))
                        .rotationEffect(.degrees(-90)).padding(side * 0.12)
                        .bloom(colour, lit ? 12 : 0, lit ? 0.9 : 0)
                    let angle = (from + to) / 2 * 2 * .pi
                    SmallSphere(graha: one.lord, size: side * (lit ? 0.062 : 0.044)).opacity(lit ? 1 : 0.6)
                        .offset(x: sin(angle) * side * 0.462, y: -cos(angle) * side * 0.462)
                }
                // Where you are now.
                let at = min(max(now.timeIntervalSince(periods[0].window.start) / BirthChartYear.seconds / whole, 0), 1) * 2 * .pi
                Circle().fill(.white).frame(width: side * 0.026).bloom(.white, 6).offset(x: sin(at) * side * 0.38, y: -cos(at) * side * 0.38)
                VStack(spacing: 2) {
                    Text(here.lord.english).font(.system(size: side * 0.09, weight: .bold))
                    Text("until \(here.window.end.formatted(.dateTime.year()))").font(.system(size: max(13, side * 0.036), weight: .semibold)).foregroundStyle(Color(here.lord.colour))
                }
                .foregroundStyle(Ink.words)
            }
            .frame(width: side, height: side).frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(periods.map { "\($0.lord.english) from age \(Int($0.ageFrom)) to \(Int($0.ageTo))" }.joined(separator: ", "))
    }
}

enum BirthChartYear { static let seconds = 365.25 * 86400 }
