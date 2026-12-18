import SwiftUI

@main
struct WuShenMudApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var store = MudGameStore()

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
                .onOpenURL { url in
                    store.handleIncomingExternalURL(url)
                }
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
            switch newPhase {
            case .active:
                store.handleSceneBecameActive()
            case .inactive:
                store.handleSceneWillResignActive()
            case .background:
                store.handleSceneDidEnterBackground()
            @unknown default:
                break
            }
        }
    }
}
