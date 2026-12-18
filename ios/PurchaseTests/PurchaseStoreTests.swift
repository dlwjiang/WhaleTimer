import XCTest
import StoreKit
import StoreKitTest
@testable import Banke

/// Exercises Apple's local StoreKit service, including verified transactions and updates.
@MainActor
final class PurchaseStoreTests: XCTestCase {
    private var session: SKTestSession!
    private var purchases: PurchaseStore!
    private var defaults: UserDefaults!
    private let suite = "BankePurchaseTests.store"

    override func setUp() async throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Companions", withExtension: "storekit"))
        session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        purchases = PurchaseStore(defaults: defaults)
        await purchases.start()
        XCTAssertEqual(purchases.products.count, 5, purchases.message ?? "Missing products")
    }

    override func tearDown() async throws {
        purchases = nil
        session.clearTransactions()
        session.resetToDefaultState()
        session = nil
        defaults.removePersistentDomain(forName: suite)
        defaults = nil
    }

    func testProductsAndFreeAccess() {
        XCTAssertEqual(Set(purchases.products.keys), CompanionPack.productIDs)
        XCTAssertEqual(purchases.availableCompanions, [.mochi, .pip, .pebble])
        for pack in CompanionPack.allCases {
            XCTAssertEqual(purchases.products[pack.productID]?.price, Decimal(string: "3.99"))
            XCTAssertEqual(purchases.products[pack.productID]?.type, .nonConsumable)
        }
        XCTAssertEqual(purchases.products[CompanionPack.collectionProductID]?.price, Decimal(string: "8.99"))
    }

    func testIndividualPurchaseRestoresWithoutDoubleCharging() async throws {
        let id = CompanionPack.midnightCafe.productID
        await purchases.purchase(id)
        XCTAssertEqual(purchases.availableCompanions, [.mochi, .pip, .pebble, .jun, .bean, .maple])
        XCTAssertFalse(CompanionPack.shouldOfferCollection(owned: purchases.ownedProductIDs))
        let count = session.allTransactions().count
        await purchases.purchase(id)
        await purchases.purchase(CompanionPack.collectionProductID)
        XCTAssertEqual(session.allTransactions().count, count)
        let recreated = PurchaseStore(defaults: defaults)
        await recreated.start()
        XCTAssertEqual(recreated.ownedProductIDs, [id])
        await recreated.restore()
        XCTAssertEqual(recreated.availableCompanions, [.mochi, .pip, .pebble, .jun, .bean, .maple])
    }

    func testDawnPatrolOwnershipPreventsCollectionOverlap() async throws {
        await purchases.purchase(CompanionPack.dawnPatrol.productID)
        XCTAssertEqual(purchases.availableCompanions, Companion.free + [.maris, .wick, .cove])
        XCTAssertFalse(CompanionPack.shouldOfferCollection(owned: purchases.ownedProductIDs))
        await purchases.purchase(CompanionPack.collectionProductID)
        XCTAssertEqual(session.allTransactions().count, 1)
        XCTAssertEqual(purchases.ownedProductIDs, [CompanionPack.dawnPatrol.productID])
    }

    func testCollectionRestoresDawnPatrolWithoutAnotherPurchase() async throws {
        await purchases.purchase(CompanionPack.collectionProductID)
        let restored = PurchaseStore(defaults: defaults)
        await restored.start()
        await restored.restore()
        XCTAssertEqual(restored.availableCompanions, Companion.allCases)
        await restored.purchase(CompanionPack.dawnPatrol.productID)
        XCTAssertEqual(session.allTransactions().count, 1)
        XCTAssertEqual(restored.ownedProductIDs, [CompanionPack.collectionProductID])
    }

    func testCollectionUnlocksAllFourPacksAndRefundRemovesAccess() async throws {
        await purchases.purchase(CompanionPack.collectionProductID)
        XCTAssertEqual(purchases.availableCompanions, Companion.allCases)
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "BankePurchaseTests.refund"))
        defaults.removePersistentDomain(forName: "BankePurchaseTests.refund")
        defer { defaults.removePersistentDomain(forName: "BankePurchaseTests.refund") }
        let study = StudyStore(purchases: purchases, defaults: defaults)
        study.select(.maris)
        XCTAssertEqual(study.companion, .maris)
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.primaryAction()
        try await eventually { study.session.status == .running }
        let deadline = study.session.deadline
        let transaction = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier: transaction.identifier)
        try await eventually { self.purchases.ownedProductIDs.isEmpty }
        study.reconcileCompanionAccess()
        XCTAssertEqual(study.companion, .mochi)
        XCTAssertEqual(study.state.companion, .mochi)
        XCTAssertEqual(study.session.deadline, deadline)
        XCTAssertEqual(study.session.status, .running)
        study.select(.atlas)
        XCTAssertEqual(study.companion, .mochi)
        XCTAssertEqual(purchases.availableCompanions, [.mochi, .pip, .pebble])
        study.reset()
    }

    func testPendingApprovalUnlocksOnlyAfterConfirmation() async throws {
        session.askToBuyEnabled = true
        let id = CompanionPack.moonlightAcademy.productID
        await purchases.purchase(id)
        XCTAssertEqual(purchases.availableCompanions, [.mochi, .pip, .pebble])
        XCTAssertTrue(purchases.pendingProductIDs.contains(id))
        XCTAssertTrue(purchases.isPendingConflict(CompanionPack.collectionProductID))
        // Pending Ask-to-Buy state survives relaunch before StoreKit confirms approval.
        let relaunched = PurchaseStore(defaults: defaults)
        XCTAssertTrue(relaunched.pendingProductIDs.contains(id))
        XCTAssertTrue(relaunched.isPendingConflict(CompanionPack.collectionProductID))
        let transaction = try XCTUnwrap(session.allTransactions().first)
        try session.approveAskToBuyTransaction(identifier: transaction.identifier)
        try await eventually { self.purchases.ownedProductIDs.contains(id) }
        XCTAssertEqual(purchases.availableCompanions, [.mochi, .pip, .pebble, .luna, .atlas, .wisp])
        XCTAssertFalse(purchases.pendingProductIDs.contains(id))
    }

    func testFailedAndCancelledPurchasesNeverGrantAccess() async throws {
        try await session.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)
        await purchases.purchase(CompanionPack.orbitalNightShift.productID)
        XCTAssertEqual(purchases.availableCompanions, [.mochi, .pip, .pebble])
        XCTAssertFalse(purchases.isBusy)
        try await session.setSimulatedError(.generic(.notAvailableInStorefront), forAPI: .purchase)
        await purchases.purchase(CompanionPack.orbitalNightShift.productID)
        XCTAssertTrue(purchases.ownedProductIDs.isEmpty)
        XCTAssertNotNil(purchases.message)
        XCTAssertFalse(purchases.isBusy)
    }

    func testUnverifiedPurchaseNeverGrantsAccess() async throws {
        try await session.setSimulatedError(.verification(.invalidSignature), forAPI: .verification)
        await purchases.purchase(CompanionPack.midnightCafe.productID)
        XCTAssertEqual(purchases.availableCompanions, [.mochi, .pip, .pebble])
        XCTAssertNotNil(purchases.message)
    }

    func testStoreAndRestoreFailureKeepExistingAccess() async throws {
        await purchases.purchase(CompanionPack.orbitalNightShift.productID)
        let owned = purchases.ownedProductIDs
        try await session.setSimulatedError(.generic(.notAvailableInStorefront), forAPI: .loadProducts)
        await purchases.loadProducts()
        XCTAssertEqual(purchases.ownedProductIDs, owned)
        XCTAssertNotNil(purchases.message)
        try await session.setSimulatedError(.generic(.notAvailableInStorefront), forAPI: .appStoreSync)
        await purchases.restore()
        XCTAssertEqual(purchases.ownedProductIDs, owned)
        XCTAssertNotNil(purchases.message)
        XCTAssertFalse(purchases.isRestoring)
    }

    func testDeclinedAskToBuyDoesNotPermanentlyBlockRetry() async throws {
        session.askToBuyEnabled = true
        let collectionID = CompanionPack.collectionProductID
        await purchases.purchase(collectionID)
        XCTAssertTrue(purchases.pendingProductIDs.contains(collectionID))
        XCTAssertTrue(purchases.isPendingConflict(CompanionPack.dawnPatrol.productID))
        let tx = try XCTUnwrap(session.allTransactions().first)
        try session.declineAskToBuyTransaction(identifier: tx.identifier)
        // StoreKitTest keeps a declined SK1 record in currentEntitlements until removed;
        // real App Store delivers no entitlement when Ask to Buy is declined.
        try session.deleteTransaction(identifier: tx.identifier)

        // Recreate store after decline: stale pendingProductIDs persists across relaunches.
        let relaunched = PurchaseStore(defaults: defaults)
        await relaunched.start()
        XCTAssertTrue(relaunched.pendingProductIDs.contains(collectionID))
        XCTAssertTrue(relaunched.isPendingConflict(CompanionPack.midnightCafe.productID))
        session.askToBuyEnabled = false
        // User can deliberately retry purchasing an individual pack despite the stale pending state.
        await relaunched.purchase(CompanionPack.midnightCafe.productID)
        XCTAssertTrue(relaunched.ownedProductIDs.contains(CompanionPack.midnightCafe.productID))
        XCTAssertFalse(relaunched.pendingProductIDs.contains(collectionID))
    }

    func testOutOfProcessCommandRejectsRefundedCompanion() async throws {
        await purchases.purchase(CompanionPack.collectionProductID)
        XCTAssertTrue(purchases.ownedProductIDs.contains(CompanionPack.collectionProductID))
        // Refund the transaction in StoreKit while leaving a stale mirror in defaults.
        let tx = try XCTUnwrap(session.allTransactions().first)
        try session.refundTransaction(identifier: tx.identifier)
        try await eventually { self.purchases.ownedProductIDs.isEmpty }
        defaults.set([CompanionPack.collectionProductID], forKey: SharedStorage.ownedProductsKey)

        let previousHandler = TimerCommandBridge.liveStoreHandler
        TimerCommandBridge.liveStoreHandler = nil
        defer { TimerCommandBridge.liveStoreHandler = previousHandler }

        let result = await TimerCommandBridge.perform(.selectCompanion(.atlas), defaults: defaults)
        XCTAssertEqual(result.companion, .mochi)
        XCTAssertEqual(SharedStorage.readSnapshot(from: defaults).companion, .mochi)
    }

    private func eventually(_ condition: @escaping @MainActor () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(8)
        while !condition(), Date() < deadline {
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertTrue(condition(), "StoreKit transaction update did not arrive")
    }
}
