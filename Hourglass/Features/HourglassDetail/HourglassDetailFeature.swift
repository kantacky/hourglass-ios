import ComposableArchitecture
import Foundation
import simd

@Reducer
struct HourglassDetailFeature {
    @ObservableState
    struct State {
        let hourglass: Hourglass
        var gravity: SIMD3<Float> = SIMD3<Float>(0, -1, 0)
    }

    enum Action {
        case closeButtonTapped
        case gravityChanged(SIMD3<Float>)
        case onAppear
        case onDisappear
    }

    nonisolated enum CancelID: Hashable, Sendable { case motion }

    @Dependency(\.dismiss) var dismiss
    @Dependency(\.motionClient) var motionClient

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .closeButtonTapped:
                return .run { _ in await dismiss() }

            case .gravityChanged(let g):
                state.gravity = g
                return .none

            case .onAppear:
                return .run { send in
                    for await g in motionClient.gravityStream() {
                        await send(.gravityChanged(g))
                    }
                }
                .cancellable(id: CancelID.motion)

            case .onDisappear:
                return .cancel(id: CancelID.motion)
            }
        }
    }
}
