import Foundation
import Metal
import MetalKit
import QuartzCore
import simd

struct ShaderParticle {
    var position: SIMD2<Float>
    var velocity: SIMD2<Float>
}

struct ShaderUniforms {
    var gravity: SIMD2<Float>
    var dt: Float
    var neckHalf: Float
    var radius: Float
    var height: Float
    var damping: Float
    var particleCount: UInt32
}

@MainActor
final class HourglassRenderer: NSObject, MTKViewDelegate {
    static let neckHalf: Float = 0.04
    static let radius: Float = 0.55
    static let height: Float = 0.85

    private let device: MTLDevice
    private let queue: MTLCommandQueue
    private let computePipeline: MTLComputePipelineState
    private let renderPipeline: MTLRenderPipelineState
    private let particleBuffer: MTLBuffer
    private let uniformBuffer: MTLBuffer
    private let particleCount: Int
    private var lastTime: CFTimeInterval = CACurrentMediaTime()

    var currentGravity: SIMD2<Float> = SIMD2<Float>(0, -1)

    init?(mtkView: MTKView) {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary(),
              let computeFn = library.makeFunction(name: "hourglass_simulate"),
              let vertexFn = library.makeFunction(name: "hourglass_vertex"),
              let fragmentFn = library.makeFunction(name: "hourglass_fragment")
        else { return nil }

        self.device = device
        self.queue = queue

        mtkView.device = device
        mtkView.colorPixelFormat = .bgra8Unorm
        mtkView.clearColor = MTLClearColor(red: 0.06, green: 0.07, blue: 0.10, alpha: 1)

        do {
            self.computePipeline = try device.makeComputePipelineState(function: computeFn)
        } catch {
            return nil
        }

        let rpd = MTLRenderPipelineDescriptor()
        rpd.vertexFunction = vertexFn
        rpd.fragmentFunction = fragmentFn
        rpd.colorAttachments[0].pixelFormat = mtkView.colorPixelFormat
        rpd.colorAttachments[0].isBlendingEnabled = true
        rpd.colorAttachments[0].rgbBlendOperation = .add
        rpd.colorAttachments[0].alphaBlendOperation = .add
        rpd.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        rpd.colorAttachments[0].sourceAlphaBlendFactor = .sourceAlpha
        rpd.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        rpd.colorAttachments[0].destinationAlphaBlendFactor = .oneMinusSourceAlpha
        do {
            self.renderPipeline = try device.makeRenderPipelineState(descriptor: rpd)
        } catch {
            return nil
        }

        let count = 2000
        self.particleCount = count
        var ps = [ShaderParticle](
            repeating: ShaderParticle(position: .zero, velocity: .zero),
            count: count
        )
        for i in 0..<count {
            let t = Float.random(in: 0...1)
            let y = 0.05 + t * (Self.height - 0.05)
            let maxX = Self.neckHalf + (Self.radius - Self.neckHalf) * (y / Self.height)
            let x = Float.random(in: -maxX...maxX) * 0.92
            ps[i] = ShaderParticle(position: SIMD2<Float>(x, y), velocity: .zero)
        }
        guard let particleBuffer = device.makeBuffer(
            bytes: ps,
            length: MemoryLayout<ShaderParticle>.stride * count,
            options: .storageModeShared
        ) else { return nil }
        self.particleBuffer = particleBuffer

        guard let uniformBuffer = device.makeBuffer(
            length: MemoryLayout<ShaderUniforms>.stride,
            options: .storageModeShared
        ) else { return nil }
        self.uniformBuffer = uniformBuffer

        super.init()
        mtkView.delegate = self
    }

    nonisolated func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let dt = Float(min(now - lastTime, 1.0 / 30.0))
        lastTime = now

        // map device-space gravity (y-down on screen) to NDC (y-up)
        var gravityWorld = SIMD2<Float>(currentGravity.x, -currentGravity.y)
        // scale: gravity is ~9.81 m/s² in physical units; world is unit-square,
        // pick a value that gives a visually pleasing fall.
        gravityWorld *= 1.6

        var u = ShaderUniforms(
            gravity: gravityWorld,
            dt: dt,
            neckHalf: Self.neckHalf,
            radius: Self.radius,
            height: Self.height,
            damping: 0.995,
            particleCount: UInt32(particleCount)
        )
        memcpy(uniformBuffer.contents(), &u, MemoryLayout<ShaderUniforms>.size)

        guard let cmd = queue.makeCommandBuffer(),
              let drawable = view.currentDrawable,
              let rpd = view.currentRenderPassDescriptor
        else { return }

        if let ce = cmd.makeComputeCommandEncoder() {
            ce.setComputePipelineState(computePipeline)
            ce.setBuffer(particleBuffer, offset: 0, index: 0)
            ce.setBuffer(uniformBuffer, offset: 0, index: 1)
            let w = computePipeline.threadExecutionWidth
            let tpg = MTLSize(width: w, height: 1, depth: 1)
            let tg = MTLSize(width: (particleCount + w - 1) / w, height: 1, depth: 1)
            ce.dispatchThreadgroups(tg, threadsPerThreadgroup: tpg)
            ce.endEncoding()
        }

        if let re = cmd.makeRenderCommandEncoder(descriptor: rpd) {
            re.setRenderPipelineState(renderPipeline)
            re.setVertexBuffer(particleBuffer, offset: 0, index: 0)
            re.drawPrimitives(type: .point, vertexStart: 0, vertexCount: particleCount)
            re.endEncoding()
        }

        cmd.present(drawable)
        cmd.commit()
    }
}
