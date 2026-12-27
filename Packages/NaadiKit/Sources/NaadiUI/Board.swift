//
//  Board.swift
//  NaadiUI
//
//  The birth chart as a thing on a table: twelve raised tiles, brass between them,
//  and nine planets standing on their own houses. Press a house and it rises. Press
//  a planet and the lens flies down to it. It is laid out the northern or the
//  southern way, as picked in setup, and it draws only while something moves.
//

import MetalKit
import NaadiKit
import SwiftUI

/// Who stands where.
public struct BoardChart: Equatable {
    /// The sign of the first house.
    let first: Int
    let hasLagna: Bool
    /// The sign each planet is in, in the order of `Graha`.
    let signs: [Int]
    /// The Moon's angle from the Sun at birth, for its phase.
    let elongation: Double

    public init(_ analysis: ChartAnalysis) {
        (first, hasLagna) = (analysis.first, !analysis.countsFromMoon)
        signs = analysis.placements.map(\.sign)
        let gap = analysis.chart.longitudes[.moon]! - analysis.chart.longitudes[.sun]!
        elongation = gap < 0 ? gap + 360 : gap
    }

    init(first: Int, hasLagna: Bool, signs: [Int], elongation: Double) { (self.first, self.hasLagna, self.signs, self.elongation) = (first, hasLagna, signs, elongation) }

    /// Today's sky, over the houses of the birth chart.
    init(_ analysis: ChartAnalysis, today reading: DayReading, at now: Date) {
        let birth = BoardChart(analysis), there = Dictionary(uniqueKeysWithValues: reading.transits.map { ($0.graha, $0.sign) })
        self.init(first: birth.first, hasLagna: birth.hasLagna, signs: Graha.allCases.map { there[$0] ?? birth.signs[$0.rawValue] }, elongation: reading.panchang.elongation(at: now))
    }

    /// The sky at the minute a birthday year opened.
    init(_ year: SolarYear, else first: Int) {
        self.init(first: year.first ?? first, hasLagna: year.first != nil, signs: Graha.allCases.map { year.places[$0]! }, elongation: year.moonAngle)
    }

    /// The same sky with every sign cut finer, which makes another chart.
    public init(_ analysis: ChartAnalysis, cut parts: Int) {
        let birth = BoardChart(analysis)
        first = Varga.sign(analysis.chart.ascendant ?? analysis.chart.longitudes[.moon]!, parts)
        signs = analysis.placements.map { Varga.sign($0.longitude, parts) }
        (hasLagna, elongation) = (birth.hasLagna, birth.elongation)
    }

    /// 0 to 11.
    func house(_ planet: Int) -> Int { (signs[planet] - first + 12) % 12 }
}

// MARK: - Where the tiles are

/// The board runs from -1 to 1 each way. x is to the right and y is away from the reader.
enum BoardPlan {
    typealias Point = SIMD2<Float>

    private static let north: [[Point]] = [
        [[0, 1], [-0.5, 0.5], [0, 0], [0.5, 0.5]], [[-1, 1], [-0.5, 0.5], [0, 1]], [[-1, 1], [-1, 0], [-0.5, 0.5]], [[-0.5, 0.5], [-1, 0], [-0.5, -0.5], [0, 0]],
        [[-1, 0], [-1, -1], [-0.5, -0.5]], [[-1, -1], [0, -1], [-0.5, -0.5]], [[0, 0], [-0.5, -0.5], [0, -1], [0.5, -0.5]], [[0, -1], [1, -1], [0.5, -0.5]],
        [[1, -1], [1, 0], [0.5, -0.5]], [[0.5, 0.5], [0, 0], [0.5, -0.5], [1, 0]], [[1, 0], [1, 1], [0.5, 0.5]], [[1, 1], [0, 1], [0.5, 0.5]],
    ]

    /// The corners of a house, anticlockwise.
    static func tile(_ house: Int, _ style: ChartStyle, first: Int) -> [Point] {
        guard style == .south else { return north[house] }
        let cell = KundliChart.cells[(first + house) % 12], x = -1 + Float(cell.0) * 0.5, y = 1 - Float(cell.1) * 0.5
        return [[x, y], [x, y - 0.5], [x + 0.5, y - 0.5], [x + 0.5, y]]
    }

    static func middle(_ tile: [Point]) -> Point { tile.reduce(.zero, +) / Float(tile.count) }

    static func holds(_ tile: [Point], _ p: Point) -> Bool {
        tile.indices.allSatisfy { i in
            let edge = tile[(i + 1) % tile.count] - tile[i], to = p - tile[i]
            return edge.x * to.y - edge.y * to.x >= 0
        }
    }

    /// Where the nth neighbour waits while another planet has the tile's middle.
    static func aside(_ n: Int, _ tile: [Point]) -> Point {
        let middle = Self.middle(tile)
        if tile.count == 3 {
            let point = tile.first { abs($0.x) == 0.5 && abs($0.y) == 0.5 } ?? middle, toward = point - middle
            let inward: Point = abs(middle.x) > abs(middle.y) ? [toward.x > 0 ? 1 : -1, 0] : [0, toward.y > 0 ? 1 : -1]
            let spots: [Point] = [[-0.065, 0.265], [-0.065, -0.265], [0.055, 0.17], [0.055, -0.17], [0.20, 0], [-0.085, 0.165], [-0.085, -0.165], [0.13, 0]]
            return middle + inward * spots[n % 8].x + Point(-inward.y, inward.x) * spots[n % 8].y
        }
        let turn = (0.25 + Float(n) * 0.5 + (n > 3 ? 0.25 : 0)) * Float.pi
        return middle + Point(cos(turn), sin(turn)) * (n > 3 ? 0.19 : 0.235)
    }

    /// Where the nth of `count` planets stands on its tile, and how large it is there.
    static func seat(_ n: Int, of count: Int, _ tile: [Point]) -> (Point, Float) {
        let middle = Self.middle(tile), size: Float = [1.28, 1.28, 0.98, 0.90, 0.80, tile.count == 3 ? 0.70 : 0.72][min(count, 5)] * (count > 5 ? 0.66 : 1)
        guard count > 1 else { return (middle, size) }
        if tile.count == 3 {
            // Along the outer edge first, then in toward the point.
            let rows: [[Point]] = [[], [], [[-0.02, 0.15], [-0.02, -0.15]], [[-0.05, 0.18], [-0.05, -0.18], [0.12, 0]], [[-0.055, 0.23], [-0.055, -0.23], [-0.035, 0], [0.155, 0]],
                                   [[-0.03, 0], [-0.062, 0.215], [0.125, -0.105], [0.125, 0.105], [-0.045, -0.205]]]
            let many: [Point] = [[-0.08, -0.28], [-0.08, -0.1], [-0.08, 0.08], [-0.08, 0.26], [0.06, -0.12], [0.06, 0.03], [0.06, 0.17], [0.19, 0.02]]
            let spot = count > 5 ? many[n % 8] : rows[count][n]
            // The corner that is not on the rim is the one it points to.
            let point = tile.first { abs($0.x) == 0.5 && abs($0.y) == 0.5 } ?? middle
            let toward = point - middle, inward: Point = abs(middle.x) > abs(middle.y) ? [toward.x > 0 ? 1 : -1, 0] : [0, toward.y > 0 ? 1 : -1]
            return (middle + inward * spot.x + Point(-inward.y, inward.x) * spot.y, size)
        }
        if count > 5 {
            if n == 0 { return (middle, size) }
            let turn = Float(n - 1) / Float(count - 1) * 2 * .pi
            return (middle + Point(cos(turn), sin(turn)) * 0.165, size)
        }
        let spots: [[Point]] = [[], [], [[-0.1, 0.06], [0.1, -0.06]], [[0, 0.115], [-0.12, -0.075], [0.12, -0.075]], [[-0.112, 0.112], [0.112, 0.112], [-0.112, -0.112], [0.112, -0.112]],
                                [[0, 0], [-0.122, 0.122], [-0.122, -0.122], [0.122, 0.122], [0.122, -0.122]]]
        return (middle + spots[count][n], size)
    }
}

// MARK: - Movement

/// A spring that never overshoots, and can be sent somewhere else at any moment.
private struct Spring {
    var at: Float, goal: Float, speed: Float = 0
    let response: Float

    init(_ at: Float, _ response: Float) { (self.at, goal, self.response) = (at, at, response) }

    /// Returns true while it is still moving.
    mutating func step(_ dt: Float) -> Bool {
        let w = 2 * Float.pi / response
        speed += (w * w * (goal - at) - 2 * w * speed) * dt
        at += speed * dt
        if abs(goal - at) + abs(speed) * 0.02 < 0.0004 { land(); return false }
        return true
    }
    mutating func land() { (at, speed) = (goal, 0) }
}

/// Everything about the board that moves, and the camera over it.
@MainActor
final class BoardScene {
    struct Ball { let planet: Int, middle: SIMD3<Float>, size: Float }
    /// A planet as it lands on the screen: its middle, its radius in points, and how far off it is.
    struct Shown { let planet: Int, at: CGPoint, radius: CGFloat, far: Float }

    private static let sizes: [Float] = [0.088, 0.070, 0.066, 0.052, 0.092, 0.068, 0.088, 0.058, 0.058]

    private(set) var chart: BoardChart
    private(set) var style: ChartStyle
    /// The layout on show. A new one waits for the tiles to sink before it is drawn.
    private(set) var drawn: ChartStyle
    private(set) var small: Bool
    private var picked: Int?, over: Int?, close: Int?, proud: Int?, last = 4
    private var lift = Array(repeating: Spring(0, 0.45), count: 12)
    private var spots: [[Spring]]
    private var yaw = Spring(0.10, 0.8), closer = Spring(0, 0.6), lean = Spring(1.02, 0.8), rise = Spring(1, 0.36), near = Spring(0, 0.7)

    init(_ chart: BoardChart, _ style: ChartStyle, small: Bool) {
        (self.chart, self.style, drawn, self.small) = (chart, style, style, small)
        spots = Self.seats(chart, style).map { [Spring($0.0.x, 0.62), Spring($0.0.y, 0.62), Spring($0.1, 0.62)] }
    }

    /// With one planet up close, it steps to the middle of its tile and the others draw back small, so nothing outshines it.
    private static func seats(_ chart: BoardChart, _ style: ChartStyle, close: Int? = nil) -> [(SIMD2<Float>, Float)] {
        chart.signs.indices.map { k in
            if let close, chart.signs[k] == chart.signs[close] {
                let tile = BoardPlan.tile(chart.house(k), style, first: chart.first)
                if k == close { return (BoardPlan.middle(tile), (close == Graha.saturn.rawValue ? 1 : 1.15) * (tile.count == 3 ? 0.8 : 1)) }
                let others = chart.signs.indices.filter { $0 != close && chart.signs[$0] == chart.signs[close] }
                return (BoardPlan.aside(others.firstIndex(of: k)!, tile), 0.46)
            }
            let together = chart.signs.indices.filter { chart.signs[$0] == chart.signs[k] }
            let seat = BoardPlan.seat(together.firstIndex(of: k)!, of: together.count, BoardPlan.tile(chart.house(k), style, first: chart.first))
            // Saturn is as wide as its rings.
            // On the tiles around it they shrink too.
            return (seat.0, seat.1 * (close == nil ? 1 : 0.6) * (k == Graha.saturn.rawValue && together.count > 2 ? 0.8 : 1))
        }
    }

    func set(_ chart: BoardChart, _ style: ChartStyle, small: Bool, picked: Int?, close: Int?, proud: Int? = nil) {
        if chart != self.chart || style != self.style || close != self.close || proud != self.proud {
            // The tiles sink, the planets hop across, and the new ones come up under them.
            if style != self.style || chart.first != self.chart.first { rise.goal = 0 }
            (self.chart, self.style) = (chart, style)
            for (k, seat) in Self.seats(chart, style, close: close ?? proud).enumerated() { (spots[k][0].goal, spots[k][1].goal, spots[k][2].goal) = (seat.0.x, seat.0.y, seat.1) }
        }
        (self.small, self.picked, self.close, self.proud) = (small, picked, close, proud)
        if let close { last = close }
        aim()
    }

    /// The tile under the pointer comes up a little, so it is plain that it can be pressed.
    func point(at house: Int?) -> Bool {
        guard house != over else { return false }
        over = house
        aim()
        return true
    }

    private func aim() {
        for i in 0..<12 { lift[i].goal = rise.goal == 0 ? 0 : i == picked ? 1 : i == over ? 0.22 : 0 }
        near.goal = close == nil ? 0 : 1
        closer.goal = proud == nil ? 0 : 1
        let to = picked.map { BoardPlan.middle(BoardPlan.tile($0, style, first: chart.first)) } ?? .zero
        (yaw.goal, lean.goal) = (0.10 - to.x * 0.09, 1.02 - to.y * 0.05)
    }

    func land() {
        (rise.goal, drawn) = (1, style)
        aim()
        for i in lift.indices { lift[i].land() }
        for k in spots.indices { for i in 0..<3 { spots[k][i].land() } }
        yaw.land(); lean.land(); rise.land(); near.land(); closer.land()
    }

    /// Returns true while anything is still moving.
    func step(_ dt: Float) -> Bool {
        var moving = false
        for _ in 0..<4 {
            let part = dt / 4
            moving = false
            for i in lift.indices { moving = lift[i].step(part) || moving }
            for k in spots.indices { for i in 0..<3 { moving = spots[k][i].step(part) || moving } }
            moving = yaw.step(part) || moving
            moving = lean.step(part) || moving
            moving = rise.step(part) || moving
            moving = near.step(part) || moving
            moving = closer.step(part) || moving
        }
        if rise.goal == 0, rise.at < 0.06 {
            (drawn, rise.goal) = (style, 1)
            aim()
            return true
        }
        return moving
    }

    // MARK: The camera

    struct Lens {
        let eye, ahead, right, up: SIMD3<Float>
        let lean, yaw, far, zoom: Float
        /// Where the middle of the board is, as parts of the frame, and the points one unit of the lens covers.
        let middle: SIMD2<Float>
        let size: SIMD2<Float>, unit: Float

        func place(_ p: SIMD3<Float>) -> (CGPoint, scale: Float, far: Float) {
            let d = p - eye, z = simd_dot(d, ahead), k = zoom * unit / z
            return (CGPoint(x: CGFloat(size.x * middle.x + simd_dot(d, right) * k), y: CGFloat(size.y * middle.y - simd_dot(d, up) * k)), k, z)
        }
        /// The spot on the tiles under a point of the screen.
        func ground(_ p: CGPoint) -> SIMD2<Float> {
            let a = (Float(p.x) - size.x * middle.x) / unit, b = (size.y * middle.y - Float(p.y)) / unit
            let ray = ahead * zoom + right * a + up * b, t = (0.04 - eye.y) / ray.y
            return [eye.x + ray.x * t, eye.z + ray.z * t]
        }
    }

    func lens(_ frame: CGSize) -> Lens {
        let t = lean.at, y = yaw.at, far: Float = 4.6, size = SIMD2(Float(frame.width), Float(frame.height)), unit = min(size.y, size.x / (small ? 1 : 0.97))
        let eye = far * SIMD3<Float>(sin(y) * cos(t), sin(t), -cos(y) * cos(t))
        let ahead = -simd_normalize(eye), right = simd_normalize(simd_cross([0, 1, 0], ahead)), up = simd_cross(ahead, right)
        var zoom: Float = small ? 1.68 : 1.54, middle: SIMD2<Float> = small ? [0.52, 0.5] : [0.503, 0.5]
        if near.at > 0 {
            // Down to one planet: it slides to a fixed place while the lens closes in.
            let ball = balls[last], d = ball.middle - eye, z = simd_dot(d, ahead)
            zoom *= pow(3.4 / ball.size * 0.092, near.at)
            let to = SIMD2<Float>(0.466, 0.47) - SIMD2(simd_dot(d, right) / z * zoom * unit / size.x, -simd_dot(d, up) / z * zoom * unit / size.y)
            middle += (to - middle) * near.at
        }
        if closer.at > 0, let picked {
            // In the notch it only leans in, so the tile keeps its neighbours.
            let tile = BoardPlan.middle(BoardPlan.tile(picked, style, first: chart.first)), d = SIMD3<Float>(tile.x, 0.12, tile.y) - eye, z = simd_dot(d, ahead)
            zoom *= 1 + 1.3 * closer.at
            let to = SIMD2<Float>(0.5, 0.5) - SIMD2(simd_dot(d, right) / z * zoom * unit / size.x, -simd_dot(d, up) / z * zoom * unit / size.y)
            middle += (to - middle) * closer.at
        }
        return Lens(eye: eye, ahead: ahead, right: right, up: up, lean: t, yaw: y, far: far, zoom: zoom, middle: middle, size: size, unit: unit)
    }

    var balls: [Ball] {
        spots.indices.map { k in
            let up = lift[chart.house(k)].at, r = Self.sizes[k] * (small ? 1.2 : 1) * spots[k][2].at * (1 + 0.16 * up)
            let hop = min(1, hypot(spots[k][0].at - spots[k][0].goal, spots[k][1].at - spots[k][1].goal) * 2.2) * 0.16
            return Ball(planet: k, middle: [spots[k][0].at, 0.030 * rise.at + 0.105 * up + r + hop, spots[k][1].at], size: r)
        }
    }

    /// The planets on the screen, furthest first.
    func shown(_ lens: Lens) -> [Shown] {
        balls.map { ball in
            let (at, scale, far) = lens.place(ball.middle)
            return Shown(planet: ball.planet, at: at, radius: CGFloat(ball.size * scale), far: far)
        }
        .sorted { $0.far > $1.far }
    }

    enum Hit: Equatable { case planet(Int), house(Int) }
    func hit(_ p: CGPoint, in frame: CGSize) -> Hit? {
        guard near.at < 0.5 else { return nil }
        let lens = self.lens(frame)
        if !small, let ball = shown(lens).last(where: { hypot($0.at.x - p.x, $0.at.y - p.y) < $0.radius * 1.05 }) { return .planet(ball.planet) }
        let spot = lens.ground(p)
        return (0..<12).first { BoardPlan.holds(BoardPlan.tile($0, drawn, first: chart.first), spot) }.map(Hit.house)
    }

    // MARK: For the shader

    /// In the order `board` in Shaders.swift reads them.
    func numbers(_ lens: Lens, scale: Float, samples: Int) -> [SIMD4<Float>] {
        let two = lift.indices.sorted { lift[$0].at > lift[$1].at }.prefix(2)
        var out: [SIMD4<Float>] = [
            [lens.size.x * scale, lens.size.y * scale, lens.unit * scale, Float(samples)],
            [lens.lean, lens.far, lens.zoom, lens.yaw],
            [lens.middle.x, lens.middle.y, drawn == .south ? 1 : 0, max(rise.at, 0)],
            [lift[two[0]].at, lift[two[1]].at, small ? 1 : 0, 0],
        ]
        for house in two {
            var tile = BoardPlan.tile(house, drawn, first: chart.first)
            if tile.count == 3 { tile.append(tile[2]) }
            out += [[tile[0].x, tile[0].y, tile[1].x, tile[1].y], [tile[2].x, tile[2].y, tile[3].x, tile[3].y]]
        }
        return out + balls.map { SIMD4($0.middle, $0.size) }
    }
}

// MARK: - Drawing

extension Renderer {
    private static var inks: [String: MTLTexture] = [:]
    private static var faces: [String: MTLTexture] = [:]

    private func texture(_ image: CGImage) -> MTLTexture? {
        try? MTKTextureLoader(device: device).newTexture(cgImage: image, options: [.SRGB: false, .generateMipmaps: true, .textureStorageMode: MTLStorageMode.private.rawValue, .textureUsage: MTLTextureUsage.shaderRead.rawValue])
    }

    /// What is written on the tiles: the sign's number in a northern chart, a brass corner on the first house in a southern one.
    private func ink(_ scene: BoardScene) -> MTLTexture? {
        let chart = scene.chart, style = scene.drawn, key = "\(style)\(chart.first)\(chart.hasLagna)\(scene.small)"
        if let kept = Self.inks[key] { return kept }
        let side = 1024, half = CGFloat(side) / 2
        guard let canvas = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        func spot(_ p: SIMD2<Float>) -> CGPoint { CGPoint(x: half + CGFloat(p.x) * half, y: half + CGFloat(p.y) * half) }
        if style == .north, !scene.small {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas, flipped: false)
            for house in 0..<12 {
                let tile = BoardPlan.tile(house, .north, first: chart.first), middle = BoardPlan.middle(tile), isLarge = tile.count == 4
                let corner = isLarge ? SIMD2<Float>.zero : tile.first { abs($0.x) == 0.5 && abs($0.y) == 0.5 }!
                let at = spot(middle + (corner - middle) * (isLarge ? 0.70 : 0.66))
                let word = NSAttributedString(string: "\((chart.first + house) % 12 + 1)", attributes: [.font: NSFont.systemFont(ofSize: half * 0.072, weight: .medium), .foregroundColor: NSColor(white: 0.85, alpha: 0.62)])
                let size = word.size()
                word.draw(at: CGPoint(x: at.x - size.width / 2, y: at.y - size.height / 2))
            }
            NSGraphicsContext.restoreGraphicsState()
        } else if style == .south, chart.hasLagna {
            let corner = BoardPlan.tile(0, .south, first: chart.first)[0]
            // A brass corner let into the tile, from one edge to the other.
            canvas.setFillColor(CGColor(srgbRed: 0.80, green: 0.56, blue: 0.28, alpha: 1))
            canvas.move(to: spot(corner))
            canvas.addLine(to: spot(corner + [0, -0.125]))
            canvas.addLine(to: spot(corner + [0.125, 0]))
            canvas.fillPath()
        }
        if Self.inks.count > 6 { Self.inks.removeAll() }
        Self.inks[key] = canvas.makeImage().flatMap(texture)
        return Self.inks[key]
    }

    /// Each planet is drawn once, large, and then only moved.
    private func face(_ planet: Int, _ elongation: Double) -> MTLTexture? {
        let isMoon = planet == Graha.moon.rawValue, key = isMoon ? "moon\(Int(elongation))" : "\(planet)"
        if let kept = Self.faces[key] { return kept }
        let e = elongation * .pi / 180
        let inputs = isMoon ? Inputs(a: SIMD4(Float(cos(e)), Float(sin(e)), 0, 0), b: SIMD4(0.91, 0.71, 0.31, 1)) : Inputs(a: SIMD4(Float(planet), 0, 0, 0))
        Self.faces[key] = image(isMoon ? .moon : .planet, inputs, size: CGSize(width: 640, height: 640), scale: 1).flatMap(texture)
        return Self.faces[key]
    }

    func board(_ scene: BoardScene, _ pass: MTLRenderPassDescriptor, size: CGSize, scale: CGFloat, samples: Int, finish done: (MTLCommandBuffer) -> Void) {
        // Pictures are made before the pass is opened: each has a pass of its own.
        let ink = self.ink(scene), faces = scene.chart.signs.indices.map { face($0, scene.chart.elongation) }
        guard let ink, let buffer = queue.makeCommandBuffer(), let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        let lens = scene.lens(size), numbers = scene.numbers(lens, scale: Float(scale), samples: samples)
        encoder.setRenderPipelineState(tiles)
        encoder.setFragmentBytes(numbers, length: MemoryLayout<SIMD4<Float>>.stride * numbers.count, index: 0)
        encoder.setFragmentTexture(ink, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.setRenderPipelineState(stood)
        for one in scene.shown(lens) {
            guard let face = faces[one.planet] else { continue }
            // The drawings leave room in their frame for glow and rings. Saturn is measured across its rings.
            let half = Float(one.radius) * (one.planet == 6 ? 0.62 / 0.41 : one.planet == 0 ? 1 / 0.72 : 1 / 0.80)
            var place = SIMD4(Float(one.at.x) / lens.size.x * 2 - 1, 1 - Float(one.at.y) / lens.size.y * 2, half / lens.size.x * 2, half / lens.size.y * 2)
            encoder.setVertexBytes(&place, length: MemoryLayout<SIMD4<Float>>.stride, index: 0)
            encoder.setFragmentTexture(face, index: 0)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }
        encoder.endEncoding()
        done(buffer)
        buffer.commit()
    }

    func image(_ scene: BoardScene, size: CGSize) -> CGImage? {
        picture(Int(size.width * 2), Int(size.height * 2)) { pass, done in board(scene, pass, size: size, scale: 2, samples: 8, finish: done) }
    }
}

// MARK: - The view

public struct Board: View {
    let chart: BoardChart
    /// 0 to 11.
    let picked: Int?
    let near: Graha?
    /// In the notch: closer, with no numbers, and only the houses can be pressed.
    let small: Bool
    /// The one planet the picture is about, drawn larger.
    let proud: Graha?
    let press: (Int) -> Void
    let visit: (Graha) -> Void
    /// Pressed while a planet is close: back up to the board.
    let leave: () -> Void
    @State private var scene: BoardScene
    @State private var beat = 0
    @Environment(\.chartStyle) private var style
    @Environment(\.naadiStill) private var still
    @Environment(\.isBehind) private var isBehind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(_ chart: BoardChart, style: ChartStyle, picked: Int? = nil, near: Graha? = nil, small: Bool = false, proud: Graha? = nil, press: @escaping (Int) -> Void = { _ in }, visit: @escaping (Graha) -> Void = { _ in }, leave: @escaping () -> Void = {}) {
        (self.chart, self.picked, self.near, self.small, self.proud, self.press, self.visit, self.leave) = (chart, picked, near, small, proud, press, visit, leave)
        _scene = State(initialValue: BoardScene(chart, style, small: small))
    }

    public var body: some View {
        GeometryReader { geo in
            Group {
                if Renderer.shared == nil {
                    KundliChart(style: style, first: chart.first, hasLagna: chart.hasLagna, places: Graha.allCases.map { ($0, chart.signs[$0.rawValue]) }).padding(small ? 16 : 48).frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if still {
                    if let image = picture(geo.size) { Image(decorative: image, scale: 2) }
                } else {
                    BoardSurface(scene: scene, chart: chart, style: style, small: small, picked: picked, near: near?.rawValue, proud: proud?.rawValue, jumps: reduceMotion, beat: beat)
                }
            }
            .contentShape(Rectangle()).background { Touchable(name: "board") }
            .onContinuousHover { phase in
                guard !isBehind else { return }
                var house: Int?
                if case .active(let p) = phase, case .house(let one) = scene.hit(p, in: geo.size) { house = one }
                if scene.point(at: house) { beat += 1 }
            }
            .onTapGesture(coordinateSpace: .local) { p in
                switch scene.hit(p, in: geo.size) {
                case .planet(let one): visit(Graha(rawValue: one)!)
                case .house(let one): press(one)
                case nil: if near != nil { leave() }
                }
            }
        }
        .accessibilityElement(children: .contain).accessibilityLabel("Your chart")
        .accessibilityChildren {
            ForEach(0..<12, id: \.self) { house in
                let here = Graha.allCases.filter { chart.house($0.rawValue) == house }.map(\.english)
                Button(HouseName.all[house].title) { press(house) }
                    .accessibilityValue(here.isEmpty ? "Empty" : here.joined(separator: ", ")).accessibilityAddTraits(house == picked ? .isSelected : [])
            }
        }
    }

    private func picture(_ size: CGSize) -> CGImage? {
        scene.set(chart, style, small: small, picked: picked, close: near?.rawValue, proud: proud?.rawValue)
        scene.land()
        _ = beat
        return Renderer.shared?.image(scene, size: size)
    }
}

private struct BoardSurface: NSViewRepresentable {
    let scene: BoardScene
    let chart: BoardChart
    let style: ChartStyle
    let small: Bool
    let picked: Int?
    let near: Int?
    let proud: Int?
    let jumps: Bool
    /// Changes when the pointer moves to another tile, to wake the drawing.
    let beat: Int

    final class Table: MTKView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeCoordinator() -> Coordinator { Coordinator(scene) }

    func makeNSView(context: Context) -> Table {
        let view = Table(frame: .zero, device: Renderer.shared?.device)
        view.colorPixelFormat = Renderer.format
        view.preferredFramesPerSecond = 60
        view.delegate = context.coordinator
        // The first time, everything is already in its place.
        scene.set(chart, style, small: small, picked: picked, close: near, proud: proud)
        scene.land()
        return view
    }

    func updateNSView(_ view: Table, context: Context) {
        scene.set(chart, style, small: small, picked: picked, close: near, proud: proud)
        context.coordinator.jumps = jumps
        view.isPaused = false
    }

    static func dismantleNSView(_ view: Table, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        let scene: BoardScene
        var jumps = false
        private var last = 0.0

        init(_ scene: BoardScene) { self.scene = scene }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { view.isPaused = false }

        func draw(in view: MTKView) {
            guard view.drawableSize.width > 1, view.bounds.width > 1, let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable else { return }
            let now = CACurrentMediaTime(), dt = min(now - last, 1.0 / 30)
            last = now
            if jumps { scene.land() }
            let moving = !jumps && scene.step(Float(dt))
            // One sample while it moves, eight for the picture it rests on.
            Renderer.shared?.board(scene, pass, size: view.bounds.size, scale: view.drawableSize.width / view.bounds.width, samples: moving ? 1 : 8) { $0.present(drawable) }
            if !moving { view.isPaused = true }
        }
    }
}
