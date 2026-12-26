//
//  Light.swift
//  NaadiUI
//
//  The wall behind everything: a sheet of liquid in one planet's colour. It
//  flows slowly, leans away from the pointer, slides as the menu moves and
//  changes colour with the chosen planet. It is drawn at half a point to the
//  pixel, thirty times a second, and only while it can be seen.
//

import MetalKit
import NaadiKit
import SwiftUI

extension Graha {
    /// Its light on a wall. Deep enough that white words read on all of it.
    var wall: SIMD3<Float> {
        let hex: UInt32 = [0xC4620A, 0x47699C, 0xA8301C, 0x2C7A63, 0xA65C38, 0xAE4F6B, 0x8F7020, 0x5A3F9E, 0x24697F][rawValue]
        return SIMD3(Float(hex >> 16 & 255), Float(hex >> 8 & 255), Float(hex & 255)) / 255
    }
    /// The same, darker: a plain fill where there is no liquid.
    var shade: Color { Color(red: Double(wall.x) * 0.6, green: Double(wall.y) * 0.6, blue: Double(wall.z) * 0.6) }
}

struct Backdrop: View {
    let graha: Graha
    /// Where the menu is: places across, rows down. The liquid follows, a little late.
    var place = CGPoint.zero
    /// Fades to black at the top, for the notch.
    var rises = false
    @Environment(\.naadiStill) private var still
    @Environment(\.isBehind) private var isBehind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let inputs = Inputs(a: SIMD4(graha.wall, rises ? 1 : 0), b: SIMD4(Float(place.x) * 0.16, Float(place.y) * 0.035, 0.5, 0.5))
        Group {
            if Renderer.shared == nil {
                graha.shade.mask { LinearGradient(colors: [rises ? .clear : .black, .black], startPoint: .top, endPoint: .bottom) }
            } else if still {
                GeometryReader { geo in
                    if let image = Renderer.shared?.wall(inputs, size: CGSize(width: geo.size.width / 2, height: geo.size.height / 2), time: 24) {
                        Image(decorative: image, scale: 1).resizable().interpolation(.high)
                    }
                }
            } else {
                Liquid(inputs: inputs, flows: !isBehind && !reduceMotion, jumps: reduceMotion)
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct Liquid: NSViewRepresentable {
    let inputs: Inputs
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

    func makeCoordinator() -> Coordinator { Coordinator(inputs) }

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
        (context.coordinator.goal, context.coordinator.flows, context.coordinator.jumps) = (inputs, flows, jumps)
        view.isPaused = false
    }

    static func dismantleNSView(_ view: Pool, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        var goal: Inputs
        var flows = true, jumps = false
        private var shown: Inputs
        private var last = CACurrentMediaTime()
        /// Eases in and out, so the liquid never starts or stops with a jolt.
        private var speed = 1.0
        /// Kept between one wall and the next, so a new page carries on where the last left off.
        private static var time = 24.0

        init(_ inputs: Inputs) { (goal, shown) = (inputs, inputs) }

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
                goal.b.z = Float(point.x / view.bounds.width)
                goal.b.w = Float(1 - point.y / view.bounds.height)
            } else { (goal.b.z, goal.b.w) = (shown.b.z, shown.b.w) }
            let settled = shown.approach(goal, by: jumps ? 1 : Float(1 - exp(-step * 5)))
            guard view.drawableSize.width > 0, let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable else { return }
            Renderer.shared?.flow(shown, pass, size: view.drawableSize, time: Self.time) { $0.present(drawable) }
            if settled, speed == 0 { view.isPaused = true }
        }
    }
}
