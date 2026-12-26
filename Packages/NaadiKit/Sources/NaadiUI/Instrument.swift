//
//  Instrument.swift
//  NaadiUI
//
//  The birth chart as a thing you could pick up: six plates on four sprung
//  posts, drawn as solids and painted from the back to the front and the bottom
//  to the top. Seen from straight above it is the printed chart. Tilt it, pull
//  the plates apart, and each one shows its own part of the reading.
//  Everything on it stands where the chart says: signs, stars, houses, planets.
//

import NaadiKit
import SwiftUI

/// How the instrument is held: how it is tilted, what is open and what is lit.
struct Pose: Sendable {
    /// Degrees. 90 looks straight down.
    var tilt = 28.0, turn = 38.0
    /// Extra room above each plate but the last.
    var open = [Double](repeating: 0, count: 5)
    /// 0 to 1: clock, houses, stars, signs, planets, chart.
    var lit = [Double](repeating: 0.25, count: 6)
    var planets = [Double](repeating: 1, count: 9)
    var threads = 0.0, stems = 0.0, zoom = 1.0, aim = 0.0
    var layer = 5

    static func of(_ kind: Anatomy.Piece.Kind) -> Pose {
        var p = Pose()
        func focus(_ layer: Int, _ room: Double) {
            p.lit[layer] = 1; p.layer = layer
            for i in 0..<5 { p.open[i] = i == layer ? room : 3 }
            p.aim = 0.55; p.zoom = 1.12
        }
        switch kind {
        case .chart: p.tilt = 90; p.turn = 0; p.lit = [0.4, 0.4, 0.4, 0.4, 0.4, 1]
        case .apart: p.open = [58, 58, 58, 58, 66]; p.lit = [Double](repeating: 0.8, count: 6); p.lit[5] = 1; p.turn = 40
        case .planet(let graha):
            focus(4, 138)
            p.turn = 21 + 9 * sin(Double(graha.rawValue) * 1.3); p.tilt = 37
            p.planets = [Double](repeating: 0.22, count: 9); p.planets[graha.rawValue] = 1
        case .glances: focus(4, 146); p.threads = 1; p.tilt = 40; p.turn = 18
        case .strength: focus(4, 104); p.stems = 1; p.tilt = 27; p.turn = 26
        case .signs: focus(3, 146); p.tilt = 37; p.turn = 18
        case .stars: focus(2, 146); p.tilt = 37; p.turn = 27
        case .houses: focus(1, 146); p.tilt = 36; p.turn = 20
        case .clock: focus(0, 150); p.tilt = 38; p.turn = 24
        case .whole: p.lit = [Double](repeating: 0.7, count: 6); p.lit[5] = 1; p.tilt = 42; p.turn = 24
        }
        return p
    }

    static func mix(_ a: Pose, _ b: Pose, _ f: Double) -> Pose {
        func m(_ x: Double, _ y: Double) -> Double { x + (y - x) * f }
        var p = f < 0.5 ? a : b
        p.tilt = m(a.tilt, b.tilt); p.turn = m(a.turn, b.turn); p.threads = m(a.threads, b.threads); p.stems = m(a.stems, b.stems); p.zoom = m(a.zoom, b.zoom); p.aim = m(a.aim, b.aim)
        p.open = zip(a.open, b.open).map { m($0, $1) }; p.lit = zip(a.lit, b.lit).map { m($0, $1) }; p.planets = zip(a.planets, b.planets).map { m($0, $1) }
        return p
    }
}

/// The instrument somewhere between two steps of the scroll.
struct Instrument: View, Animatable {
    let analysis: ChartAnalysis
    let anatomy: Anatomy
    let age: Double
    var at: Double
    @Environment(\.chartStyle) private var style
    @Environment(\.tradition) private var words

    nonisolated var animatableData: Double { get { at } set { at = newValue } }

    var body: some View {
        let kinds = anatomy.pieces.map(\.kind), i = min(max(Int(at), 0), kinds.count - 1), j = min(i + 1, kinds.count - 1), raw = min(max(at - Double(i), 0), 1)
        let f = raw * raw * (3 - 2 * raw), model = Model(analysis: analysis, anatomy: anatomy, style: style, age: age, pictures: pictures)
        // The front post goes to the side with fewer planets behind it.
        let lean = Graha.allCases.map { model.spot($0).x }.reduce(0, +) > 0 ? -1.0 : 1
        var pose = Pose.mix(.of(kinds[i]), .of(kinds[j]), f)
        pose.turn *= lean
        let near = f < 0.5 ? kinds[i] : kinds[j]
        return GeometryReader { [pose] geo in
            let bench = Bench(size: geo.size, pose: pose), k = 2.6, side = Bench.chart * 2
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in Pen(context: context, bench: bench, pose: pose, model: model).draw() }
                KundliChart(style: style, first: analysis.first, hasLagna: !analysis.countsFromMoon, places: analysis.placements.map { ($0.graha, $0.sign) }, looking: .constant(looking(near)))
                    .frame(width: side * k, height: side * k)
                    .transformEffect(CGAffineTransform(translationX: -Bench.chart * k, y: -Bench.chart * k).concatenating(CGAffineTransform(scaleX: 1 / k, y: 1 / k)).concatenating(bench.plane(bench.top[5])))
                    .opacity(0.45 + 0.55 * pose.lit[5]).allowsHitTesting(false)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("A model of your birth chart in six layers: the chart, nine planets, twelve signs, twenty-seven stars, twelve houses and a clock of life periods")
    }

    private func looking(_ kind: Anatomy.Piece.Kind) -> Graha? { if case .planet(let g) = kind { return g } else { return nil } }

    /// Each planet drawn once by the shader and kept.
    private var pictures: [Graha: Image] {
        let gap = (analysis.chart.longitudes[.moon]! - analysis.chart.longitudes[.sun]! + 360).truncatingRemainder(dividingBy: 360) * .pi / 180
        var out: [Graha: Image] = [:]
        for graha in Graha.allCases {
            let inputs = graha == .moon ? Inputs(a: SIMD4(Float(cos(gap)), Float(sin(gap)), 0, 0), b: SIMD4(0.91, 0.71, 0.31, 1)) : Inputs(a: SIMD4(Float(graha.rawValue), 0, 0, 0))
            if let image = Renderer.shared?.image(graha == .moon ? .moon : .planet, inputs, size: CGSize(width: 96, height: 96), scale: 2) { out[graha] = Image(decorative: image, scale: 2) }
        }
        return out
    }
}

/// What the drawing needs to know.
private struct Model {
    let analysis: ChartAnalysis
    let anatomy: Anatomy
    let style: ChartStyle
    let age: Double
    let pictures: [Graha: Image]

    /// Where a longitude points on every plate, so that it stands under its own box of the chart on top.
    func way(_ longitude: Double) -> SIMD2<Double> {
        let a = (style == .south ? longitude - 30 : Double(analysis.first * 30 + 15) - longitude) * .pi / 180
        return SIMD2(sin(a), -cos(a))
    }
    func height(_ g: Graha, _ stems: Double) -> Double { 8 + (anatomy.strength[g] ?? 0.1) * 40 * stems }
    /// The old order of distance, the Moon nearest. The two crossings share the last.
    static let orbit: [Double] = [42.2, 20, 49.6, 27.4, 57, 34.8, 64.4, 71.8, 71.8]
    func spot(_ g: Graha) -> SIMD2<Double> { way(analysis[g].longitude) * Self.orbit[g.rawValue] }
}

/// The camera, and where each plate is. World units; a plate is 200 across.
private struct Bench {
    static let half = 100.0, post = 88.0, chart = 79.0
    static let thick = [16.0, 4, 4, 4, 4, 5]
    let scale, sinT, cosT, sinA, cosA: Double
    /// From the middle to the edge of the drawing.
    let reach: Double
    let origin: CGPoint
    /// Undersides and top faces.
    let base, top: [Double]

    init(size: CGSize, pose: Pose) {
        let t = pose.tilt * .pi / 180, a = pose.turn * .pi / 180
        (sinT, cosT, sinA, cosA) = (sin(t), cos(t), sin(a), cos(a))
        let tall = [7.0, 27, 9, 8, 22 + 40 * pose.stems, 0]
        var base = [0.0], top = [Self.thick[0]]
        for i in 1..<6 { base.append(top[i - 1] + tall[i - 1] + 2 + pose.open[i - 1]); top.append(base[i] + Self.thick[i]) }
        (self.base, self.top) = (base, top)
        let wide = 2 * Self.half * (abs(cosA) + abs(sinA)) * 0.965, high = wide * sinT + (top[5] + 14) * cosT
        let fit = min(size.width * 0.89 / wide, size.height * 0.86 / high)
        scale = fit * min(pose.zoom, size.width * 0.96 / wide / fit, size.height * 0.92 / high / fit)
        reach = size.width / 2 / scale
        let middle = (8 - top[5] - 4) / 2 * cosT, own = -(top[pose.layer] + (pose.layer < 5 ? 22 : 0)) * cosT
        origin = CGPoint(x: size.width / 2, y: size.height * 0.48 - (middle + (own - middle) * pose.aim * 0.4) * scale)
    }

    func at(_ p: SIMD2<Double>, _ z: Double) -> CGPoint {
        CGPoint(x: origin.x + (p.x * cosA - p.y * sinA) * scale, y: origin.y + ((p.x * sinA + p.y * cosA) * sinT - z * cosT) * scale)
    }
    /// How near the eye a point on a plate is.
    func near(_ p: SIMD2<Double>) -> Double { p.x * sinA + p.y * cosA }
    func plane(_ z: Double) -> CGAffineTransform {
        CGAffineTransform(a: cosA * scale, b: sinA * sinT * scale, c: -sinA * scale, d: cosA * sinT * scale, tx: origin.x, ty: origin.y - z * cosT * scale)
    }
    /// The front wall, x along it and y down from the top.
    func wall(_ z: Double) -> CGAffineTransform {
        let o = at(SIMD2(0, Self.half), z)
        return CGAffineTransform(a: cosA * scale, b: sinA * sinT * scale, c: 0, d: cosT * scale, tx: o.x, ty: o.y)
    }
}

private typealias P2 = SIMD2<Double>

private enum Cut {
    static func circle(_ r: Double, _ n: Int = 72) -> [P2] { (0..<n).map { let a = Double($0) / Double(n) * 2 * .pi; return P2(cos(a) * r, sin(a) * r) } }
    static let plate: [P2] = {
        let r = 13.0, c = Bench.half - r
        return [(1.0, 1.0, 0.0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)].flatMap { x, y, from in
            (0...6).map { let a = (from + Double($0) * 15) * .pi / 180; return P2(x * c + cos(a) * r, y * c + sin(a) * r) }
        }
    }()
    static let hole = circle(84), disc = circle(83.5), knob = circle(6.5, 20), stud = circle(3.1, 14), hub = circle(9, 24)
}

/// Draws solids. Light comes from the upper left; tops are the brightest face.
private struct Pen {
    let context: GraphicsContext
    let bench: Bench
    let pose: Pose
    let model: Model

    // MARK: Ink

    private func grey(_ w: Double, _ tint: Graha? = nil, _ amount: Double = 0) -> Color {
        guard let tint, amount > 0 else { return Color(.sRGB, red: w, green: w, blue: w * 1.035) }
        let hex = tint.colour.hex, c = SIMD3(Double(hex >> 16 & 255), Double(hex >> 8 & 255), Double(hex & 255)) / 255, g = SIMD3(w, w, w * 1.035)
        let out = g + (c * min(w * 1.7, 1) - g) * amount
        return Color(.sRGB, red: out.x, green: out.y, blue: out.z)
    }
    private func line(_ strength: Double) -> GraphicsContext.Shading { .color(.white.opacity(strength)) }
    private func path(_ points: [P2], _ z: Double, close: Bool = true) -> Path {
        Path { p in p.addLines(points.map { bench.at($0, z) }); if close { p.closeSubpath() } }
    }

    // MARK: Solids

    /// The upright faces of an outline that the eye can see. `inside` looks at the far wall of a hole.
    private func walls(_ o: [P2], _ z0: Double, _ z1: Double, _ w: Double, inside: Bool = false, tint: Graha? = nil, _ amount: Double = 0) {
        guard bench.cosT > 0.02, z1 > z0 else { return }
        let n = o.count
        var area = 0.0
        for i in 0..<n { let a = o[i], b = o[(i + 1) % n]; area += a.x * b.y - b.x * a.y }
        let sign = (area > 0 ? 1.0 : -1.0) * (inside ? -1 : 1)
        var tones = [Int](repeating: -1, count: n)
        for i in 0..<n {
            let a = o[i], b = o[(i + 1) % n], d = b - a, length = max((d.x * d.x + d.y * d.y).squareRoot(), 1e-9)
            let normal = P2(d.y, -d.x) / length * sign
            guard bench.near(normal) > 0.001 else { continue }
            let across = normal.x * bench.cosA - normal.y * bench.sinA
            tones[i] = Int(((1 - across) * 3.5).rounded())
        }
        guard let start = (0..<n).first(where: { tones[$0] >= 0 && tones[($0 + n - 1) % n] != tones[$0] }) else { return }
        var i = 0
        while i < n {
            let from = (start + i) % n, tone = tones[from]
            var run = 1
            while i + run < n, tones[(from + run) % n] == tone { run += 1 }
            if tone >= 0 {
                let edge = (0...run).map { o[(from + $0) % n] }
                let face = Path { p in p.addLines(edge.map { bench.at($0, z1) } + edge.reversed().map { bench.at($0, z0) }); p.closeSubpath() }
                let shade = GraphicsContext.Shading.color(grey(w * (0.34 + 0.075 * Double(tone)), tint, amount))
                context.fill(face, with: shade); context.stroke(face, with: shade, lineWidth: 0.6)
            }
            i += run
        }
    }

    private func solid(_ o: [P2], _ z0: Double, _ z1: Double, _ w: Double, hole: [P2]? = nil, edge: Double = 0.3, tint: Graha? = nil, _ amount: Double = 0) {
        if let hole { walls(hole, z0, z1, w * 0.8, inside: true, tint: tint, amount) }
        walls(o, z0, z1, w, tint: tint, amount)
        var top = path(o, z1)
        if let hole { top.addPath(path(hole, z1)) }
        context.fill(top, with: .color(grey(w, tint, amount)), style: FillStyle(eoFill: true))
        context.stroke(top, with: line(edge), lineWidth: 0.8)
    }

    private func sector(_ from: Double, _ to: Double, _ r0: Double, _ r1: Double, way: (Double) -> P2) -> [P2] {
        let n = max(2, Int(abs(to - from) / 4))
        let arc = (0...n).map { way(from + (to - from) * Double($0) / Double(n)) }
        return arc.map { $0 * r1 } + arc.reversed().map { $0 * r0 }
    }

    /// Words engraved on a plate, their feet toward the rim.
    private func engrave(_ text: String, _ way: P2, _ r: Double, _ z: Double, _ size: Double, _ strength: Double, bold: Bool = true) {
        var c = context
        c.concatenate(bench.plane(z))
        c.translateBy(x: way.x * r, y: way.y * r)
        c.rotate(by: .radians(atan2(-way.x, way.y)))
        // Set large and scaled down: tiny type is spaced for tiny screens.
        c.scaleBy(x: size / 40, y: size / 40)
        c.draw(Text(text).font(.system(size: 40, weight: bold ? .semibold : .medium)).foregroundStyle(.white.opacity(strength)), at: .zero)
    }

    private func ticks(_ from: Double, _ r0: (Int) -> Double, _ r1: Double, _ z: Double, count: Int, _ strength: Double, way: (Double) -> P2) {
        let marks = Path { p in
            for i in 0..<count { let w = way(from + Double(i) * 360 / Double(count)); p.move(to: bench.at(w * r0(i), z)); p.addLine(to: bench.at(w * r1, z)) }
        }
        context.stroke(marks, with: line(strength), lineWidth: 0.7)
    }

    private func screw(_ p: P2, _ z: Double, _ strength: Double) {
        let ring = Cut.stud.map { $0 * 0.72 + p }
        context.fill(path(ring, z), with: .color(grey(0.10))); context.stroke(path(ring, z), with: line(0.5 * strength), lineWidth: 0.6)
        context.stroke(path([p + P2(-1.5, 0.6), p + P2(1.5, -0.6)], z, close: false), with: line(0.7 * strength), lineWidth: 0.7)
    }

    // MARK: The whole thing

    func draw() {
        halo()
        for layer in 0..<6 {
            let z0 = bench.base[layer], z = bench.top[layer], lit = pose.lit[layer], w = 0.145 + 0.115 * lit
            if layer == 0 { feet() }
            switch layer {
            case 0, 5: solid(Cut.plate, z0, z, layer == 5 ? 0.125 + 0.035 * lit : w, edge: 0.26 + 0.30 * lit)
            default: solid(Cut.plate, z0, z, w, hole: Cut.hole, edge: 0.22 + 0.28 * lit)
            }
            if layer == 0 { front(z0, z, lit) }
            fittings(layer, z, lit)
            let corners = [P2(1, 1), P2(1, -1), P2(-1, 1), P2(-1, -1)].map { $0 * Bench.post }.sorted { bench.near($0) < bench.near($1) }
            for corner in corners.prefix(2) where bench.near(corner) < -1 { pillar(corner, layer, lit) }
            switch layer {
            case 0: clock(z, lit)
            case 1: houses(z, lit)
            case 2: stars(z, lit)
            case 3: signs(z, lit)
            case 4: planets(z, lit)
            default: break
            }
            for corner in corners where bench.near(corner) >= -1 { pillar(corner, layer, lit) }
        }
    }

    private func halo() {
        guard bench.cosT > 0.1 else { return }
        var c = context
        c.concatenate(bench.plane(-8))
        let r = min(190, bench.reach)
        c.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)),
               with: .radialGradient(Gradient(colors: [.white.opacity(0.14 * bench.cosT), .clear]), center: .zero, startRadius: r * 0.35, endRadius: r))
    }

    private func feet() {
        for corner in [P2(-1, -1), P2(1, -1), P2(-1, 1), P2(1, 1)] { solid(Cut.hub.map { $0 + corner * 80 }, -8, 0, 0.10, edge: 0.2) }
    }

    /// The nameplate, a ruler along the foot, and the winding knob.
    private func front(_ z0: Double, _ z: Double, _ lit: Double) {
        guard bench.cosT > 0.15 else { return }
        var c = context
        c.concatenate(bench.wall(z))
        let plate = Path(roundedRect: CGRect(x: -78, y: 2.6, width: 42, height: 10.6), cornerRadius: 2)
        c.fill(plate, with: .color(grey(0.07))); c.stroke(plate, with: line(0.4), lineWidth: 0.4)
        var name = c
        name.translateBy(x: -57, y: 7.1); name.scaleBy(x: 0.18, y: 0.18)
        name.draw(Text("நாடி").font(.system(size: 40, weight: .bold)).foregroundStyle(.white.opacity(0.9)), at: .zero)
        for x in [-75.0, -39] { c.fill(Path(ellipseIn: CGRect(x: x - 0.6, y: 7.3, width: 1.2, height: 1.2)), with: line(0.7)) }
        let marks = Path { p in for i in 0...24 { let x = -26 + Double(i) * 4.5; p.move(to: CGPoint(x: x, y: 16)); p.addLine(to: CGPoint(x: x, y: i % 6 == 0 ? 10 : 13)) } }
        c.stroke(marks, with: line(0.38), lineWidth: 0.35)
        // The knob, on whichever side wall is showing.
        let side = bench.sinA < 0 ? -1.0 : 1
        func ring(_ x: Double, _ r: Double) -> [CGPoint] { (0..<28).map { let a = Double($0) / 28 * 2 * .pi; return bench.at(P2(x * side, cos(a) * r + 30), z0 + 8 + sin(a) * r) } }
        guard abs(bench.sinA) > 0.1 else { return }
        for (from, to, r) in [(100.0, 103.0, 4.0), (103, 112, 6.6)] {
            let back = ring(from, r), face = ring(to, r)
            for i in 0..<28 {
                let j = (i + 1) % 28, a = (Double(i) + 0.5) / 28 * 2 * .pi
                guard cos(a) * bench.cosA * bench.cosT + sin(a) * bench.sinT > 0 else { continue }
                let quad = Path { p in p.addLines([back[i], back[j], face[j], face[i]]); p.closeSubpath() }
                context.fill(quad, with: .color(grey(i % 2 == 0 ? 0.24 : 0.12))); context.stroke(quad, with: .color(grey(0.13)), lineWidth: 0.4)
            }
            let end = Path { p in p.addLines(face); p.closeSubpath() }
            context.fill(end, with: .color(grey(0.17))); context.stroke(end, with: line(0.45), lineWidth: 0.7)
        }
    }

    /// Screws and the scale round the opening.
    private func fittings(_ layer: Int, _ z: Double, _ lit: Double) {
        guard layer < 5 else {
            context.stroke(path(Cut.plate.map { $0 * 0.965 }, z), with: line(0.10), lineWidth: 0.6)
            return
        }
        for x in [-1.0, 1] { for y in [-1.0, 1] { screw(P2(x * 70, y * 91), z, lit); screw(P2(x * 91, y * 70), z, lit) } }
        if layer > 0 { ticks(0, { $0 % 9 == 0 ? 90 : 87 }, 84, z, count: 72, 0.12 + 0.2 * lit) { P2(cos($0 * .pi / 180), sin($0 * .pi / 180)) } }
    }

    /// A post, its collar, and the spring that pushes the next plate up.
    private func pillar(_ c: P2, _ layer: Int, _ lit: Double) {
        let z = bench.top[layer]
        solid(Cut.knob.map { $0 + c }, z, z + 2.5, 0.20 + 0.06 * lit, edge: 0.35)
        guard layer < 5 else { solid(Cut.stud.map { $0 * 1.25 + c }, z + 2.5, z + 7, 0.30, edge: 0.5); return }
        let end = bench.base[layer + 1], a = bench.at(c, z + 2.5), b = bench.at(c, end), r = 3 * bench.scale, coil = 5.2 * bench.scale
        guard a.y - b.y > 1 else { return }
        let turns = 9, steps = 12
        func half(_ front: Bool) -> Path {
            Path { p in
                for t in 0..<turns {
                    for s in 0...steps / 2 {
                        let angle = (Double(s) / Double(steps) + (front ? 0 : 0.5)) * 2 * .pi, part = (Double(t) + Double(s) / Double(steps) + (front ? 0 : 0.5)) / Double(turns)
                        let point = CGPoint(x: a.x + cos(angle) * coil, y: a.y + (b.y - a.y) * part + sin(angle) * coil * bench.sinT)
                        s == 0 ? p.move(to: point) : p.addLine(to: point)
                    }
                }
            }
        }
        context.stroke(half(false), with: .color(grey(0.24)), lineWidth: 1.1)
        for (from, to, w) in [(-1.0, -0.35, 0.36), (-0.35, 0.3, 0.24), (0.3, 1, 0.13)] {
            context.fill(Path(CGRect(x: a.x + from * r, y: b.y, width: (to - from) * r + 0.3, height: a.y - b.y)), with: .color(grey(w)))
        }
        context.stroke(half(true), with: .color(grey(0.55 + 0.1 * lit)), lineWidth: 1.2)
    }

    // MARK: Plates, bottom to top

    private func clock(_ z: Double, _ lit: Double) {
        func way(_ age: Double) -> P2 { let a = age * 3 * .pi / 180; return P2(sin(a), -cos(a)) }
        solid(Cut.disc, z, z + 2, 0.10 + 0.05 * lit, edge: 0.2 + 0.3 * lit)
        for period in model.analysis.periods {
            let live = period.window.start == model.anatomy.now.window.start
            let o = sector(period.ageFrom + 0.35, max(period.ageTo - 0.35, period.ageFrom + 0.5), 46, 72, way: way)
            context.fill(path(o, z + 2), with: .color(grey(0.18 + 0.42 * lit, period.lord, (live ? 0.95 : 0.55) * (0.4 + 0.6 * lit))))
            context.stroke(path(o, z + 2), with: line((live ? 0.8 : 0.16) * lit), lineWidth: live ? 1.2 : 0.6)
            if period.ageTo - period.ageFrom > 5 { engrave(period.lord.english, way((period.ageFrom + period.ageTo) / 2), 59, z + 2, 6, 0.25 + 0.75 * lit) }
        }
        ticks(0, { $0 % 10 == 0 ? 74 : $0 % 5 == 0 ? 77 : 80 }, 83.5, z + 2, count: 120, 0.2 + 0.4 * lit) { way($0 / 3) }
        for age in stride(from: 0.0, to: 120, by: 20) { engrave("\(Int(age))", way(age), 38, z + 2, 6, 0.2 + 0.5 * lit) }
        // The needle is today.
        let w = way(model.age), n = P2(-w.y, w.x)
        solid([w * -14 + n * 2.6, w * 79, w * -14 - n * 2.6], z + 4, z + 5.4, 0.45 + 0.5 * lit, edge: 0.6)
        solid(Cut.hub, z + 2, z + 7, 0.24 + 0.1 * lit, edge: 0.5)
        solid(Cut.stud, z + 7, z + 8, 0.4, edge: 0.6)
    }

    private func houses(_ z: Double, _ lit: Double) {
        let analysis = model.analysis, best = analysis.houses.max { $0.fill < $1.fill }!.number, worst = analysis.houses.min { $0.fill < $1.fill }!.number
        solid(Cut.disc, z - 4, z, 0.085, edge: 0.15)
        func middle(_ h: House) -> Double { Double(h.sign * 30 + 15) }
        let hub = { solid(Cut.circle(18, 36), z, z + 5, 0.16 + 0.06 * lit, edge: 0.4); solid(Cut.hub, z + 5, z + 7, 0.24, edge: 0.5) }
        var done = false
        for house in analysis.houses.sorted(by: { bench.near(model.way(middle($0))) < bench.near(model.way(middle($1))) }) {
            let way = model.way(middle(house)), high = z + 4 + 20 * house.fill
            if !done, bench.near(way) > 0 { hub(); done = true }
            let tint: Graha? = house.number == best ? .mercury : house.number == worst ? .sun : nil
            solid(sector(middle(house) - 13.8, middle(house) + 13.8, 23, 81, way: model.way), z, high, 0.15 + (tint == nil ? 0.10 : 0.24) * lit, edge: 0.16 + 0.35 * lit, tint: tint, 0.8 * lit)
            engrave("\(house.number)", way, 40, high, 10, 0.3 + 0.7 * lit)
            engrave(HouseName.all[house.number - 1].short, way, 64, high, 6, 0.15 + 0.75 * lit)
        }
    }

    private func stars(_ z: Double, _ lit: Double) {
        let own = model.analysis.chart.nakshatra, step = 360.0 / 27
        solid(Cut.disc, z - 4, z + 1, 0.12 + 0.06 * lit, hole: Cut.circle(52), edge: 0.2 + 0.3 * lit)
        let mine = sector(Double(own) * step, Double(own + 1) * step, 52, 83.5, way: model.way)
        context.fill(path(mine, z + 1), with: .color(grey(0.28 + 0.4 * lit, .moon, 0.8 * lit)))
        ticks(0, { $0 % 4 == 0 ? 60 : 56 }, 52, z + 1, count: 108, 0.2 + 0.4 * lit, way: model.way)
        for i in (0..<27).sorted(by: { bench.near(model.way((Double($0) + 0.5) * step)) < bench.near(model.way((Double($1) + 0.5) * step)) }) {
            let way = model.way((Double(i) + 0.5) * step), lights = i == own
            engrave("\(i + 1)", way, 66, z + 1, lights ? 7 : 5.4, lights ? 1 : 0.2 + 0.5 * lit)
            solid(Cut.stud.map { $0 * (lights ? 1.25 : 1) + way * 76.5 }, z + 1, z + (lights ? 8 : 4.5), lights ? 0.5 + 0.45 * lit : 0.2 + 0.12 * lit, edge: 0.2 + 0.4 * lit)
        }
    }

    private func signs(_ z: Double, _ lit: Double) {
        let chart = model.analysis.chart, rising = chart.lagnaSign ?? chart.moonSign
        solid(Cut.disc, z - 4, z + 2, 0.13 + 0.07 * lit, hole: Cut.circle(54), edge: 0.2 + 0.35 * lit)
        let own = sector(Double(rising * 30), Double(rising * 30 + 30), 54, 83.5, way: model.way)
        context.fill(path(own, z + 2), with: .color(grey(0.25 + 0.4 * lit, .sun, 0.9 * lit)))
        let seams = Path { p in for i in 0..<12 { let w = model.way(Double(i * 30)); p.move(to: bench.at(w * 54, z + 2)); p.addLine(to: bench.at(w * 83.5, z + 2)) } }
        context.stroke(seams, with: line(0.2 + 0.4 * lit), lineWidth: 0.8)
        ticks(0, { $0 % 6 == 0 ? 75 : $0 % 2 == 0 ? 79 : 81 }, 83.5, z + 2, count: 72, 0.15 + 0.4 * lit, way: model.way)
        for i in 0..<12 { engrave(Names.signsEnglish[i], model.way(Double(i * 30 + 15)), 66, z + 2, 6.4, (i == rising ? 1 : 0.65) * (0.25 + 0.75 * lit)) }
        // The horizon: from what was rising in the east to what was setting in the west.
        guard let ascendant = chart.ascendant else { return }
        let w = model.way(ascendant), n = P2(-w.y, w.x)
        solid([w * 73 + n * 2.2, w * 79, w * 73 - n * 2.2, w * -58 - n * 2.2, w * -58 + n * 2.2], z + 2, z + 4, 0.3 + 0.4 * lit, edge: 0.6)
        solid(Cut.hub.map { $0 * 0.75 }, z + 4, z + 6, 0.3 + 0.1 * lit, edge: 0.6)
    }

    private func planets(_ z: Double, _ lit: Double) {
        let analysis = model.analysis
        solid(Cut.disc, z - 4, z, 0.075 + 0.03 * lit, edge: 0.2 + 0.3 * lit)
        // The house a planet stands in, and those it looks at.
        for g in Graha.allCases {
            let own = max(0, (pose.planets[g.rawValue] - 0.4) / 0.6) * (1 - max(pose.threads, pose.stems)) * lit
            guard own > 0.01, pose.planets.filter({ $0 > 0.9 }).count < 5 else { continue }
            for (n, across) in ([1] + ChartAnalysis.glances(g)).enumerated() {
                let sign = (analysis[g].sign + across - 1) % 12
                context.fill(path(sector(Double(sign * 30), Double(sign * 30 + 30), 12, 83.5, way: model.way), z), with: .color(grey(0.6, g, 0.9).opacity((n == 0 ? 0.42 : 0.16) * own)))
            }
        }
        var grooves = Path()
        for r in Set(Model.orbit) { grooves.addPath(path(Cut.circle(r, 60), z)) }
        context.stroke(grooves, with: line(0.05 + 0.08 * lit), lineWidth: 0.6)
        let spokes = Path { p in for i in 0..<12 { let w = model.way(Double(i * 30)); p.move(to: bench.at(w * 12, z)); p.addLine(to: bench.at(w * 83.5, z)) } }
        context.stroke(spokes, with: line(0.10 + 0.16 * lit), lineWidth: 0.7)
        for house in analysis.houses { engrave("\(house.number)", model.way(Double(house.sign * 30 + 15)), 79, z, 5.4, 0.15 + 0.45 * lit) }
        solid(Cut.circle(5, 20), z, z + 3, 0.4 + 0.3 * lit, edge: 0.6)

        func head(_ g: Graha) -> CGPoint { bench.at(model.spot(g), z + model.height(g, pose.stems) + 5) }
        for look in model.anatomy.looks {
            let mine = max(pose.threads, (pose.planets.filter { $0 > 0.9 }.count < 5 ? 1 : 0) * max(0, pose.planets[look.from.rawValue] - 0.3) / 0.7) * lit
            guard mine > 0.02 else { continue }
            let a = head(look.from), b = head(look.to)
            let thread = Path { p in p.move(to: a); p.addQuadCurve(to: b, control: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 - hypot(a.x - b.x, a.y - b.y) * 0.22)) }
            context.stroke(thread, with: .color(look.from.tint.opacity(0.9 * mine)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }
        for g in Graha.allCases.sorted(by: { bench.near(model.spot($0)) < bench.near(model.spot($1)) }) {
            let p = model.spot(g), show = pose.planets[g.rawValue], tall = model.height(g, pose.stems), foot = bench.at(p, z + 1.5), c = head(g)
            solid(Cut.stud.map { $0 * 0.95 + p }, z, z + 1.5, 0.22, edge: 0.3 * show, tint: g, 0.5 * lit)
            let r = 1.0 * bench.scale, stem = CGRect(x: foot.x - r / 2, y: c.y, width: r, height: max(0, foot.y - c.y))
            context.fill(Path(stem), with: .color(grey(0.3 + 0.35 * show, g, pose.stems * 0.8)))
            if pose.stems > 0.05, tall > 14 {
                let rings = Path { q in for s in stride(from: 8.0, to: tall, by: 8) { let e = bench.at(p, z + s); q.move(to: CGPoint(x: e.x - r * 1.6, y: e.y)); q.addLine(to: CGPoint(x: e.x + r * 1.6, y: e.y)) } }
                context.stroke(rings, with: line(0.5 * pose.stems), lineWidth: 0.9)
            }
            // A picture is wider than its planet, to leave room for glow and rings.
            let radius = (g == .sun ? 7.8 : g == .jupiter ? 7.4 : 6.2) * (1 + 0.32 * max(0, show - 0.5) * (pose.planets.filter { $0 > 0.9 }.count < 5 ? 2 : 0)) * bench.scale
            let half = radius / (g == .saturn ? 0.55 : g == .sun ? 0.72 : 0.80), frame = CGRect(x: c.x - half, y: c.y - half, width: 2 * half, height: 2 * half)
            var layer = context
            let bright = (0.2 + 0.8 * show) * (0.4 + 0.6 * lit)
            if bright < 0.98 { layer.addFilter(.colorMultiply(Color(white: bright))) }
            if let picture = model.pictures[g] { layer.draw(picture, in: frame) } else { layer.fill(Path(ellipseIn: frame.insetBy(dx: half - radius, dy: half - radius)), with: .color(g.tint)) }
        }
    }
}
