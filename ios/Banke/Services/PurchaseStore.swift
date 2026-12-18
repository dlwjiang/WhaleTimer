import Foundation
import Combine
import StoreKit

/// Entitlement-only observable so `CompanionScene` updates solely on verified
/// ownership changes and never on product loading, prices, or store messages.
@MainActor
final class CompanionAccessModel: ObservableObject {
    @Published private(set) var ownedProductIDs: Set<String> = []
    @Published private(set) var hasLoadedEntitlements = false
    @Published private(set) var availableCompanions: [Companion] = Companion.free

    func update(ownedProductIDs: Set<String>, hasLoadedEntitlements: Bool) {
        let nextAvailable = Companion.allCases.filter { $0.isAvailable(in: ownedProductIDs) }
        if self.ownedProductIDs != ownedProductIDs { self.ownedProductIDs = ownedProductIDs }
        if self.hasLoadedEntitlements != hasLoadedEntitlements { self.hasLoadedEntitlements = hasLoadedEntitlements }
        if self.availableCompanions != nextAvailable { self.availableCompanions = nextAvailable }
    }
}

/// Access comes only from StoreKit-verified non-consumables, never a saved Boolean.
@MainActor
final class PurchaseStore: ObservableObject {
    struct AccessSnapshot: Equatable {
        let ownedProductIDs: Set<String>
        let hasLoadedEntitlements: Bool
    }

    let access = CompanionAccessModel()
    @Published private(set) var products: [String: Product] = [:]
    @Published private(set) var ownedProductIDs: Set<String> = []
    @Published private(set) var hasLoadedEntitlements = false
    @Published private(set) var isLoadingProducts = false
    @Published private(set) var isRestoring = false
    @Published private(set) var purchasingID: String?
    @Published private(set) var pendingProductIDs: Set<String> = []
    @Published var message: String?
    private let defaults: UserDefaults
    private let pendingKey = "banke.pendingProducts.v1"
    private var updatesTask: Task<Void, Never>?
    private var latestRefreshTask: Task<Void, Never>?
    private var latestRefreshTaskID: Int?
    private var refreshVersion = 0
    private var started = false
    private var isProductLoadMessage = false

    init(defaults: UserDefaults = SharedStorage.defaults) {
        self.defaults = defaults
        if let saved = defaults.stringArray(forKey: pendingKey) {
            pendingProductIDs = Set(saved.filter { CompanionPack.productIDs.contains($0) })
        }
    }

    var availableCompanions: [Companion] { access.availableCompanions }
    var accessSnapshot: AccessSnapshot {
        AccessSnapshot(ownedProductIDs: ownedProductIDs, hasLoadedEntitlements: hasLoadedEntitlements)
    }
    var isBusy: Bool { purchasingID != nil || isRestoring }

    func start() async {
        guard !started else { return }
        started = true
        // Listen before taking a snapshot so approvals outside the app are not lost.
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                guard !Task.isCancelled else { return }
                await self?.handle(result)
            }
        }
        await ensureEntitlementsLoaded()
        await loadProducts()
    }

    deinit { updatesTask?.cancel() }

    func loadProducts() async {
        guard !isLoadingProducts else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            let fetched = try await Product.products(for: CompanionPack.productIDs)
            products = Dictionary(uniqueKeysWithValues: fetched.filter { $0.type == .nonConsumable }.map { ($0.id, $0) })
            if products.count != CompanionPack.productIDs.count {
                message = "Some packs are unavailable. You can still preview them and use owned companions."
                isProductLoadMessage = true
            } else if isProductLoadMessage {
                message = nil
                isProductLoadMessage = false
            }
        } catch {
            message = "Couldn’t load the store. Check your connection and retry. Owned companions remain available."
            isProductLoadMessage = true
        }
    }

    func ensureEntitlementsLoaded() async {
        while !hasLoadedEntitlements && !Task.isCancelled {
            if let task = latestRefreshTask {
                await task.value
            } else {
                await refreshEntitlements()
            }
        }
    }

    func refreshEntitlements() async {
        refreshVersion += 1
        let version = refreshVersion
        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.latestRefreshTaskID == version {
                    self.latestRefreshTask = nil
                    self.latestRefreshTaskID = nil
                }
            }
            var owned = Set<String>()
            for await result in Transaction.currentEntitlements {
                guard case .verified(let transaction) = result,
                      transaction.productType == .nonConsumable,
                      CompanionPack.productIDs.contains(transaction.productID),
                      transaction.revocationDate == nil else { continue }
                owned.insert(transaction.productID)
            }
            guard version == self.refreshVersion else { return }
            var nextPending = self.pendingProductIDs.subtracting(owned)
            if owned.contains(CompanionPack.collectionProductID) {
                nextPending.subtract(CompanionPack.collectionMembers)
            } else if !CompanionPack.shouldOfferCollection(owned: owned) {
                nextPending.remove(CompanionPack.collectionProductID)
            }
            if self.ownedProductIDs != owned { self.ownedProductIDs = owned }
            if !self.hasLoadedEntitlements { self.hasLoadedEntitlements = true }
            if self.pendingProductIDs != nextPending {
                self.pendingProductIDs = nextPending
                self.persistPending()
            }
            self.access.update(ownedProductIDs: owned, hasLoadedEntitlements: true)
            self.syncOwnedMirror(owned)
        }
        latestRefreshTask = task
        latestRefreshTaskID = version
        await task.value
    }

    func isPendingConflict(_ productID: String) -> Bool {
        pendingProductIDs.contains(productID) ||
        (productID == CompanionPack.collectionProductID && !pendingProductIDs.isDisjoint(with: CompanionPack.collectionMembers)) ||
        (CompanionPack.collectionMembers.contains(productID) && pendingProductIDs.contains(CompanionPack.collectionProductID))
    }

    func purchase(_ productID: String) async {
        guard !isBusy, hasLoadedEntitlements else { return }
        guard CompanionPack.productIDs.contains(productID), let product = products[productID] else {
            message = "This pack is unavailable. Please try again later."
            isProductLoadMessage = false
            return
        }
        purchasingID = productID
        message = nil
        isProductLoadMessage = false
        defer { purchasingID = nil }
        // Pending Ask to Buy is informational because StoreKit sends no event on decline.
        // Refresh entitlements first so an already-approved request unlocks without re-buying.
        if isPendingConflict(productID) {
            await refreshEntitlements()
        }
        if productID == CompanionPack.collectionProductID {
            guard CompanionPack.shouldOfferCollection(owned: ownedProductIDs) else { return }
        } else if let pack = CompanionPack.allCases.first(where: { $0.productID == productID }), pack.isOwned(in: ownedProductIDs) {
            return
        }
        do {
            switch try await product.purchase() {
            case .success(let result): await handle(result)
            case .pending:
                pendingProductIDs.insert(productID)
                persistPending()
                message = "Awaiting approval. Companions unlock when the App Store confirms the purchase."
                isProductLoadMessage = false
            case .userCancelled:
                pendingProductIDs.remove(productID)
                persistPending()
            @unknown default:
                message = "The purchase hasn’t completed. Please try again later."
                isProductLoadMessage = false
            }
        } catch {
            message = "Couldn’t finish the purchase. Retry, or restore purchases if you were charged."
            isProductLoadMessage = false
        }
    }

    func restore() async {
        guard !isBusy else { return }
        isRestoring = true
        message = nil
        isProductLoadMessage = false
        defer { isRestoring = false }
        do {
            // Only an explicit user action calls sync, which can ask for Apple Account sign-in.
            try await AppStore.sync()
            await refreshEntitlements()
            message = ownedProductIDs.isEmpty ? "No companion purchases were found for this Apple Account." : "Your companion purchases are restored."
            isProductLoadMessage = false
        } catch {
            message = "Couldn’t restore purchases. Check your connection and Apple Account, then retry."
            isProductLoadMessage = false
        }
    }

    private func handle(_ result: VerificationResult<Transaction>) async {
        guard case .verified(let transaction) = result else {
            message = "The App Store couldn’t verify this purchase. Restore purchases or retry."
            isProductLoadMessage = false
            return
        }
        guard CompanionPack.productIDs.contains(transaction.productID), transaction.productType == .nonConsumable else { return }
        // Invalidate an in-flight snapshot before applying the verified update.
        refreshVersion += 1
        var nextOwned = ownedProductIDs
        if transaction.revocationDate == nil { nextOwned.insert(transaction.productID) }
        else { nextOwned.remove(transaction.productID) }
        if ownedProductIDs != nextOwned { ownedProductIDs = nextOwned }
        access.update(ownedProductIDs: nextOwned, hasLoadedEntitlements: hasLoadedEntitlements)
        syncOwnedMirror(nextOwned)
        if pendingProductIDs.remove(transaction.productID) != nil {
            persistPending()
        }
        if message != nil { message = nil }
        isProductLoadMessage = false
        await transaction.finish()
        await refreshEntitlements()
    }

    private func syncOwnedMirror(_ owned: Set<String>) {
        let sortedOwned = Array(owned).sorted()
        if defaults.stringArray(forKey: SharedStorage.ownedProductsKey) != sortedOwned {
            defaults.set(sortedOwned, forKey: SharedStorage.ownedProductsKey)
        }
    }

    private func persistPending() {
        if pendingProductIDs.isEmpty {
            defaults.removeObject(forKey: pendingKey)
        } else {
            defaults.set(Array(pendingProductIDs).sorted(), forKey: pendingKey)
        }
    }
}
