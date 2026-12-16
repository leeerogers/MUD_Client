import SwiftUI

@main
struct WuShenMudApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = MudGameStore()

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
                .environment(\.openURL, OpenURLAction { url in
                    if let cmd = MudRichText.decodeCommandURL(url) {
                        WuxiaHaptics.lightTap()
                        store.sendCommand(cmd)
                        return .handled
                    }
                    return .systemAction
                })
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                store.handleSceneBecameActive()
            }
        }
    }
}
