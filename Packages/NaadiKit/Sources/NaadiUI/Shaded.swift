//
//  Shaded.swift
//  NaadiUI
//
//  Draws one Metal fragment shader as a SwiftUI view. The source in Shaders.swift
//  is compiled when first used, which keeps the build free of Xcode's Metal
//  toolchain. A view that has settled stops drawing.
//

import MetalKit
import MetalPerformanceShaders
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
    let queue: MTLCommandQueue
    private var pipelines: [Shader: MTLRenderPipelineState] = [:]
    private let finish: MTLRenderPipelineState
    private let liquid: MTLRenderPipelineState
    let tiles: MTLRenderPipelineState, stood: MTLRenderPipelineState

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { return nil }
        do {
            let library = try device.makeLibrary(source: shaderSource, options: nil)
            for shader in Shader.allCases {
                let descriptor = MTLRenderPipelineDescriptor()
                descriptor.vertexFunction = library.makeFunction(name: "cover")
                descriptor.fragmentFunction = library.makeFunction(name: shader.rawValue)
                for i in 0...1 { descriptor.colorAttachments[i].pixelFormat = .rgba16Float }
                pipelines[shader] = try device.makeRenderPipelineState(descriptor: descriptor)
            }
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "cover")
            descriptor.fragmentFunction = library.makeFunction(name: "finish")
            descriptor.colorAttachments[0].pixelFormat = Self.format
            finish = try device.makeRenderPipelineState(descriptor: descriptor)
            descriptor.fragmentFunction = library.makeFunction(name: "liquid")
            liquid = try device.makeRenderPipelineState(descriptor: descriptor)
            descriptor.fragmentFunction = library.makeFunction(name: "board")
            tiles = try device.makeRenderPipelineState(descriptor: descriptor)
            descriptor.vertexFunction = library.makeFunction(name: "stand")
            descriptor.fragmentFunction = library.makeFunction(name: "ball")
            let paint = descriptor.colorAttachments[0]!
            paint.isBlendingEnabled = true
            (paint.sourceRGBBlendFactor, paint.sourceAlphaBlendFactor) = (.one, .one)
            (paint.destinationRGBBlendFactor, paint.destinationAlphaBlendFactor) = (.oneMinusSourceAlpha, .oneMinusSourceAlpha)
            stood = try device.makeRenderPipelineState(descriptor: descriptor)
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

    /// Where a frame is built up before it reaches the screen: raw light, its
    /// bright part, and that part shrunk and blurred twice for the bloom.
    private struct Bench {
        let light, glow, small, tight, wide: MTLTexture
        let blurs: [MPSImageGaussianBlur]
    }
    private var benches: [SIMD2<Int>: Bench] = [:]
    private lazy var shrink = MPSImageBilinearScale(device: device)

    private func bench(_ w: Int, _ h: Int) -> Bench? {
        if let kept = benches[SIMD2(w, h)] { return kept }
        if benches.count > 5 { benches.removeAll() }
        func texture(_ w: Int, _ h: Int) -> MTLTexture? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: w, height: h, mipmapped: false)
            d.usage = [.renderTarget, .shaderRead, .shaderWrite]
            d.storageMode = .private
            return device.makeTexture(descriptor: d)
        }
        let sw = max(w / 3, 1), sh = max(h / 3, 1), unit = Float(min(sw, sh))
        guard let light = texture(w, h), let glow = texture(w, h), let small = texture(sw, sh), let tight = texture(sw, sh), let wide = texture(sw, sh) else { return nil }
        let blurs = [Float(0.018), 0.065].map { part in
            let blur = MPSImageGaussianBlur(device: device, sigma: max(unit * part, 0.5))
            blur.edgeMode = .zero
            return blur
        }
        let made = Bench(light: light, glow: glow, small: small, tight: tight, wide: wide, blurs: blurs)
        benches[SIMD2(w, h)] = made
        return made
    }

    func draw(_ shader: Shader, _ inputs: Inputs, _ pass: MTLRenderPassDescriptor, size: CGSize, time: Double, samples: Int, finish done: (MTLCommandBuffer) -> Void) {
        guard let bench = bench(Int(size.width), Int(size.height)), let buffer = queue.makeCommandBuffer() else { return }
        var uniforms = Uniforms(frame: SIMD4(Float(size.width), Float(size.height), Float(time), Float(samples)), inputs: inputs)
        func cover(_ pass: MTLRenderPassDescriptor, _ pipeline: MTLRenderPipelineState, _ textures: [MTLTexture]) {
            guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
            encoder.setRenderPipelineState(pipeline)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 0)
            encoder.setFragmentTextures(textures, range: 0..<textures.count)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
        }
        let first = MTLRenderPassDescriptor()
        for (i, texture) in [bench.light, bench.glow].enumerated() {
            first.colorAttachments[i].texture = texture
            first.colorAttachments[i].loadAction = .dontCare
            first.colorAttachments[i].storeAction = .store
        }
        cover(first, pipelines[shader]!, [])
        shrink.encode(commandBuffer: buffer, sourceTexture: bench.glow, destinationTexture: bench.small)
        bench.blurs[0].encode(commandBuffer: buffer, sourceTexture: bench.small, destinationTexture: bench.tight)
        bench.blurs[1].encode(commandBuffer: buffer, sourceTexture: bench.small, destinationTexture: bench.wide)
        cover(pass, finish, [bench.light, bench.tight, bench.wide])
        done(buffer)
        buffer.commit()
    }

    /// The wall. One small pass, with none of the light and bloom the planets need.
    func flow(_ clouds: Clouds, _ pass: MTLRenderPassDescriptor, size: CGSize, time: Double, finish done: (MTLCommandBuffer) -> Void) {
        guard let buffer = queue.makeCommandBuffer(), let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        var clouds = clouds
        clouds.frame = SIMD4(Float(size.width), Float(size.height), Float(time), clouds.frame.w)
        encoder.setRenderPipelineState(liquid)
        encoder.setFragmentBytes(&clouds, length: MemoryLayout<Clouds>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        done(buffer)
        buffer.commit()
    }

    /// One frame of the wall, for pictures.
    func wall(_ clouds: Clouds, size: CGSize, time: Double) -> CGImage? {
        picture(Int(size.width), Int(size.height)) { pass, done in flow(clouds, pass, size: size, time: time, finish: done) }
    }

    func image(_ shader: Shader, _ inputs: Inputs, size: CGSize, scale: CGFloat) -> CGImage? {
        let w = Int(size.width * scale), h = Int(size.height * scale)
        guard w > 0, h > 0 else { return nil }
        let key = Key(shader: shader, inputs: inputs, w: w, h: h)
        if let image = kept[key] { return image }
        if kept.count > 140 { kept.removeAll() }
        kept[key] = picture(w, h) { pass, done in draw(shader, inputs, pass, size: CGSize(width: w, height: h), time: 10, samples: 12, finish: done) }
        return kept[key]
    }

    func picture(_ w: Int, _ h: Int, draw: (MTLRenderPassDescriptor, (MTLCommandBuffer) -> Void) -> Void) -> CGImage? {
        guard w > 0, h > 0 else { return nil }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: Self.format, width: w, height: h, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        var done: MTLCommandBuffer?
        draw(pass) { done = $0 }
        done?.waitUntilCompleted()
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        texture.getBytes(&bytes, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        return CGDataProvider(data: Data(bytes) as CFData).flatMap {
            CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGBitmapInfo(rawValue: info), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        }
    }
}

extension Color {
    var vector: SIMD4<Float> {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? .white
        return SIMD4(Float(c.redComponent), Float(c.greenComponent), Float(c.blueComponent), 1)
    }
}
