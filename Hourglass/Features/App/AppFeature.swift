import ComposableArchitecture

@Reducer
struct AppFeature {
    nonisolated enum Tab: Equatable, Hashable, Sendable {
        case hourglasses
        case settings
    }

    @ObservableState
    struct State {
        var hourglassList = HourglassListFeature.State()
        var selectedTab: Tab = .hourglasses
        var settings = SettingsFeature.State()
    }

    enum Action: BindableAction {
        case binding(BindingAction<State>)
        case hourglassList(HourglassListFeature.Action)
        case settings(SettingsFeature.Action)
    }

    var body: some Reducer<State, Action> {
        BindingReducer()
        Scope(state: \.hourglassList, action: \.hourglassList) {
            HourglassListFeature()
        }
        Scope(state: \.settings, action: \.settings) {
            SettingsFeature()
        }
    }
}
