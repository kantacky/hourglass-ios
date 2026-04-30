import ComposableArchitecture
import CoreMotion
import Foundation

@DependencyClient
struct MotionClient: Sendable {
    var gravityStream: @Sendable () -> AsyncStream<SIMD3<Float>> = { AsyncStream { $0.finish() } }
}

extension MotionClient: DependencyKey {
    static let liveValue = MotionClient(
        gravityStream: {
            AsyncStream { continuation in
                let manager = CMMotionManager()
                guard manager.isDeviceMotionAvailable else {
                    // Simulator fallback: emit a constant downward gravity so
                    // the particle simulation still behaves naturally.
                    continuation.yield(SIMD3<Float>(0, -1, 0))
                    continuation.onTermination = { _ in }
                    return
                }
                manager.deviceMotionUpdateInterval = 1.0 / 60.0
                let queue = OperationQueue()
                queue.qualityOfService = .userInteractive
                manager.startDeviceMotionUpdates(to: queue) { motion, _ in
                    guard let motion else { return }
                    let g = motion.gravity
                    continuation.yield(
                        SIMD3<Float>(Float(g.x), Float(g.y), Float(g.z))
                    )
                }
                continuation.onTermination = { _ in
                    manager.stopDeviceMotionUpdates()
                }
            }
        }
    )

    static let testValue = MotionClient()

    static let previewValue = MotionClient(
        gravityStream: {
            AsyncStream { continuation in
                continuation.yield(SIMD3<Float>(0, -1, 0))
            }
        }
    )
}

extension DependencyValues {
    var motionClient: MotionClient {
        get { self[MotionClient.self] }
        set { self[MotionClient.self] = newValue }
    }
}
