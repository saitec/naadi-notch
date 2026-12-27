//
//  Medal.swift
//  NaadiUI
//
//  Medals struck in metal and filled with enamel. One is a flat drawing first: an
//  outline and the wires laid across it. The wires are raised in metal, and every
//  gap they leave becomes a cell of enamel, so a new pattern needs no new model.
//

import AppKit
import CoreText
import MetalKit
import NaadiKit
import SceneKit
import SwiftUI

// MARK: - The drawing

/// What makes two medals look the same. Everything else about an award is words.
struct MedalDesign: Hashable {
    enum Pattern: Hashable { case rays, moons, star(Int), petals(Int), rings, diamond, dial(Int), chart }
    enum Metal: Hashable { case gold, silver, copper }
    let pattern: Pattern
    let metal: Metal
    let graha: Graha
    let mark: Award.Mark
    /// Unlit, for one still to come.
    let isDark: Bool
    let back: String

    /// One for show, before there is a chart to strike it from.
    init(_ pattern: Pattern, _ metal: Metal, _ graha: Graha, _ mark: Award.Mark) { (self.pattern, self.metal, self.graha, self.mark, isDark, back) = (pattern, metal, graha, mark, false, "") }

    init(_ award: Award) {
        (graha, mark, isDark) = (award.graha, award.mark, !award.isEarned)
        metal = award.id.hasPrefix("years") || award.id.hasPrefix("saturn") ? .silver : award.id.hasPrefix("moons") || award.id.hasPrefix("home") || award.id == "elements" ? .copper : award.graha == .moon ? .silver : .gold
        switch (award.id, award.mark) {
        case ("elements", _): pattern = .petals(4)
        case ("star", _): pattern = .dial(27)
        case ("saturn-eighth", _): pattern = .star(8)
        case ("best-day", _): pattern = .star(12)
        case ("same", _), (_, .sign): pattern = .chart
        case (_, .number(let n)): pattern = .dial(n < 130 ? 12 : award.graha == .sun ? 20 : 8)
        case (_, .graha(let g)) where award.id.hasPrefix("home"): pattern = .dial(g == .jupiter ? 12 : g == .saturn ? 10 : 9)
        case (_, .graha(let own)):
            switch award.partner ?? own {
            case .sun: pattern = .rays
            case .moon: pattern = .moons
            case .mars: pattern = .star(5)
            case .mercury: pattern = .petals(8)
            case .jupiter: pattern = .petals(6)
            case .venus: pattern = .petals(5)
            case .saturn: pattern = .rings
            case .rahu, .ketu: pattern = .diamond
            }
        }
        switch award.state {
        case .earned(let day), .ahead(let day): back = day.formatted(.dateTime.year())
        case .now(let window): back = window.start.formatted(.dateTime.year()) + " – " + window.end.formatted(.dateTime.year())
        }
    }

    /// Two hues, from one side of the medal to the other.
    fileprivate var hues: (Double, Double, Double) {
        switch graha {
        case .sun: return (0.11, 0.04, 0.95)
        case .moon: return (0.55, 0.68, 0.50)
        case .mars: return (0.99, 0.93, 0.85)
        case .mercury: return (0.40, 0.50, 0.75)
        case .jupiter: return (0.14, 0.08, 0.92)
        case .venus: return (0.92, 0.77, 0.62)
        case .saturn: return (0.58, 0.67, 0.80)
        case .rahu: return (0.76, 0.66, 0.70)
        case .ketu: return (0.48, 0.57, 0.65)
        }
    }

    /// The outline, and the wires on it, ten units across.
    fileprivate func drawing() -> (outline: CGPath, wires: CGPath, heart: CGFloat) {
        let wide: CGFloat = 0.30
        func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), transform: nil) }
        func wire(_ path: CGPath, _ width: CGFloat = 0.30) -> CGPath { path.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 4) }
        func turn(_ i: Int, _ n: Int, _ r: CGFloat, _ from: CGFloat = 90) -> CGPoint { let a = (from + 360 * CGFloat(i) / CGFloat(n)) * .pi / 180; return CGPoint(x: cos(a) * r, y: sin(a) * r) }
        func lines(_ pairs: [(CGPoint, CGPoint)]) -> CGPath { let p = CGMutablePath(); for (a, b) in pairs { p.move(to: a); p.addLine(to: b) }; return p }
        /// A rounded edge that swells and dips `n` times.
        func scallop(_ n: Int, _ r: CGFloat, _ deep: CGFloat) -> CGPath {
            let p = CGMutablePath()
            for i in 0..<360 { let a = CGFloat(i) * .pi / 180, d = r + deep * cos(a * CGFloat(n)); let at = CGPoint(x: sin(a) * d, y: cos(a) * d); i == 0 ? p.move(to: at) : p.addLine(to: at) }
            p.closeSubpath()
            return p
        }
        func rounded(_ side: CGFloat, _ r: CGFloat, turned: Bool = false) -> CGPath {
            var spin = CGAffineTransform(rotationAngle: turned ? .pi / 4 : 0)
            return CGPath(roundedRect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side), cornerWidth: r, cornerHeight: r, transform: &spin)
        }
        /// Keeps the wires inside, and lays a rim round the edge.
        func rimmed(_ outline: CGPath, _ inside: [CGPath], _ heart: CGFloat) -> (CGPath, CGPath, CGFloat) {
            let rim = wire(outline, wide * 2.4).intersection(outline)
            var all = inside.reduce(rim) { $0.union($1.intersection(outline)) }
            if heart > 0 { all = all.subtracting(circle(0, 0, heart)).union(wire(circle(0, 0, heart))) }
            return (outline, all, heart)
        }
        switch pattern {
        case .petals(let n):
            let out: CGFloat = n == 4 ? 2.45 : n == 5 ? 2.75 : n == 6 ? 2.9 : 3.15, r: CGFloat = n == 4 ? 2.5 : n == 5 ? 2.2 : n == 6 ? 2.05 : 1.75
            let petals = (0..<n).map { i in let c = turn(i, n, out, n == 6 ? 60 : n == 4 ? 45 : 90); return circle(c.x, c.y, r) }
            let outline = petals.dropFirst().reduce(petals[0]) { $0.union($1) }.union(circle(0, 0, out))
            return rimmed(outline, petals.map { wire($0) }, 2.25)
        case .rays:
            let points = 12
            // Every point joined to the one five on: a star that weaves through itself.
            let star = lines((0..<points).map { (turn($0, points, 4.6), turn($0 + 5, points, 4.6)) })
            return rimmed(scallop(points, 4.75, 0.25), [wire(star, 0.22)], 2.1)
        case .star(let n):
            let p = CGMutablePath(), dip: CGFloat = n == 5 ? 3.35 : n == 8 ? 3.75 : 4.05, tip: CGFloat = n == 5 ? 5.2 : 4.85
            for i in 0..<(2 * n) { let at = turn(i, 2 * n, i % 2 == 0 ? tip : dip); i == 0 ? p.move(to: at) : p.addLine(to: at) }
            p.closeSubpath()
            let outline = p.union(p.copy(strokingWithWidth: 0.9, lineCap: .round, lineJoin: .round, miterLimit: 4))
            return rimmed(outline, [wire(lines((0..<(2 * n)).map { (.zero, turn($0, 2 * n, 5.8)) }), n == 5 ? 0.24 : 0.2)], n == 12 ? 3.0 : 2.15)
        case .moons:
            // The edges of a Moon through a month, pole to pole.
            let edges = [0.36, 0.70].map { k in wire(CGPath(ellipseIn: CGRect(x: -4.9 * k, y: -4.9, width: 9.8 * k, height: 9.8), transform: nil), 0.24) }
            return rimmed(circle(0, 0, 4.9), edges + [wire(lines([(CGPoint(x: -5, y: 0), CGPoint(x: 5, y: 0))]), 0.24)], 2.15)
        case .rings:
            var lean = CGAffineTransform(rotationAngle: 0.42)
            let orbit = CGPath(ellipseIn: CGRect(x: -5.5, y: -1.75, width: 11, height: 3.5), transform: &lean)
            let outline = circle(0, 0, 4.3).union(orbit)
            return rimmed(outline, [wire(circle(0, 0, 4.15), 0.26), wire(circle(0, 0, 3.1), 0.22), wire(orbit, 0.26)], 2.0)
        case .diamond:
            // A northern birth chart, stood on its corner.
            let a: CGFloat = 5.0
            let inner = lines([(CGPoint(x: -a, y: 0), CGPoint(x: a, y: 0)), (CGPoint(x: 0, y: -a), CGPoint(x: 0, y: a)),
                               (CGPoint(x: -2.5, y: 2.5), CGPoint(x: 2.5, y: 2.5)), (CGPoint(x: 2.5, y: 2.5), CGPoint(x: 2.5, y: -2.5)), (CGPoint(x: 2.5, y: -2.5), CGPoint(x: -2.5, y: -2.5)), (CGPoint(x: -2.5, y: -2.5), CGPoint(x: -2.5, y: 2.5))])
            return rimmed(rounded(7.3, 1.1, turned: true), [wire(inner, 0.24)], 1.85)
        case .dial(let n):
            let ticks = wire(lines((0..<n).map { (turn($0, n, 3), turn($0, n, 5.4)) }), n > 20 ? 0.16 : 0.22)
            if case .graha = mark {
                // Two hoops: the road round the sky, and home in the middle.
                return rimmed(scallop(n, 4.85, n > 20 ? 0.09 : 0.16), [wire(circle(0, 0, 3.45), 0.24), ticks.subtracting(circle(0, 0, 3.45))], 2.2)
            }
            return rimmed(scallop(n, 4.8, n > 12 ? 0.10 : 0.16), [ticks], 3.35)
        case .chart:
            // A southern birth chart: twelve boxes round an open middle.
            let s: CGFloat = 8.8, q = s / 4
            var pairs: [(CGPoint, CGPoint)] = []
            for i in [-1, 0, 1] as [CGFloat] {
                let reach = i == 0 ? q : 2 * q
                pairs += [(CGPoint(x: i * q, y: 2 * q), CGPoint(x: i * q, y: i == 0 ? reach : -2 * q)), (CGPoint(x: 2 * q, y: i * q), CGPoint(x: i == 0 ? reach : -2 * q, y: i * q))]
            }
            pairs += [(CGPoint(x: 0, y: -2 * q), CGPoint(x: 0, y: -q)), (CGPoint(x: -2 * q, y: 0), CGPoint(x: -q, y: 0))]
            return rimmed(rounded(s, 2.0), [wire(lines(pairs), 0.24)], 0)
        }
    }

    // MARK: Struck letters

    fileprivate func markPath() -> CGPath {
        switch mark {
        case .graha(let g): return Self.letters(["☉", "☽", "♂", "☿", "♃", "♀", "♄", "☊", "☋"][g.rawValue], font: "AppleSymbols", fit: pattern == .diamond ? 2.25 : 2.75, bolder: 0.20)
        case .sign(let s): return Self.letters(["♈", "♉", "♊", "♋", "♌", "♍", "♎", "♏", "♐", "♑", "♒", "♓"][s] + "\u{FE0E}", font: "AppleSymbols", fit: 3.0, bolder: 0.20)
        case .number(let n): return Self.letters(n >= 10_000 && n % 1000 == 0 ? "\(n / 1000)K" : "\(n)", font: nil, fit: pattern == .star(12) ? 3.9 : 4.6)
        }
    }

    /// Words as one outline, centred, no wider or taller than `fit`.
    fileprivate static func letters(_ text: String, font name: String?, fit: CGFloat, bolder: CGFloat = 0) -> CGPath {
        let size: CGFloat = 10
        var font = NSFont.systemFont(ofSize: size, weight: .bold)
        if let round = font.fontDescriptor.withDesign(.rounded) { font = NSFont(descriptor: round, size: size) ?? font }
        if let name { font = NSFont(name: name, size: size) ?? font }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        let all = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let count = CTRunGetGlyphCount(run), used = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
            var glyphs = [CGGlyph](repeating: 0, count: count), places = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(), &glyphs); CTRunGetPositions(run, CFRange(), &places)
            for (glyph, at) in zip(glyphs, places) { if let one = CTFontCreatePathForGlyph(used, glyph, nil) { all.addPath(one, transform: CGAffineTransform(translationX: at.x, y: at.y)) } }
        }
        let box = all.boundingBoxOfPath
        guard box.width > 0, box.height > 0 else { return all }
        let scale = min(fit / box.width, fit * (name == nil ? 0.62 : 1) / box.height)
        var move = CGAffineTransform(scaleX: scale, y: scale).translatedBy(x: -box.midX, y: -box.midY)
        let path = all.copy(using: &move)!.normalized()
        return bolder > 0 ? path.union(path.copy(strokingWithWidth: bolder, lineCap: .round, lineJoin: .round, miterLimit: 4)) : path
    }

    // MARK: The model

    /// The whole medal, facing +z, about ten units across.
    fileprivate func node() -> SCNNode {
        let medal = SCNNode(), (outline, wires, _) = drawing()
        let bright = metalLook()
        func solid(_ path: CGPath, _ depth: CGFloat, _ z: CGFloat, _ look: SCNMaterial, chamfer: CGFloat = 0.07) {
            let bezier = NSBezierPath(cgPath: path)
            bezier.flatness = 0.012
            let shape = SCNShape(path: bezier, extrusionDepth: depth)
            shape.chamferRadius = chamfer
            shape.chamferProfile = Self.round
            shape.materials = [look]
            let node = SCNNode(geometry: shape)
            node.position.z = z
            medal.addChildNode(node)
        }
        solid(outline, 0.62, 0, bright, chamfer: 0.20)
        solid(wires, 0.40, 0.33, bright, chamfer: 0.10)
        // Whatever the wires leave open is a cell.
        for cell in outline.subtracting(wires).componentsSeparated() {
            let box = cell.boundingBoxOfPath
            guard box.width > 0.12, box.height > 0.12 else { continue }
            let far = hypot(box.midX, box.midY), isHeart = far < 0.25
            solid(cell, 0.16, 0.30, enamel(across: Double((box.midX - box.midY) / 9 + 0.5), depth: isHeart ? 0 : Double(far / 5)), chamfer: 0.02)
        }
        solid(markPath(), 0.40, 0.42, bright, chamfer: 0.09)
        // The other side: when, and whose.
        // Darkened metal, as if the years had settled into the letters.
        let rear = SCNNode(), ink = metalLook()
        ink.multiply.contents = NSColor(white: isDark ? 1 : 0.30, alpha: 1)
        if isDark { ink.diffuse.contents = NSColor(white: 0.62, alpha: 1) }
        for (text, fit, y) in [(back, 5.2, 0.75), ("நாடி", 2.6, -1.35)] as [(String, CGFloat, CGFloat)] {
            var move = CGAffineTransform(translationX: 0, y: y)
            let bezier = NSBezierPath(cgPath: Self.letters(text, font: nil, fit: fit).copy(using: &move)!)
            bezier.flatness = 0.012
            let shape = SCNShape(path: bezier, extrusionDepth: 0.24)
            (shape.chamferRadius, shape.materials) = (0.05, [ink])
            rear.addChildNode(SCNNode(geometry: shape))
        }
        rear.eulerAngles.y = .pi
        rear.position.z = -0.32
        medal.addChildNode(rear)
        return medal
    }

    /// Edges that roll over instead of being cut.
    private static let round: NSBezierPath = {
        let p = NSBezierPath()
        p.move(to: NSPoint(x: 0, y: 1))
        for i in 1...6 { let a = Double(i) / 6 * .pi / 2; p.line(to: NSPoint(x: sin(a), y: cos(a))) }
        return p
    }()

    /// Bends the light as if the face were gently domed. A dead flat face reflects one spot of the room and looks painted.
    private static func dome(_ k: Double) -> [SCNShaderModifierEntryPoint: String] {
        [.geometry: "_geometry.normal = normalize(_geometry.normal + float3(_geometry.position.xy * \(k), 0.0) * abs(_geometry.normal.z));"]
    }

    private func metalLook() -> SCNMaterial {
        let look = SCNMaterial()
        look.lightingModel = .physicallyBased
        look.metalness.contents = 1.0
        look.roughness.contents = isDark ? 0.40 : 0.20
        look.shaderModifiers = Self.dome(0.085)
        let tone: (Double, Double, Double) = isDark ? (0.36, 0.36, 0.38) : metal == .gold ? (1.0, 0.82, 0.52) : metal == .copper ? (1.0, 0.70, 0.55) : (0.94, 0.95, 0.98)
        look.diffuse.contents = NSColor(srgbRed: tone.0, green: tone.1, blue: tone.2, alpha: 1)
        return look
    }

    private func enamel(across: Double, depth: Double) -> SCNMaterial {
        let look = SCNMaterial(), (from, to, rich) = hues, t = min(max(across, 0), 1)
        look.lightingModel = .physicallyBased
        look.metalness.contents = 0.0
        look.roughness.contents = 0.30
        look.shaderModifiers = Self.dome(0.05)
        look.clearCoat.contents = isDark ? 0.2 : 1.0
        look.clearCoatRoughness.contents = 0.06
        let hue = (from + (to - from) * t).truncatingRemainder(dividingBy: 1)
        // The middle is palest, so the raised mark reads against it.
        look.diffuse.contents = isDark ? NSColor(white: 0.10 + 0.04 * (1 - depth), alpha: 1)
            : NSColor(hue: hue, saturation: rich * (0.58 + 0.50 * depth), brightness: 1.0 - 0.20 * depth * (0.2 + 0.8 * t), alpha: 1)
        return look
    }

    fileprivate func scene() -> (SCNScene, SCNNode) {
        let scene = SCNScene(), medal = node(), stand = SCNNode()
        scene.background.contents = NSColor.clear
        scene.lightingEnvironment.contents = Self.studio
        scene.lightingEnvironment.intensity = isDark ? 0.9 : 1.7
        stand.addChildNode(medal)
        scene.rootNode.addChildNode(stand)
        let eye = SCNNode()
        eye.camera = SCNCamera()
        eye.camera!.fieldOfView = 24
        eye.camera!.wantsHDR = false
        eye.position = SCNVector3(0, 0, 28)
        scene.rootNode.addChildNode(eye)
        let key = SCNNode()
        key.light = SCNLight()
        (key.light!.type, key.light!.intensity) = (.directional, isDark ? 120 : 420)
        key.eulerAngles = SCNVector3(-0.75, -0.55, 0)
        scene.rootNode.addChildNode(key)
        return (scene, medal)
    }

    /// A dark studio with a few soft lamps: what the metal has to reflect.
    private static let studio: CGImage = {
        let w = 1024, h = 512
        let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        func fill(_ g: CGFloat) { c.setFillColor(CGColor(gray: g, alpha: 1)) }
        let falloff = CGGradient(colorsSpace: nil, colors: [CGColor(gray: 0.10, alpha: 1), CGColor(gray: 0.34, alpha: 1), CGColor(gray: 0.74, alpha: 1)] as CFArray, locations: [0, 0.5, 1])!
        c.drawLinearGradient(falloff, start: .zero, end: CGPoint(x: 0, y: h), options: [])
        for (x, y, lw, lh, g) in [(120, 330, 220, 110, 1.0), (470, 360, 130, 130, 1.0), (640, 190, 60, 250, 0.95), (880, 300, 90, 150, 0.9), (330, 110, 70, 120, 0.7)] as [(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)] {
            c.setShadow(offset: .zero, blur: 40, color: CGColor(gray: g, alpha: 1))
            fill(g)
            c.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: lw, height: lh), cornerWidth: 24, cornerHeight: 24, transform: nil))
            c.fillPath()
        }
        return c.makeImage()!
    }()
}

// MARK: - Small ones, photographed once

/// Takes each design's picture once and keeps it. Off the main thread.
actor Mint {
    static let shared = Mint()
    private var kept: [MedalDesign: CGImage] = [:]
    private lazy var camera = MTLCreateSystemDefaultDevice().map { SCNRenderer(device: $0) }

    func picture(_ design: MedalDesign) -> CGImage? {
        if let one = kept[design] { return one }
        let one = Self.shoot(design, camera)
        kept[design] = one
        return one
    }

    static func shoot(_ design: MedalDesign, _ camera: SCNRenderer?, turned: Double = 0) -> CGImage? {
        guard let camera else { return nil }
        let (scene, medal) = design.scene()
        // Turned a touch, so the thickness shows.
        medal.eulerAngles = SCNVector3(-0.10, 0.24 + turned, 0)
        camera.scene = scene
        defer { camera.scene = nil }
        return camera.snapshot(atTime: 0, with: CGSize(width: 420, height: 420), antialiasingMode: .multisampling4X).cgImage(forProposedRect: nil, context: nil, hints: nil)
    }
}

/// A medal in a grid or on a card.
struct SmallMedal: View {
    let design: MedalDesign
    let size: CGFloat
    @State private var picture: CGImage?
    @Environment(\.naadiStill) private var still

    init(award: Award, size: CGFloat) { self.init(design: MedalDesign(award), size: size) }
    init(design: MedalDesign, size: CGFloat) { (self.design, self.size) = (design, size) }

    var body: some View {
        ZStack {
            Circle().fill(.white.opacity(picture == nil ? 0.05 : 0)).padding(size * 0.1)
            if let picture { Image(decorative: picture, scale: 1).resizable().interpolation(.high).transition(.opacity) }
        }
        .frame(width: size, height: size)
        // The big one is what the eye goes to, so it is struck first.
        .task(id: design, priority: size > 200 ? .high : .utility) {
            let one = await Mint.shared.picture(design)
            if still { picture = one } else { withAnimation(.easeOut(duration: 0.25)) { picture = one } }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The large one, to turn in the hand

/// Drag to spin it. Let go and it carries on to whichever face it was heading for.
struct LargeMedal: View {
    let award: Award
    @State private var angle = -Double.pi * 0.85
    @State private var tilt = 0.0
    @State private var held: (angle: Double, x: Double)?
    @State private var live = Live()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.naadiStill) private var still

    /// Where the medal really is while a spring carries it, so a hand can catch it there.
    fileprivate final class Live { var angle = 0.0; var medal: SCNNode? }

    var body: some View {
        GeometryReader { geo in
            Group {
                if still { SmallMedal(award: award, size: min(geo.size.width, geo.size.height)).frame(maxWidth: .infinity, maxHeight: .infinity) }
                // Square, because the camera fits its height: in a tall space the sides would be cut off.
                else { Turn(angle: angle, tilt: tilt, design: MedalDesign(award), live: live).aspectRatio(1, contentMode: .fit).frame(maxWidth: .infinity, maxHeight: .infinity) }
            }
            .allowsHitTesting(false)
            // One gesture on a clear sheet above the scene does both: a press that goes nowhere turns it over.
            .overlay { Color.clear.contentShape(Rectangle()).gesture(DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    guard held != nil || hypot(drag.translation.width, drag.translation.height) > 2 else { return }
                    if held == nil { held = (angle: live.angle, x: Double(drag.location.x)) }
                    var quick = Transaction(animation: nil)
                    quick.disablesAnimations = true
                    withTransaction(quick) {
                        angle = held!.angle + (Double(drag.location.x) - held!.x) / 110
                        tilt = max(-0.5, min(0.5, drag.translation.height / 260))
                    }
                }
                .onEnded { drag in
                    guard held != nil else { over(); return }
                    held = nil
                    // How far a hand's flick would carry it, then the nearest face to that.
                    let speed = drag.velocity.width / 110, rest = angle + speed * 0.32, face = (rest / .pi).rounded() * .pi
                    withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .interpolatingSpring(mass: 1, stiffness: 42, damping: 10, initialVelocity: abs(face - angle) > 0.01 ? speed / (face - angle) : 0)) { (angle, tilt) = (face, 0) }
                }) }
            .onHover { ($0 ? NSCursor.openHand : .arrow).set() }
        }
        .onAppear {
            guard !reduceMotion, !still else { angle = 0; return }
            withAnimation(.spring(response: 0.95, dampingFraction: 0.82).delay(0.10)) { angle = 0 }
        }
        .accessibilityElement().accessibilityLabel("Medal: \(award.title)").accessibilityAddTraits(.isButton).accessibilityHint("Turns it over").accessibilityAction { over() }
    }

    private func over() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.6, dampingFraction: 0.86)) { angle = ((angle / .pi).rounded() + 1) * .pi }
    }

    private struct Turn: View, Animatable {
        var angle: Double
        var tilt: Double
        let design: MedalDesign
        let live: Live
        var animatableData: AnimatablePair<Double, Double> {
            get { .init(angle, tilt) }
            set { (angle, tilt) = (newValue.first, newValue.second) }
        }
        var body: some View { Stand(angle: angle, tilt: tilt, design: design, live: live) }
    }

    /// Drawn by the same camera as the small ones, so both have the same light on their metal.
    private struct Stand: NSViewRepresentable {
        let angle: Double
        let tilt: Double
        let design: MedalDesign
        let live: Live

        func makeNSView(context: Context) -> Plate {
            let (scene, medal) = design.scene()
            live.medal = medal
            return Plate(scene)
        }
        func updateNSView(_ view: Plate, context: Context) {
            live.angle = angle
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            live.medal?.eulerAngles = SCNVector3(tilt - 0.10, angle + 0.24, 0)
            SCNTransaction.commit()
            view.needsDisplay = true
        }
    }

    /// Draws only when the medal turns.
    private final class Plate: MTKView, MTKViewDelegate, Pictured {
        private let camera: SCNRenderer?
        private let queue: MTLCommandQueue?

        init(_ scene: SCNScene) {
            let device = MTLCreateSystemDefaultDevice()
            camera = device.map { SCNRenderer(device: $0) }
            queue = device?.makeCommandQueue()
            super.init(frame: .zero, device: device)
            camera?.scene = scene
            camera?.pointOfView = scene.rootNode.childNodes.first { $0.camera != nil }
            (colorPixelFormat, depthStencilPixelFormat, sampleCount) = (.bgra8Unorm_srgb, .depth32Float, 4)
            (isPaused, enableSetNeedsDisplay, autoResizeDrawable) = (true, true, false)
            clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            layer?.isOpaque = false
            delegate = self
        }
        required init(coder: NSCoder) { fatalError("Made in code") }

        override func layout() {
            super.layout()
            // Twice the points on any screen, so the thin wires stay smooth.
            let scale = max(2, window?.backingScaleFactor ?? 2)
            drawableSize = CGSize(width: bounds.width * scale, height: bounds.height * scale)
            needsDisplay = true
        }
        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
        func draw(in view: MTKView) {
            guard drawableSize.width > 0, let camera, let pass = currentRenderPassDescriptor, let drawable = currentDrawable, let buffer = queue?.makeCommandBuffer() else { return }
            camera.render(atTime: 0, viewport: CGRect(origin: .zero, size: drawableSize), commandBuffer: buffer, passDescriptor: pass)
            buffer.present(drawable)
            buffer.commit()
        }
        func picture() -> NSImage? { camera?.snapshot(atTime: 0, with: CGSize(width: 420, height: 420), antialiasingMode: .multisampling4X) }
        /// SwiftUI has the drag; the medal must not take it.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}

/// A view on the graphics card that can hand over what it shows, for the button test.
public protocol Pictured: NSView { func picture() -> NSImage? }

/// Every medal side by side, for looking at them together. Pictures only.
public struct MedalWall: View {
    let awards: [Award]
    let backs: Bool
    public init(awards: [Award], backs: Bool = false) { (self.awards, self.backs) = (awards, backs) }
    public var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 14) {
            ForEach(awards) { one in
                VStack(spacing: 6) { if backs, let camera = MTLCreateSystemDefaultDevice().map({ SCNRenderer(device: $0) }), let one = Mint.shoot(MedalDesign(one), camera, turned: .pi) { Image(decorative: one, scale: 1).resizable().frame(width: 150, height: 150) } else { SmallMedal(award: one, size: 150) }; Text(one.title).font(.system(size: 13, weight: .semibold)).foregroundStyle(one.isEarned ? .white : .gray).lineLimit(1) }
            }
        }
        .padding(20)
    }
}
