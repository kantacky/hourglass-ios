import ComposableArchitecture

@Reducer
struct SettingsFeature {
    @ObservableState
    struct State {}

    enum Action {}

    var body: some Reducer<State, Action> {
        EmptyReducer()
    }
}
