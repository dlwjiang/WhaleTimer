import Foundation
import Testing
@testable import BankeCore

@Test func packsPartitionPaidCompanionsAndUnknownProductsUnlockNothing() {
    #expect(Companion.free == [.mochi, .pip, .pebble])
    #expect(Companion.allCases.count == 15)
    let paid = CompanionPack.allCases.flatMap(\.companions)
    #expect(Set(paid).count == 12)
    #expect(Set(paid).union(Companion.free) == Set(Companion.allCases))
    #expect(Companion.allCases.filter { $0.isAvailable(in: ["unknown.product"]) } == Companion.free)
    for pack in CompanionPack.allCases {
        #expect(pack.companions.count == 3)
        #expect(Companion.allCases.filter { $0.isAvailable(in: [pack.productID]) } == Companion.free + pack.companions)
    }
}

@Test func paidCompanionSurvivesStateRoundTripWithoutChangingDeadline() throws {
    var state = StudyState()
    state.session.start(at: Date(timeIntervalSince1970: 1_800_000_000))
    state.companion = .nova
    let restored = StudyState.restore(try JSONEncoder().encode(state))
    #expect(restored.companion == .nova)
    #expect(restored.session.deadline == state.session.deadline)
    #expect(restored.completedInCycle == 0)
}

@Test func collectionUnlocksAllFourPacksAndPreventsOverlappingPurchases() {
    #expect(CompanionPack.collectionProductID == "app.banke.companions.collection.v1")
    #expect(CompanionPack.collectionPacks == [.midnightCafe, .moonlightAcademy, .orbitalNightShift, .dawnPatrol])
    #expect(CompanionPack.collectionMembers.count == 4)
    #expect(CompanionPack.collectionPacks.flatMap(\.companions).count == 12)
    #expect(CompanionPack.shouldOfferCollection(owned: []))
    let collection: Set<String> = [CompanionPack.collectionProductID]
    #expect(!CompanionPack.shouldOfferCollection(owned: collection))
    for pack in CompanionPack.collectionPacks {
        #expect(!CompanionPack.shouldOfferCollection(owned: [pack.productID]))
        #expect(pack.isOwned(in: collection))
    }
    #expect(Companion.allCases.allSatisfy { $0.isAvailable(in: collection) })
    #expect(CompanionPack.dawnPatrol.companions == [.maris, .wick, .cove])
}

@Test func companionPosesFollowTheTimerAndSheetOrder() {
    #expect(CompanionPose.allCases.map(\.frameIndex) == [0, 1, 2, 3])
    #expect(CompanionPose.resolve(phase: .focus, status: .ready) == .idle)
    #expect(CompanionPose.resolve(phase: .focus, status: .preparing) == .idle)
    #expect(CompanionPose.resolve(phase: .focus, status: .running) == .focus)
    #expect(CompanionPose.resolve(phase: .focus, status: .paused) == .rest)
    #expect(CompanionPose.resolve(phase: .focus, status: .preparationPaused) == .rest)
    for phase in [SessionPhase.shortBreak, .longBreak] {
        #expect(CompanionPose.resolve(phase: phase, status: .running) == .rest)
        #expect(CompanionPose.resolve(phase: phase, status: .ready) == .rest)
    }
    for phase in [SessionPhase.focus, .shortBreak, .longBreak] {
        #expect(CompanionPose.resolve(phase: phase, status: .complete) == .happy)
    }
}

@Test func finalCountdownKeepsTheRunningPoseUntilCompletion() {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    for phase in [SessionPhase.focus, .shortBreak, .longBreak] {
        var session = FocusSession()
        session.prepare(phase, seconds: 6)
        session.start(at: start)
        for remaining in stride(from: 5, through: 0, by: -1) {
            session.reconcile(at: start.addingTimeInterval(Double(6 - remaining)))
            let expected: CompanionPose = remaining == 0 ? .happy : (phase == .focus ? .focus : .rest)
            for companion in Companion.allCases {
                #expect(CompanionPose.resolve(for: companion, session: session, greeting: nil) == expected)
            }
        }
    }
}

@Test func greetingStaysWithTheTappedCompanionAndYieldsToTimerTransitions() {
    var session = FocusSession()
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let tap = CompanionGreeting(companion: .pip, session: session)
    #expect(CompanionPose.resolve(for: .pip, session: session, greeting: tap) == .happy)
    #expect(CompanionPose.resolve(for: .pebble, session: session, greeting: tap) == .idle)
    session.beginPreparation()
    #expect(CompanionPose.resolve(for: .pip, session: session, greeting: tap) == .idle)
    session.pause(at: now)
    #expect(CompanionPose.resolve(for: .pip, session: session, greeting: tap) == .rest)
    session.beginPreparation()
    session.finishPreparation(at: now)
    #expect(CompanionPose.resolve(for: .pip, session: session, greeting: tap) == .focus)
    let runningTap = CompanionGreeting(companion: .pip, session: session)
    #expect(CompanionPose.resolve(for: .pip, session: session, greeting: runningTap) == .happy)
    session.pause(at: now)
    #expect(CompanionPose.resolve(for: .pip, session: session, greeting: runningTap) == .rest)
    session.start(at: now)
    #expect(CompanionPose.resolve(for: .pip, session: session, greeting: nil) == .focus)
    session.prepare(.focus, seconds: 60)
    #expect(CompanionPose.resolve(for: .pip, session: session, greeting: tap) == .idle)
}

@Test func productionSpriteFramesMatchTheArtManifest() throws {
    struct Sheet: Decodable {
        let frames: [String]?
        let bounds: [[Int]]?
    }
    struct Manifest: Decodable { let assets: [String: Sheet] }
    let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Design/DuoLayers/manifest.json")
    let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: url))
    for companion in Companion.allCases {
        let sheet = try #require(manifest.assets[companion.rawValue])
        #expect(sheet.frames == CompanionPose.allCases.map(\.rawValue))
        let boxes = try #require(sheet.bounds)
        try #require(boxes.count == CompanionPose.allCases.count)
        for pose in CompanionPose.allCases {
            let box = DeviceRoomSprite.bounds(companion: companion, pose: pose)
            let pixels = [box.minX * 900, box.minY * 600, box.width * 900, box.height * 600]
            #expect(pixels.map { Int($0.rounded()) } == boxes[pose.frameIndex])
            #expect(box.minX > 0 && box.minY > 0 && box.maxX < 1 && box.maxY < 1)
            #expect(box.contains(CompanionSpriteRegistration(companion, pose: pose).mouth))
        }
    }
}

@Test func dawnPatrolResourcesAndEntitlementsMatchStoreKit() throws {
    struct Product: Decodable {
        let productID: String
        let type: String
    }
    struct Config: Decodable { let products: [Product] }
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    let config = try JSONDecoder().decode(Config.self, from: Data(contentsOf: root.appendingPathComponent("Commerce/Companions.storekit")))
    #expect(Set(config.products.map(\.productID)) == CompanionPack.productIDs)
    #expect(config.products.allSatisfy { $0.type == "NonConsumable" })
    #expect(CompanionPack.dawnPatrol.productID == "app.banke.companions.dawnPatrol.v1")
    for companion in CompanionPack.dawnPatrol.companions {
        #expect(companion.duoRoom == .harbor)
        #expect(companion.pack == .dawnPatrol)
        for language in Set(AppLanguage.allCases.map(\.voiceDirectory)) {
            let directory = root.appendingPathComponent("Banke/Audio/Voices/\(language)/\(companion.voiceProfile.rawValue)")
            let clips = try FileManager.default.contentsOfDirectory(atPath: directory.path)
            #expect(clips.filter { $0.hasSuffix(".m4a") }.count == 13)
        }
    }
}
