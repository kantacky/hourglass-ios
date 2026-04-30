import ComposableArchitecture
import Foundation
import IssueReporting
import SQLiteData

@Reducer
struct AddHourglassFeature {
    @ObservableState
    struct State {
        var minutes: Int = 5
    }

    enum Action: BindableAction {
        case addButtonTapped
        case binding(BindingAction<State>)
        case cancelButtonTapped
    }

    @Dependency(\.date.now) var now
    @Dependency(\.defaultDatabase) var database
    @Dependency(\.dismiss) var dismiss
    @Dependency(\.uuid) var uuid

    var body: some Reducer<State, Action> {
        BindingReducer()
        Reduce { state, action in
            switch action {
            case .addButtonTapped:
                let hourglass = Hourglass(
                    id: uuid(),
                    durationMinutes: state.minutes,
                    createdAt: now
                )
                return .run { _ in
                    await withErrorReporting {
                        try await database.write { db in
                            try Hourglass.upsert { hourglass }.execute(db)
                        }
                    }
                    await dismiss()
                }

            case .binding:
                return .none

            case .cancelButtonTapped:
                return .run { _ in await dismiss() }
            }
        }
    }
}
