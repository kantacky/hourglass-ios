import ComposableArchitecture
import Foundation
import IssueReporting
import SQLiteData
import SwiftUI

@Reducer
struct HourglassListFeature {
    @Reducer
    enum Destination {
        case add(AddHourglassFeature)
        case detail(HourglassDetailFeature)
    }

    @ObservableState
    struct State {
        @Presents var destination: Destination.State?
        var editMode: EditMode = .inactive
        var selection: Set<UUID> = []
    }

    enum Action: BindableAction {
        case addButtonTapped
        case binding(BindingAction<State>)
        case deleteContextMenu(UUID)
        case deleteSelected
        case destination(PresentationAction<Destination.Action>)
        case rowTapped(Hourglass)
    }

    @Dependency(\.defaultDatabase) var database

    var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .addButtonTapped:
                state.destination = .add(AddHourglassFeature.State())
                return .none

            case .binding:
                return .none

            case .deleteContextMenu(let id):
                state.selection.remove(id)
                return .run { _ in
                    await withErrorReporting {
                        try await database.write { db in
                            try Hourglass.find(id).delete().execute(db)
                        }
                    }
                }

            case .deleteSelected:
                let ids = state.selection
                state.selection = []
                state.editMode = .inactive
                return .run { _ in
                    await withErrorReporting {
                        try await database.write { db in
                            for id in ids {
                                try Hourglass.find(id).delete().execute(db)
                            }
                        }
                    }
                }

            case .destination:
                return .none

            case .rowTapped(let hourglass):
                state.destination = .detail(HourglassDetailFeature.State(hourglass: hourglass))
                return .none
            }
        }
        .ifLet(\.$destination, action: \.destination)
    }
}
