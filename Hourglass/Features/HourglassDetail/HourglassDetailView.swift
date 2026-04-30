import ComposableArchitecture
import SwiftUI

struct HourglassDetailView: View {
    let store: StoreOf<HourglassDetailFeature>

    var body: some View {
        ZStack(alignment: .topTrailing) {
            HourglassMetalView(gravity: store.gravity)
                .ignoresSafeArea()
                .background(Color.black)

            Button {
                store.send(.closeButtonTapped)
            } label: {
                Image(systemName: "xmark")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                    .padding(12)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .padding()
        }
        .onAppear { store.send(.onAppear) }
        .onDisappear { store.send(.onDisappear) }
    }
}
