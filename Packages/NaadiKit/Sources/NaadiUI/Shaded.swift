//
//  Shaded.swift
//  NaadiUI
//
//  Draws one Metal fragment shader as a SwiftUI view. The source in Shaders.swift
//  is compiled when first used, which keeps the build free of Xcode's Metal
//  toolchain. A view that has settled stops drawing.
//

import MetalKit
import SwiftUI

enum Shader: String, CaseIterable { case moon, planet }

/// Three vectors the shader reads as u.a, u.b and u.c.
struct Inputs: Hashable {
    var a = SIMD4<Float>.zero, b = SIMD4<Float>.zero, c = SIMD4<Float>.zero

    /// Moves toward `goal`; returns true once there.
    mutating func approach(_ goal: Inputs, by part: Float) -> Bool {
        a += (goal.a - a) * part; b += (goal.b - b) * part; c += (goal.c - c) * part
        let left = max(abs(goal.a - a).max(), abs(goal.b - b).max(), abs(goal.c - c).max())
        if left < 0.0006 { self = goal; return true }
        return false
    }
}

struct Shaded: View {
    let shader: Shader
    let inputs: Inputs
    /// How fast new inputs are caught up with, per second.
    var rate: Double = 8
    /// Seconds of its own motion after appearing.
    var runsFor: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.naadiStill) private var still

    var body: some View {
        if still {
            GeometryReader { geo in
                if let image = Renderer.shared?.image(shader, inputs, size: geo.size, scale: 2) { Image(decorative: image, scale: 2) }
            }
        } else {
            Surface(shader: shader, inputs: inputs, rate: reduceMotion ? 1000 : rate, runsFor: runsFor)
        }
    }
}

private struct StillKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Draw one frame instead of animating. Used for snapshots.
    public var naadiStill: Bool {
        get { self[StillKey.self] }
        set { self[StillKey.self] = newValue }
    }
}

private struct Surface: NSViewRepresentable {
    let shader: Shader
    let inputs: Inputs
    let rate: Double
    let runsFor: Double

    /// Hover and clicks belong to SwiftUI, not to the drawing.
    final class PassthroughView: MTKView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }

    func makeCoordinator() -> Coordinator { Coordinator(shader, inputs) }

    func makeNSView(context: Context) -> MTKView {
        let view = PassthroughView(frame: .zero, device: Renderer.shared?.device)
        view.colorPixelFormat = Renderer.format
        view.preferredFramesPerSecond = 60
        view.layer?.isOpaque = false
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.delegate = context.coordinator
        return view
    }

    func updateNSView(_ view: MTKView, context: Context) {
        (context.coordinator.goal, context.coordinator.rate, context.coordinator.runsFor) = (inputs, rate, runsFor)
        view.isPaused = false
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        let shader: Shader
        var goal: Inputs
        var rate = 8.0
        var runsFor = 0.0
        private var shown: Inputs
        private let start = CACurrentMediaTime()
        private var last = 0.0

        init(_ shader: Shader, _ inputs: Inputs) { (self.shader, goal, shown) = (shader, inputs, inputs) }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) { view.isPaused = false }

        func draw(in view: MTKView) {
            guard view.drawableSize.width > 0, let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable else { return }
            let time = CACurrentMediaTime() - start
            let settled = shown.approach(goal, by: Float(1 - exp(-min(time - last, 0.05) * rate))) && time >= runsFor
            last = time
            Renderer.shared?.draw(shader, shown, pass, size: view.drawableSize, time: time, samples: settled ? 12 : 1) { $0.present(drawable) }
            if settled { view.isPaused = true }
        }
    }
}

@MainActor
final class Renderer {
    /// Nil when Metal is missing; callers then show their plain fallback.
    static let shared = Renderer()
    static let format = MTLPixelFormat.bgra8Unorm

    let device: MTLDevice
    private let queue: MTLCommandQueue
    private var pipelines: [Shader: MTLRenderPipelineState] = [:]

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        do {
            let library = try device.makeLibrary(source: shaderSource, options: nil)
            for shader in Shader.allCases {
                let descriptor = MTLRenderPipelineDescriptor()
                descriptor.vertexFunction = library.makeFunction(name: "cover")
                descriptor.fragmentFunction = library.makeFunction(name: shader.rawValue)
                descriptor.colorAttachments[0].pixelFormat = Self.format
                pipelines[shader] = try device.makeRenderPipelineState(descriptor: descriptor)
            }
        } catch {
            NSLog("Naadi: shaders failed, using flat shapes. \(error)")
            return nil
        }
        self.device = device
        self.queue = queue
    }

    private struct Key: Hashable { let shader: Shader, inputs: Inputs, w: Int, h: Int }
    private var kept: [Key: CGImage] = [:]

    private struct Uniforms { var frame: SIMD4<Float>; var inputs: Inputs }

    func draw(_ shader: Shader, _ inputs: Inputs, _ pass: MTLRenderPassDescriptor, size: CGSize, time: Double, samples: Int, finish: (MTLCommandBuffer) -> Void) {
        guard let buffer = queue.makeCommandBuffer(), let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        var uniforms = Uniforms(frame: SIMD4(Float(size.width), Float(size.height), Float(time), Float(samples)), inputs: inputs)
        encoder.setRenderPipelineState(pipelines[shader]!)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        finish(buffer)
        buffer.commit()
    }

    func image(_ shader: Shader, _ inputs: Inputs, size: CGSize, scale: CGFloat) -> CGImage? {
        let w = Int(size.width * scale), h = Int(size.height * scale)
        guard w > 0, h > 0 else { return nil }
        let key = Key(shader: shader, inputs: inputs, w: w, h: h)
        if let image = kept[key] { return image }
        if kept.count > 48 { kept.removeAll() }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.format, width: w, height: h, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        var done: MTLCommandBuffer?
        draw(shader, inputs, pass, size: CGSize(width: w, height: h), time: 10, samples: 12) { done = $0 }
        done?.waitUntilCompleted()
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        texture.getBytes(&bytes, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        kept[key] = CGDataProvider(data: Data(bytes) as CFData).flatMap {
            CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGBitmapInfo(rawValue: info), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        }
        return kept[key]
    }
}

extension Color {
    var vector: SIMD4<Float> {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .white
        return SIMD4(Float(c.redComponent), Float(c.greenComponent), Float(c.blueComponent), 1)
    }
}
