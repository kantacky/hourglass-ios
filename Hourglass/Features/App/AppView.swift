import ComposableArchitecture
import SwiftUI

struct AppView: View {
    @Bindable var store: StoreOf<AppFeature>

    var body: some View {
        TabView(selection: $store.selectedTab) {
            NavigationStack {
                HourglassListView(
                    store: store.scope(state: \.hourglassList, action: \.hourglassList)
                )
            }
            .tabItem {
                Label("砂時計", systemImage: "hourglass")
            }
            .tag(AppFeature.Tab.hourglasses)

            NavigationStack {
                SettingsView(
                    store: store.scope(state: \.settings, action: \.settings)
                )
            }
            .tabItem {
                Label("設定", systemImage: "gearshape")
            }
            .tag(AppFeature.Tab.settings)
        }
    }
}
