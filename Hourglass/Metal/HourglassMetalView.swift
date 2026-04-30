import MetalKit
import SwiftUI
import simd

struct HourglassMetalView: UIViewRepresentable {
    var gravity: SIMD3<Float>

    final class Coordinator {
        var renderer: HourglassRenderer?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView()
        view.preferredFramesPerSecond = 60
        view.isPaused = false
        view.enableSetNeedsDisplay = false
        view.framebufferOnly = true
        view.backgroundColor = .clear
        if let renderer = HourglassRenderer(mtkView: view) {
            renderer.currentGravity = SIMD2<Float>(gravity.x, gravity.y)
            context.coordinator.renderer = renderer
        }
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        context.coordinator.renderer?.currentGravity = SIMD2<Float>(gravity.x, gravity.y)
    }
}
