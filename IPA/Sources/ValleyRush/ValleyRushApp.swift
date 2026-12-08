import SwiftUI
import UIKit

@main
struct ValleyRushApp: App {
    @UIApplicationDelegateAdaptor(ValleyRushAppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()
    @AppStorage("vr_appearance") private var appearanceRaw: String = AppAppearance.system.rawValue
    @Environment(\.scenePhase) private var scenePhase

    init() {
        UIScrollView.appearance().keyboardDismissMode = .interactive
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .environmentObject(appState.wishlistStore)
                .preferredColorScheme(AppAppearance(rawValue: appearanceRaw)?.colorScheme)
                .onOpenURL { url in
                    appState.handleDeepLink(url)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        Task { await appState.onForegroundResume() }
                    }
                }
        }
    }
}
