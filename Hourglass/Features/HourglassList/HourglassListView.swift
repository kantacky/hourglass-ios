import ComposableArchitecture
import SQLiteData
import SwiftUI

struct HourglassListView: View {
    @Bindable var store: StoreOf<HourglassListFeature>
    @FetchAll(Hourglass.order { $0.createdAt.desc() }) var hourglasses: [Hourglass]

    var body: some View {
        List(selection: $store.selection) {
            ForEach(hourglasses) { hourglass in
                row(for: hourglass)
                    .tag(hourglass.id)
            }
        }
        .environment(\.editMode, $store.editMode)
        .navigationTitle("砂時計")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                EditButton()
            }
            ToolbarItem(placement: .topBarTrailing) {
                if store.editMode == .active {
                    Button("選択を削除", role: .destructive) {
                        store.send(.deleteSelected)
                    }
                    .disabled(store.selection.isEmpty)
                } else {
                    Button {
                        store.send(.addButtonTapped)
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .sheet(
            item: $store.scope(state: \.destination?.add, action: \.destination.add)
        ) { addStore in
            AddHourglassView(store: addStore)
        }
        .fullScreenCover(
            item: $store.scope(state: \.destination?.detail, action: \.destination.detail)
        ) { detailStore in
            HourglassDetailView(store: detailStore)
        }
    }

    @ViewBuilder
    private func row(for hourglass: Hourglass) -> some View {
        let label = HStack(spacing: 12) {
            Image(systemName: "hourglass")
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(hourglass.durationMinutes) 分")
                    .font(.headline)
                Text(hourglass.createdAt, style: .date)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }

        if store.editMode == .active {
            label
                .contextMenu {
                    Button("削除", role: .destructive) {
                        store.send(.deleteContextMenu(hourglass.id))
                    }
                }
        } else {
            label
                .contentShape(.rect)
                .onTapGesture {
                    store.send(.rowTapped(hourglass))
                }
                .contextMenu {
                    Button("削除", role: .destructive) {
                        store.send(.deleteContextMenu(hourglass.id))
                    }
                }
                .swipeActions {
                    Button("削除", role: .destructive) {
                        store.send(.deleteContextMenu(hourglass.id))
                    }
                }
        }
    }
}
