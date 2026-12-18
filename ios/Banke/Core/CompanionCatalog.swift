import Foundation

enum CompanionPack: String, CaseIterable, Identifiable, Sendable {
    case midnightCafe, moonlightAcademy, orbitalNightShift, dawnPatrol
    var id: String { rawValue }
    var productID: String { "app.banke.companions.\(rawValue).v1" }
    static let collectionProductID = "app.banke.companions.collection.v1"
    // Keep the purchased roster explicit when adding future packs.
    static let collectionPacks: [Self] = [.midnightCafe, .moonlightAcademy, .orbitalNightShift, .dawnPatrol]
    static let collectionMembers = Set(collectionPacks.map(\.productID))
    static let productIDs = Set(allCases.map(\.productID) + [collectionProductID])

    var title: String {
        switch self {
        case .midnightCafe: L10n.text("Midnight Café")
        case .moonlightAcademy: L10n.text("Moonlight Academy")
        case .orbitalNightShift: L10n.text("Orbital Night Shift")
        case .dawnPatrol: L10n.text("Dawn Patrol")
        }
    }
    var subtitle: String {
        switch self {
        case .midnightCafe: L10n.text("A warm window for your late-night ideas.")
        case .moonlightAcademy: L10n.text("One more page under a sky full of stars.")
        case .orbitalNightShift: L10n.text("A small crew for your next big mission.")
        case .dawnPatrol: L10n.text("A quiet start before the harbor wakes.")
        }
    }
    var companions: [Companion] {
        switch self {
        case .midnightCafe: [.jun, .bean, .maple]
        case .moonlightAcademy: [.luna, .atlas, .wisp]
        case .orbitalNightShift: [.nova, .orbit, .comet]
        case .dawnPatrol: [.maris, .wick, .cove]
        }
    }
    func isOwned(in productIDs: Set<String>) -> Bool {
        productIDs.contains(productID) || (Self.collectionMembers.contains(productID) && productIDs.contains(Self.collectionProductID))
    }
    static func shouldOfferCollection(owned productIDs: Set<String>) -> Bool {
        // StoreKit does not automatically credit earlier individual purchases.
        collectionPacks.allSatisfy { !$0.isOwned(in: productIDs) }
    }
}

enum Companion: String, CaseIterable, Codable, Identifiable, Sendable {
    case mochi, pip, pebble, jun, bean, maple, luna, atlas, wisp, nova, orbit, comet, maris, wick, cove
    var id: String { rawValue }
    static let free: [Companion] = [.mochi, .pip, .pebble]
    var pack: CompanionPack? {
        switch self {
        case .mochi, .pip, .pebble: nil
        case .jun, .bean, .maple: .midnightCafe
        case .luna, .atlas, .wisp: .moonlightAcademy
        case .nova, .orbit, .comet: .orbitalNightShift
        case .maris, .wick, .cove: .dawnPatrol
        }
    }
    var name: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    var role: String {
        switch self {
        case .mochi: L10n.text("Your quiet desk cat")
        case .pip: L10n.text("Your botanical study buddy")
        case .pebble: L10n.text("Your gentle river otter")
        case .jun: L10n.text("Your midnight barista")
        case .bean: L10n.text("Your café cat")
        case .maple: L10n.text("Your red-panda baker")
        case .luna: L10n.text("Your star-atlas scholar")
        case .atlas: L10n.text("Your little library owl")
        case .wisp: L10n.text("Your little moth librarian")
        case .nova: L10n.text("Your orbital study partner")
        case .orbit: L10n.text("Your pocket mission robot")
        case .comet: L10n.text("Your space courier")
        case .maris: L10n.text("Your lighthouse keeper")
        case .wick: L10n.text("Your puffin navigator")
        case .cove: L10n.text("Your harbor seal")
        }
    }
    /// Reuse the same reviewed recording set for audio and localized captions.
    var voiceProfile: Companion {
        switch self {
        case .maris: .wisp
        case .wick: .atlas
        case .cove: .pebble
        default: self
        }
    }
    var greeting: String { L10n.voice("greeting", companion: self) }
    func isAvailable(in productIDs: Set<String>) -> Bool { pack?.isOwned(in: productIDs) ?? true }
}

/// A tap reaction belongs to one companion and ends as soon as the timer changes state.
struct CompanionGreeting: Equatable, Sendable {
    let companion: Companion
    let sessionID: UUID
    let status: SessionStatus

    init(companion: Companion, session: FocusSession) {
        self.companion = companion
        sessionID = session.id
        status = session.status
    }
}

/// Row-major cells of the shared 2×2 sprite sheets.
enum CompanionPose: String, CaseIterable, Sendable {
    case idle, focus, rest, happy

    var frameIndex: Int {
        switch self {
        case .idle: 0
        case .focus: 1
        case .rest: 2
        case .happy: 3
        }
    }

    /// Each cell can contain a different prop. Only a tap or timer transition
    /// may change it. Playing a voice clip and updating captions leave it alone.
    static func resolve(for companion: Companion, session: FocusSession, greeting: CompanionGreeting?) -> Self {
        if let greeting, session.status != .preparing,
           greeting == CompanionGreeting(companion: companion, session: session) {
            return .happy
        }
        return resolve(phase: session.phase, status: session.status)
    }

    static func resolve(phase: SessionPhase, status: SessionStatus) -> Self {
        if status == .complete { return .happy }
        if phase != .focus { return .rest }
        switch status {
        case .running: return .focus
        case .paused, .preparationPaused: return .rest
        default: return .idle
        }
    }
}
