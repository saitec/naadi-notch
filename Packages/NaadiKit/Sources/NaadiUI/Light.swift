//
//  Light.swift
//  NaadiUI
//
//  The light behind a picture: a sheet of liquid in one planet's colours. It
//  flows slowly, leans away from the pointer, slides as the menu moves and
//  changes colour with the chosen planet. It is drawn at half a point to the
//  pixel, thirty times a second, and only while it can be seen.
//

import MetalKit
import NaadiKit
import SwiftUI

extension Graha {
    /// Its five colours on a wall: deep, main, a neighbour, bright, and the light that falls on it.
    /// All but the last two are held dark enough for white words. Rows and lines of text stay off it.
    var wall: [UInt32] {
        let all: [[UInt32]] = [
            [0xA82A00, 0xFF7A14, 0xFF4B3A, 0xFFC93C, 0xFFF3D6], // sun
            [0x0A4BD0, 0x3A84FF, 0x6C74FF, 0x66E4FF, 0xECF8FF], // moon
            [0x8A0A22, 0xE8322E, 0xFF3F78, 0xFF8E50, 0xFFE6DA], // mars
            [0x00604F, 0x0FA57C, 0x138FC4, 0x7DF0A8, 0xEDFFF1], // mercury
            [0x8A2E10, 0xE8772A, 0xCC4672, 0xFFC46E, 0xFFF0D8], // jupiter
            [0x6A1C78, 0xE24C9C, 0x7E5CF2, 0xFFB0C4, 0xFFF0F4], // venus
            [0x1A2796, 0x3D56EA, 0x7A48E6, 0x7CC0FF, 0xEEF2FF], // saturn
            [0x43128A, 0x8638E4, 0xCB45D2, 0xFF92DE, 0xFCEAFF], // rahu
            [0x06566A, 0x1294A6, 0x2A74D8, 0x74F0DC, 0xEAFFFB], // ketu
        ]
        return all[rawValue]
    }
    /// A plain fill of it, where there is no liquid.
    var shade: Color { Color(red: Double(wall[0] >> 16 & 255) / 255, green: Double(wall[0] >> 8 & 255) / 255, blue: Double(wall[0] & 255) / 255) }
}

/// What the liquid reads, in the shader's own order.
struct Clouds {
    /// Size and time are filled in as it is drawn. The last is 1 for a window and 0 for the notch.
    var frame: SIMD4<Float>
    /// How far the menu has moved, then the pointer.
    var place: SIMD4<Float>
    var deep, main, side, bright, cloud: SIMD4<Float>

    init(_ graha: Graha, place: CGPoint, rises: Bool) {
        let c = graha.wall.map { SIMD4<Float>(Float($0 >> 16 & 255), Float($0 >> 8 & 255), Float($0 & 255), 255) / 255 }
        (deep, main, side, bright, cloud) = (c[0], c[1], c[2], c[3], c[4])
        frame = SIMD4(1, 1, 0, rises ? 0 : 1)
        self.place = SIMD4(Float(place.x) * 0.16, Float(place.y) * 0.035, 0.5, 0.5)
    }

    /// Moves toward `goal`; returns true once there.
    mutating func approach(_ goal: Clouds, by part: Float) -> Bool {
        var far: Float = 0
        for one in [\Clouds.place, \.deep, \.main, \.side, \.bright, \.cloud] as [WritableKeyPath<Clouds, SIMD4<Float>>] {
            let gap = goal[keyPath: one] - self[keyPath: one]
            far = max(far, abs(gap).max())
            self[keyPath: one] += gap * part
        }
        if far * (1 - part) < 0.0006 { self = goal; return true }
        return false
    }
}

struct Backdrop: View {
    let graha: Graha
    /// Where the menu is: places across, rows down. The liquid follows, a little late.
    var place = CGPoint.zero
    /// Fades to black at the top and on the right, for the notch.
    var rises = false
    @Environment(\.naadiStill) private var still
    @Environment(\.isBehind) private var isBehind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let clouds = Clouds(graha, place: place, rises: rises)
        Group {
            if Renderer.shared == nil {
                graha.shade.mask { LinearGradient(colors: [rises ? .clear : .black, .black], startPoint: .top, endPoint: .bottom) }
            } else if still {
                GeometryReader { geo in
                    if let image = Renderer.shared?.wall(clouds, size: CGSize(width: geo.size.width / 2, height: geo.size.height / 2), time: 24) {
                        Image(decorative: image, scale: 1).resizable().interpolation(.high)
                    }
                }
            } else {
                Liquid(clouds: clouds, flows: !isBehind && !reduceMotion, jumps: reduceMotion)
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct Liquid: NSViewRepresentable {
    let clouds: Clouds
    /// Moving by itself. When it isn't, it only changes colour, then rests.
    let flows: Bool
    let jumps: Bool

    final class Pool: MTKView {
        private var watch: NSObjectProtocol?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let watch { NotificationCenter.default.removeObserver(watch) }
            watch = nil
            guard let window else { return }
            isPaused = false
            // Drawing stops when the window is covered. This starts it again.
            watch = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { if self?.window?.occlusionState.contains(.visible) == true { self?.isPaused = false } }
            }
        }

        override func layout() {
            super.layout()
            // The folds are wide and soft, so half a point to the pixel is plenty.
            let size = CGSize(width: max((bounds.width / 2).rounded(), 1), height: max((bounds.height / 2).rounded(), 1))
            if drawableSize != size { (drawableSize, isPaused) = (size, false) }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(clouds) }

    func makeNSView(context: Context) -> Pool {
        let view = Pool(frame: .zero, device: Renderer.shared?.device)
        view.colorPixelFormat = Renderer.format
        view.autoResizeDrawable = false
        view.preferredFramesPerSecond = 30
        view.layer?.magnificationFilter = .linear
        view.delegate = context.coordinator
        return view
    }

    func updateNSView(_ view: Pool, context: Context) {
        (context.coordinator.goal, context.coordinator.flows, context.coordinator.jumps) = (clouds, flows, jumps)
        view.isPaused = false
    }

    static func dismantleNSView(_ view: Pool, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        var goal: Clouds
        var flows = true, jumps = false
        private var shown: Clouds
        private var last = CACurrentMediaTime()
        /// Eases in and out, so the liquid never starts or stops with a jolt.
        private var speed = 1.0
        /// Kept between one wall and the next, so a new page carries on where the last left off.
        private static var time = 24.0

        init(_ clouds: Clouds) { (goal, shown) = (clouds, clouds) }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let window = view.window, window.occlusionState.contains(.visible) else { view.isPaused = true; return }
            let now = CACurrentMediaTime(), step = min(now - last, 0.05)
            last = now
            speed += ((flows ? 1 : 0) - speed) * (1 - exp(-step * 3))
            if jumps || (!flows && speed < 0.01) { speed = 0 }
            Self.time += step * speed
            var goal = goal
            // The dent follows the pointer while it is over the wall, and stays where it was left.
            let point = view.convert(window.mouseLocationOutsideOfEventStream, from: nil)
            if flows, view.bounds.contains(point) {
                goal.place.z = Float(point.x / view.bounds.width)
                goal.place.w = Float(1 - point.y / view.bounds.height)
            } else { (goal.place.z, goal.place.w) = (shown.place.z, shown.place.w) }
            let settled = shown.approach(goal, by: jumps ? 1 : Float(1 - exp(-step * 5)))
            guard view.drawableSize.width > 0, let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable else { return }
            Renderer.shared?.flow(shown, pass, size: view.drawableSize, time: Self.time) { $0.present(drawable) }
            if settled, speed == 0 { view.isPaused = true }
        }
    }
}
