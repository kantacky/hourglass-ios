import ComposableArchitecture
import SwiftUI

struct AddHourglassView: View {
    @Bindable var store: StoreOf<AddHourglassFeature>

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                VStack(spacing: 8) {
                    Text("\(store.minutes)")
                        .font(.system(size: 96, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("分")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }

                Stepper(
                    "分数",
                    value: $store.minutes,
                    in: 1...180
                )
                .labelsHidden()

                Spacer()
            }
            .padding()
            .navigationTitle("砂時計を追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("キャンセル") {
                        store.send(.cancelButtonTapped)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("追加") {
                        store.send(.addButtonTapped)
                    }
                    .bold()
                }
            }
        }
    }
}
