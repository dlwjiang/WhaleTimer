import SwiftUI

@main
struct BankeApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(L10n.preferenceKey) private var languagePreference = "system"
    @State private var deviceLanguage = AppLanguage.resolve(preference: "system")
    @State private var wasBackgrounded = false
    @StateObject private var purchases: PurchaseStore
    @StateObject private var store: StudyStore

    init() {
        let initialLanguage = UserDefaults.standard.string(forKey: L10n.preferenceKey) ?? "system"
        L10n.syncPreferenceToSharedGroup(initialLanguage)
        let purchases = PurchaseStore()
        let store = StudyStore(purchases: purchases)
        store.onStateDidChange = { state, companion in
            LiveActivityManager.shared.sync(state: state, companion: companion)
        }
        store.onForegroundReconcile = { state, companion in
            LiveActivityManager.shared.reconcileForeground(state: state, companion: companion)
        }
        TimerCommandBridge.liveStoreHandler = { [weak store] command in
            await store?.handleExternalCommandAsync(command)
        }
        _purchases = StateObject(wrappedValue: purchases)
        _store = StateObject(wrappedValue: store)
    }

    var body: some Scene {
        WindowGroup {
            StudyView()
                .environmentObject(store)
                .environmentObject(store.audio)
                .environmentObject(purchases)
                .environmentObject(purchases.access)
                .environment(\.locale, Locale(identifier: (languagePreference == "system" ? deviceLanguage : AppLanguage.resolve(preference: languagePreference)).rawValue))
                .tint(Palette.fern)
                .onChange(of: languagePreference) { _, newValue in
                    L10n.syncPreferenceToSharedGroup(newValue)
                    store.languageChanged()
                }
                .onReceive(NotificationCenter.default.publisher(for: NSLocale.currentLocaleDidChangeNotification)) { _ in
                    L10n.invalidateLanguageCache()
                    deviceLanguage = AppLanguage.resolve(preference: "system")
                    if languagePreference == "system" { store.languageChanged() }
                }
                .task {
                    LiveActivityManager.shared.sync(state: store.state, companion: store.companion)
                    await purchases.start()
                }
                .onChange(of: purchases.accessSnapshot) { _, _ in store.reconcileCompanionAccess() }
        }
        .onChange(of: scenePhase) { _, phase in
            // App-level scenePhase reflects the aggregate state across all iPad windows,
            // so backgrounding one window never stops the clock in another visible window.
            switch phase {
            case .active:
                store.foreground()
                if wasBackgrounded {
                    wasBackgrounded = false
                    Task { await purchases.refreshEntitlements() }
                }
            case .background:
                wasBackgrounded = true
                store.background()
            case .inactive:
                // Control Center, StoreKit sheets, and mid-fold transitions emit
                // .inactive; keep preparation and audio intact unless backgrounded.
                break
            @unknown default:
                break
            }
        }
    }
}
