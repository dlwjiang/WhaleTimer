import SwiftUI

/// Bridges live horizontal carousel drag progress to full-screen room backdrops
/// without invalidating `StudyView` or `TimerPanel` on every gesture frame.
@MainActor
final class RoomDragTransition: ObservableObject {
    @Published var incomingRoom: DuoRoom?
    @Published var progress: Double = 0
    /// Tracks a room that has already finished crossfading during a swipe/step
    /// settle so `CrossfadingDeviceRoomBackdrop` swaps its base layer atomically
    /// instead of re-playing a fade from the previous room.
    private(set) var handedOffRoom: DuoRoom?
    /// Captures in-progress drag opacity when an external companion selection
    /// targets the same room mid-drag so the backdrop continues seamlessly.
    private(set) var carriedOver: (room: DuoRoom, progress: Double)?

    func update(position: Double, currentRoom: DuoRoom, incoming: DuoRoom) {
        let magnitude = min(1, abs(position))
        if magnitude <= 0.001 || incoming == currentRoom {
            if incomingRoom != nil || progress != 0 {
                incomingRoom = nil
                progress = 0
            }
        } else {
            carriedOver = nil
            if incomingRoom != incoming { incomingRoom = incoming }
            if abs(progress - magnitude) > 0.002 { progress = magnitude }
        }
    }

    /// Glides the active drag overlay back to zero opacity without removing
    /// `incomingRoom` prematurely, so cancelled swipes settle smoothly.
    func animateBack() {
        if progress != 0 {
            progress = 0
        }
    }

    /// Marks that `room` is already fully visible via the drag overlay and is
    /// about to be committed as the active room.
    func markHandoff(to room: DuoRoom, from currentRoom: DuoRoom) {
        carriedOver = nil
        guard room != currentRoom else {
            reset()
            return
        }
        handedOffRoom = room
    }

    /// Consumes a pending handoff once the backdrop adopts `room`, clearing the
    /// overlay only if no newer drag or step transition has superseded it.
    func consumeHandoff(for room: DuoRoom) -> Bool {
        guard handedOffRoom == room else { return false }
        handedOffRoom = nil
        if incomingRoom == room {
            incomingRoom = nil
            progress = 0
        }
        return true
    }

    /// Preserves live drag opacity when a programmatic selection matches the
    /// active drag destination so the backdrop continues fading from the current
    /// progress instead of flashing back to the outgoing room.
    func carryOverOrReset(for targetRoom: DuoRoom) {
        if incomingRoom == targetRoom, progress > 0.001 {
            handedOffRoom = nil
            carriedOver = (targetRoom, progress)
        } else {
            reset()
        }
    }

    func consumeCarryOver(for room: DuoRoom) -> Double? {
        guard let carried = carriedOver, carried.room == room else { return nil }
        carriedOver = nil
        if incomingRoom == room {
            incomingRoom = nil
            progress = 0
        }
        return carried.progress
    }

    func reset() {
        handedOffRoom = nil
        carriedOver = nil
        if incomingRoom != nil || progress != 0 {
            incomingRoom = nil
            progress = 0
        }
    }
}

struct CompanionScene: View {
    @EnvironmentObject private var store: StudyStore
    @ObservedObject var access: CompanionAccessModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .title2) private var speechSpace: CGFloat = 82
    @ScaledMetric(relativeTo: .subheadline) private var nameHeight: CGFloat = 44
    var compact = false
    var openness = 1.0
    var hinge: HingeOpenness? = nil
    var sceneHeight: CGFloat?
    var tabletopHingeY: CGFloat?
    var showsSelector = true
    var showsName = true
    var showsBackdrop = true
    var roomLedgeY: CGFloat?
    var viewportSize: CGSize?
    var minimumArtworkY: CGFloat = 0
    var roomDrag: RoomDragTransition? = nil

    @State private var selection: Companion?
    @State private var position = 0.0
    @State private var settling = false
    @State private var pendingTarget: Companion?
    @State private var horizontal = false
    @State private var ignoreCurrentTouch = false
    @GestureState private var touching = false
    @State private var settleTask: Task<Void, Never>?
    @State private var greeting: CompanionGreeting?
    @State private var greetingTask: Task<Void, Never>?

    private var selectorNameHeight: CGFloat { showsName ? nameHeight : 0 }
    private var companions: [Companion] {
        var list = access.availableCompanions
        // Preserve a persisted paid companion during cold-start entitlement loading
        // so the stage never flashes Mochi while the header displays the saved companion.
        if !access.hasLoadedEntitlements, !list.contains(store.companion) {
            list.append(store.companion)
        }
        return list
    }
    private func resolvedAnchor(in list: [Companion]) -> Companion {
        if let selection, list.contains(selection) { return selection }
        if list.contains(store.companion) { return store.companion }
        return list[0]
    }
    private func resolvedNeighbors(for anchor: Companion, in list: [Companion]) -> [Companion] {
        let index = list.firstIndex(of: anchor) ?? 0
        return [list[(index + list.count - 1) % list.count], list[index], list[(index + 1) % list.count]]
    }
    private var greetingContext: CompanionGreeting {
        CompanionGreeting(companion: store.companion, session: store.session)
    }

    var body: some View {
        let currentCompanions = companions
        let currentAnchor = resolvedAnchor(in: currentCompanions)
        let currentNeighbors = resolvedNeighbors(for: currentAnchor, in: currentCompanions)
        let theme = CompanionTheme(currentAnchor, colorScheme: colorScheme)
        let language = L10n.language
        GeometryReader { proxy in
            let artHeight = tabletopHingeY == nil && showsSelector ? max(100, proxy.size.height - selectorNameHeight - 24) : proxy.size.height
            let ledgeY = roomLedgeY ?? artHeight * 0.70
            let layout: CompanionArtworkLayout = tabletopHingeY.map { .seated(hingeY: $0) } ?? .perched(y: ledgeY)
            let slots = artworkSlots(neighbors: currentNeighbors, layout: layout, width: proxy.size.width, height: artHeight)
            let activeFrame = slots[1].frame
            VStack(spacing: 0) {
                ZStack {
                    HingeScopedCompanionArtwork(
                        hinge: hinge,
                        fallbackOpenness: openness,
                        slots: slots,
                        position: position,
                        width: proxy.size.width,
                        height: artHeight,
                        layout: layout,
                        reduceMotion: reduceMotion,
                        speechState: store.audio.speechState,
                        isDark: colorScheme == .dark,
                        animateLife: !reduceMotion && scenePhase == .active
                    )
                    .contentShape(Rectangle())
                    .simultaneousGesture(sceneGesture(width: proxy.size.width, hitRect: activeFrame.insetBy(dx: -24, dy: -20)))
                    .accessibilityElement(children: .ignore)
                    .modifier(CompanionAccessibilityModifier(
                        anchor: currentAnchor,
                        pose: slots[1].pose,
                        speechState: store.audio.speechState
                    ))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityHint(L10n.translate("Say hello to your companion", language: language))
                    .accessibilityAction { greet() }
                    .accessibilityAdjustableAction { direction in
                        if direction == .increment { settle(1) }
                        else if direction == .decrement { settle(-1) }
                    }
                    .focusable()
                    .onKeyPress(.leftArrow) { settle(-1); return .handled }
                    .onKeyPress(.rightArrow) { settle(1); return .handled }
                    HStack {
                        stepButton(previous: true, anchor: currentAnchor, theme: theme, language: language)
                        Spacer()
                        stepButton(previous: false, anchor: currentAnchor, theme: theme, language: language)
                    }.padding(.horizontal, 12)
                }.frame(height: artHeight)
                if tabletopHingeY == nil && showsSelector {
                    selector(companions: currentCompanions, anchor: currentAnchor, theme: theme)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .background {
                if tabletopHingeY == nil && showsBackdrop {
                    HingeScopedShelfCarouselBackdrop(
                        hinge: hinge,
                        fallbackOpenness: openness,
                        companions: currentNeighbors,
                        position: position,
                        width: proxy.size.width,
                        height: proxy.size.height,
                        ledgeY: ledgeY,
                        isDark: colorScheme == .dark
                    )
                    .accessibilityHidden(true)
                }
            }
            // The character can grow above its original stage during calibration.
            // Keep carousel neighbors inside their column, but do not cut off heads
            // or hanging feet at the stage's invisible top/bottom boundaries.
            .clipShape(CompanionStageBounds(verticalOverflow: roomLedgeY == nil ? 0 : proxy.size.height * 2))
        }
        // A shallow tabletop pane needs less empty stage beneath the face. Retain
        // scaled space for speech and the selector so accessibility sizes can scroll.
        .frame(height: tabletopHingeY != nil || roomLedgeY != nil || !showsSelector ? sceneHeight : max(sceneHeight ?? (compact ? 300 : 440),
                           speechSpace * 2 + selectorNameHeight + (compact ? 52 : 96)))
        .onAppear { selection = store.companion }
        .onChange(of: store.companion) { _, value in
            if value != selection {
                cancelRotation(commitPending: false, externalSelection: value)
                selection = value
            }
        }
        .onChange(of: access.availableCompanions) { _, _ in
            cancelRotation(commitPending: true)
            selection = store.companion
        }
        .onChange(of: greetingContext) { _, _ in cancelGreeting() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { cancelRotation(commitPending: true); cancelGreeting() }
        }
        .onChange(of: touching) { _, active in
            if !active {
                ignoreCurrentTouch = false
                // A gesture cancelled by scrolling/system interruption has no onEnded callback.
                if horizontal && !settling { settle(0) }
            }
        }
        .onChange(of: reduceMotion) { _, _ in cancelRotation(commitPending: true) }
        .onDisappear { cancelRotation(commitPending: true); cancelGreeting() }
    }

    private func artworkSlots(neighbors: [Companion], layout: CompanionArtworkLayout, width: CGFloat, height: CGFloat) -> [CompanionArtworkSlot] {
        CompanionArtworkSlot.make(
            companions: neighbors,
            layout: layout,
            width: width,
            height: height,
            viewport: viewportSize,
            minimumY: minimumArtworkY,
            pose: { CompanionPose.resolve(for: $0, session: store.session, greeting: greeting) }
        )
    }

    private func selector(companions: [Companion], anchor: Companion, theme: CompanionTheme) -> some View {
        VStack(spacing: 0) {
            if showsName {
                Text(anchor.name).font(.subheadline.weight(.semibold)).foregroundStyle(theme.accent)
                    .frame(minHeight: nameHeight)
            }
            HStack(spacing: 7) {
                ForEach(companions) { companion in
                    Circle().fill(companion == anchor ? theme.accent : theme.accent.opacity(0.22))
                        .frame(width: 5, height: 5)
                }
            }.frame(height: 24).accessibilityHidden(true)
        }
        .animation(CompanionTheme.transitionAnimation(reduceMotion: reduceMotion), value: anchor)
    }

    private func sceneGesture(width: CGFloat, hitRect: CGRect) -> some Gesture {
        // One recognizer classifies taps and drags, so an aborted swipe cannot also greet.
        DragGesture(minimumDistance: 0)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                guard !ignoreCurrentTouch else { return }
                guard abs(value.translation.width) >= 12,
                      abs(value.translation.width) > abs(value.translation.height) * 1.3 else { return }
                if settling {
                    commitSettlingImmediately()
                }
                horizontal = true
                let currentCompanions = companions
                let currentNeighbors = resolvedNeighbors(for: resolvedAnchor(in: currentCompanions), in: currentCompanions)
                let travel = max(180, min(360, width * 0.55))
                let nextPosition = min(1, max(-1, -value.translation.width / travel))
                position = nextPosition
                let incoming = currentNeighbors[nextPosition < 0 ? 0 : 2].duoRoom
                roomDrag?.update(position: nextPosition, currentRoom: currentNeighbors[1].duoRoom, incoming: incoming)
            }
            .onEnded { value in
                guard !ignoreCurrentTouch else {
                    ignoreCurrentTouch = false
                    return
                }
                if horizontal {
                    settle(InteractionGeometry.carouselDirection(x: value.translation.width, y: value.translation.height,
                        predictedX: value.predictedEndTranslation.width, width: width))
                } else {
                    let flick = InteractionGeometry.carouselDirection(x: value.translation.width, y: value.translation.height,
                        predictedX: value.predictedEndTranslation.width, width: width)
                    if flick != 0 {
                        settle(flick)
                    } else if !settling,
                              max(abs(value.translation.width), abs(value.translation.height)) < 6,
                              hitRect.contains(value.startLocation) {
                        greet()
                    }
                }
            }
    }

    private func stepButton(previous: Bool, anchor: Companion, theme: CompanionTheme, language: AppLanguage) -> some View {
        Button { settle(previous ? -1 : 1) } label: {
            Image(systemName: previous ? "chevron.left" : "chevron.right")
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.accent)
                .frame(width: 44, height: 44)
                .modifier(GlassSurface(tint: theme.soft, radius: 22, openness: openness, hinge: hinge))
                .animation(CompanionTheme.transitionAnimation(reduceMotion: reduceMotion), value: anchor)
        }.buttonStyle(.plain)
            .accessibilityLabel(L10n.translate(previous ? "Previous companion" : "Next companion", language: language))
            .accessibilityValue(anchor.name)
    }

    private func commitSettlingImmediately() {
        settleTask?.cancel(); settleTask = nil
        if let pending = pendingTarget {
            var snap = Transaction(); snap.disablesAnimations = true
            withTransaction(snap) {
                selection = pending
                if pending.isAvailable(in: access.ownedProductIDs), pending != store.companion {
                    roomDrag?.markHandoff(to: pending.duoRoom, from: store.companion.duoRoom)
                    store.select(pending)
                } else {
                    roomDrag?.reset()
                }
                position = 0; horizontal = false; settling = false; pendingTarget = nil
            }
        } else {
            var snap = Transaction(); snap.disablesAnimations = true
            withTransaction(snap) {
                position = 0; horizontal = false; settling = false; pendingTarget = nil
                roomDrag?.reset()
            }
        }
    }

    private func settle(_ direction: Int) {
        if settling {
            // Allow rapid carousel stepping and back-to-back swipes without dropping input during the 280ms settle.
            commitSettlingImmediately()
        }
        cancelGreeting()
        let currentCompanions = companions
        let currentNeighbors = resolvedNeighbors(for: resolvedAnchor(in: currentCompanions), in: currentCompanions)
        let target = currentNeighbors[direction + 1]
        if direction != 0 { Haptics.carouselStep() }
        settling = true
        pendingTarget = direction != 0 ? target : nil
        if reduceMotion {
            var snap = Transaction(); snap.disablesAnimations = true
            withTransaction(snap) {
                if direction != 0 {
                    selection = target
                    if target.isAvailable(in: access.ownedProductIDs) { store.select(target) }
                }
                position = 0; horizontal = false; settling = false; pendingTarget = nil
                roomDrag?.reset()
            }
            return
        }
        withAnimation(.easeOut(duration: 0.28)) {
            position = Double(direction)
            if direction == 0 {
                roomDrag?.animateBack()
            } else {
                roomDrag?.update(position: Double(direction), currentRoom: currentNeighbors[1].duoRoom, incoming: target.duoRoom)
            }
        }
        settleTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(280)) } catch { return }
            // Rebase the carousel without motion, allowing the palette's scoped
            // animations to respond while handing off the already-faded room
            // directly to the backdrop without re-playing a crossfade.
            withTransaction(Transaction(animation: nil)) {
                if direction != 0 {
                    selection = target
                    if target.isAvailable(in: access.ownedProductIDs), target != store.companion {
                        roomDrag?.markHandoff(to: target.duoRoom, from: store.companion.duoRoom)
                        store.select(target)
                    } else {
                        var snap = Transaction(); snap.disablesAnimations = true
                        withTransaction(snap) { roomDrag?.reset() }
                    }
                } else {
                    var snap = Transaction(); snap.disablesAnimations = true
                    withTransaction(snap) { roomDrag?.reset() }
                }
                position = 0; horizontal = false; settling = false; pendingTarget = nil
            }
        }
    }

    private func cancelRotation(commitPending: Bool = false, externalSelection: Companion? = nil) {
        if touching {
            ignoreCurrentTouch = true
        }
        if commitPending, let pending = pendingTarget {
            commitSettlingImmediately()
            _ = pending
            return
        }
        settleTask?.cancel(); settleTask = nil; pendingTarget = nil
        var transaction = Transaction(); transaction.disablesAnimations = true
        withTransaction(transaction) {
            position = 0; horizontal = false; settling = false
            if let externalSelection {
                roomDrag?.carryOverOrReset(for: externalSelection.duoRoom)
            } else {
                roomDrag?.reset()
            }
        }
    }

    private func cancelGreeting() {
        greetingTask?.cancel()
        greetingTask = nil
        greeting = nil
    }

    private func greet() {
        guard store.session.status != .preparing, greeting == nil, !settling else { return }
        store.greet()
        greeting = greetingContext
        greetingTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { greeting = nil }
        }
    }
}

/// Precomputed per-slot seat and mouth geometry invariant to horizontal carousel position.
struct CompanionArtworkSlot {
    let companion: Companion
    let frame: CGRect
    let seat: CGFloat
    let sceneSize: CGSize
    let pose: CompanionPose

    var sceneMouth: CGPoint {
        let anchor = CompanionSpriteRegistration(companion, pose: pose).mouth
        return CGPoint(x: (frame.minX + anchor.x * frame.width) / sceneSize.width,
                       y: (frame.minY + anchor.y * frame.height) / sceneSize.height)
    }

    static func make(
        companions: [Companion],
        layout: CompanionArtworkLayout,
        width: CGFloat,
        height: CGFloat,
        viewport: CGSize? = nil,
        minimumY: CGFloat = 0,
        pose: (Companion) -> CompanionPose
    ) -> [CompanionArtworkSlot] {
        let safeWidth = max(1, width)
        let safeHeight = max(1, height)
        return companions.map { companion in
            let frame = layout.frame(companion: companion, width: width, height: height,
                                     viewport: viewport, minimumY: minimumY)
            return CompanionArtworkSlot(companion: companion, frame: frame,
                seat: ShelfCharacterMetrics(companion).seatY,
                sceneSize: CGSize(width: safeWidth, height: safeHeight), pose: pose(companion))
        }
    }
}

private struct HingeScopedCompanionArtwork: View {
    let hinge: HingeOpenness?
    let fallbackOpenness: Double
    let slots: [CompanionArtworkSlot]
    let position: Double
    let width: CGFloat
    let height: CGFloat
    let layout: CompanionArtworkLayout
    let reduceMotion: Bool
    let speechState: CompanionSpeechModel
    let isDark: Bool
    let animateLife: Bool

    var body: some View {
        if let hinge {
            ObservedHingeCompanionArtwork(
                hinge: hinge, slots: slots, position: position, width: width, height: height,
                layout: layout, reduceMotion: reduceMotion,
                speechState: speechState, isDark: isDark, animateLife: animateLife
            )
        } else {
            CompanionArtwork(
                slots: slots, position: position, width: width, height: height,
                layout: layout, reduceMotion: reduceMotion,
                speechState: speechState, openness: fallbackOpenness,
                isDark: isDark, animateLife: animateLife
            )
        }
    }
}

private struct ObservedHingeCompanionArtwork: View {
    @ObservedObject var hinge: HingeOpenness
    let slots: [CompanionArtworkSlot]
    let position: Double
    let width: CGFloat
    let height: CGFloat
    let layout: CompanionArtworkLayout
    let reduceMotion: Bool
    let speechState: CompanionSpeechModel
    let isDark: Bool
    let animateLife: Bool

    var body: some View {
        CompanionArtwork(
            slots: slots, position: position, width: width, height: height,
            layout: layout, reduceMotion: reduceMotion,
            speechState: speechState, openness: hinge.value,
            isDark: isDark, animateLife: animateLife
        )
    }
}

/// Every display uses the same registered four-pose sheets, speech, and carousel.
/// Layout changes only the sprite frame and the carousel's geometric anchor.
struct CompanionArtwork: View, Animatable {
    let slots: [CompanionArtworkSlot]
    var position: Double
    let width: CGFloat
    let height: CGFloat
    let layout: CompanionArtworkLayout
    let reduceMotion: Bool
    let speechState: CompanionSpeechModel
    var openness: Double = 1.0
    var isDark: Bool = false
    var animateLife: Bool = false
    var animatableData: Double { get { position } set { position = newValue } }

    @MainActor
    init(
        companions: [Companion],
        position: Double,
        width: CGFloat,
        height: CGFloat,
        layout: CompanionArtworkLayout,
        reduceMotion: Bool,
        pose: CompanionPose,
        speech: CompanionSpeech?,
        openness: Double = 1.0,
        isDark: Bool = false,
        animateLife: Bool = false
    ) {
        self.slots = CompanionArtworkSlot.make(companions: companions, layout: layout, width: width, height: height) { _ in pose }
        self.position = position
        self.width = width
        self.height = height
        self.layout = layout
        self.reduceMotion = reduceMotion
        self.speechState = CompanionSpeechModel(speech: speech)
        self.openness = openness
        self.isDark = isDark
        self.animateLife = animateLife
    }

    init(
        slots: [CompanionArtworkSlot],
        position: Double,
        width: CGFloat,
        height: CGFloat,
        layout: CompanionArtworkLayout,
        reduceMotion: Bool,
        speechState: CompanionSpeechModel,
        openness: Double = 1.0,
        isDark: Bool = false,
        animateLife: Bool = false
    ) {
        self.slots = slots
        self.position = position
        self.width = width
        self.height = height
        self.layout = layout
        self.reduceMotion = reduceMotion
        self.speechState = speechState
        self.openness = openness
        self.isDark = isDark
        self.animateLife = animateLife
    }

    var body: some View {
        let parallax = reduceMotion ? 0 : (1 - min(1, max(0, openness))) * 3.5
        let compactSpeech = width < 600 || height < 400
        let centerRoom = slots[1].companion.duoRoom
        ZStack {
            if case .seated(let hingeY) = layout {
                room(centerRoom, hingeY: hingeY, parallax: parallax)
                let incoming = slots[position < 0 ? 0 : 2].companion.duoRoom
                if abs(position) > 0.001, incoming != centerRoom {
                    room(incoming, hingeY: hingeY, parallax: parallax).opacity(min(1, abs(position)))
                }
                if animateLife {
                    RoomAtmosphereView(room: centerRoom, isDark: isDark, openness: openness)
                        .frame(width: width, height: height)
                }
            }
            // Only mount the active companion plus the single neighbor entering view.
            // The opposite side has abs(offset) > 1.001 and zero opacity throughout.
            let visibleIndices: [Int] = position > 0.001 ? [1, 2] : position < -0.001 ? [0, 1] : [1]
            ForEach(visibleIndices, id: \.self) { index in
                let slot = slots[index]
                SeatedCompanionSprite(
                    asset: slot.companion.duoSprite,
                    frameIndex: slot.pose.frameIndex,
                    seatY: slot.seat,
                    animateBreathing: index == 1 && animateLife && abs(position) < 0.001,
                    isDark: isDark
                )
                .frame(width: slot.frame.width, height: slot.frame.height)
                .position(x: slot.frame.midX, y: slot.frame.midY - parallax * 0.45)
                .frame(width: width, height: height)
                .overlay {
                    CompanionSpeechLeaf(
                        speechState: speechState,
                        companion: slot.companion,
                        pose: slot.pose.rawValue,
                        sceneMouth: slot.sceneMouth,
                        compact: compactSpeech
                    )
                }
                .modifier(CarouselMotion(offset: Double(index - 1) - position,
                    width: width, reduceMotion: reduceMotion, anchor: carouselAnchor))
            }
        }.frame(width: width, height: height)
    }

    private var carouselAnchor: UnitPoint {
        switch layout {
        case .seated(let y), .perched(let y): return UnitPoint(x: 0.5, y: y / max(1, height))
        }
    }

    private func room(_ room: DuoRoom, hingeY: CGFloat, parallax: CGFloat) -> some View {
        let painting = room.hingeFrame(width: width, hingeY: hingeY)
        let roomHeight = painting.height
        return Image(room.asset).resizable().interpolation(.high)
            .frame(width: roomHeight * 1.5, height: roomHeight)
            .modifier(EveningSceneGrade(isDark: isDark, openness: openness))
            .mask {
                LinearGradient(stops: [.init(color: .black, location: 0),
                    .init(color: .black, location: 0.94), .init(color: .clear, location: 1)],
                    startPoint: .top, endPoint: .bottom)
            }
            .position(x: painting.midX, y: painting.midY + parallax * 0.55)
            .frame(width: width, height: height)
            .allowsHitTesting(false)
    }
}

/// Leaf subscriber for caption updates so speech changes never invalidate the room or carousel.
private struct CompanionSpeechLeaf: View {
    @ObservedObject var speechState: CompanionSpeechModel
    let companion: Companion
    let pose: String
    let sceneMouth: CGPoint
    let compact: Bool

    var body: some View {
        let activeSpeech = speechState.speech?.speaker == companion ? speechState.speech : nil
        AvatarSpeechOverlay(
            speech: activeSpeech,
            companion: companion,
            pose: pose,
            sceneMouth: sceneMouth,
            compact: compact
        )
    }
}

private struct CompanionAccessibilityModifier: ViewModifier {
    let anchor: Companion
    let pose: CompanionPose
    @ObservedObject var speechState: CompanionSpeechModel

    func body(content: Content) -> some View {
        let language = L10n.language
        let poseLabel = L10n.translate(pose.rawValue.capitalized, language: language)
        let speech = speechState.speech
        content
            .accessibilityLabel(L10n.translate("%@, %@", language: language, anchor.name, poseLabel))
            .accessibilityValue(speech?.speaker == anchor ? speech?.text ?? "" : "")
    }
}

/// Seat-anchored subtle breathing life (1.00 -> 1.012) locked to `seatY` so
/// feet/paws stay mathematically planted on the painted ledge. Uses a single
/// GPU-driven repeating animation instead of per-frame SwiftUI body rebuilds.
private struct SeatedCompanionSprite: View {
    let asset: String
    let frameIndex: Int
    let seatY: CGFloat
    let animateBreathing: Bool
    let isDark: Bool
    @State private var breathing = false

    var body: some View {
        let sprite = SpriteSheetFrame(asset: asset, frame: frameIndex, interpolation: .medium)
        Group {
            if isDark {
                sprite.brightness(-0.06)
            } else {
                sprite
            }
        }
        .scaleEffect(
            x: (animateBreathing && breathing) ? 0.996 : 1.0,
            y: (animateBreathing && breathing) ? 1.012 : 1.0,
            anchor: UnitPoint(x: 0.5, y: seatY)
        )
        .onAppear { updateBreathing(animateBreathing) }
        .onChange(of: animateBreathing) { _, active in updateBreathing(active) }
        .onDisappear { breathing = false }
    }

    private func updateBreathing(_ active: Bool) {
        if active {
            breathing = false
            withAnimation(.easeInOut(duration: 2.1).repeatForever(autoreverses: true)) {
                breathing = true
            }
        } else {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { breathing = false }
        }
    }
}

/// Rendering slices four registered frames; the generated source stays intact.
private struct SpriteSheetFrame: View {
    let asset: String
    let frame: Int
    var interpolation: Image.Interpolation = .medium
    var body: some View {
        GeometryReader { proxy in
            Image(asset).resizable().interpolation(interpolation)
                .frame(width: proxy.size.width * 2, height: proxy.size.height * 2)
                .offset(x: -CGFloat(frame % 2) * proxy.size.width, y: -CGFloat(frame / 2) * proxy.size.height)
                .animation(nil, value: frame)
        }.clipped()
    }
}

/// Both layouts use the web carousel's orbit, turn, depth and visibility curve.
private struct CarouselMotion: ViewModifier {
    let offset: Double
    let width: CGFloat
    let reduceMotion: Bool
    var anchor: UnitPoint = .center

    func body(content: Content) -> some View {
        let frame = CarouselFrame(offset: offset)
        content
            .scaleEffect(reduceMotion ? 1 : frame.scale, anchor: anchor)
            .rotation3DEffect(.degrees(reduceMotion ? 0 : frame.yaw), axis: (x: 0, y: 1, z: 0),
                              anchor: anchor, perspective: 0.6)
            .offset(x: reduceMotion ? 0 : frame.x * width)
            .opacity(reduceMotion ? max(0, 1 - abs(offset)) : frame.opacity)
            .zIndex(frame.depth)
    }
}

private struct HingeScopedShelfCarouselBackdrop: View {
    let hinge: HingeOpenness?
    let fallbackOpenness: Double
    let companions: [Companion]
    let position: Double
    let width: CGFloat
    let height: CGFloat
    let ledgeY: CGFloat
    let isDark: Bool

    var body: some View {
        if let hinge {
            ObservedHingeShelfCarouselBackdrop(
                hinge: hinge, companions: companions, position: position,
                width: width, height: height, ledgeY: ledgeY, isDark: isDark
            )
        } else {
            ShelfCarouselBackdrop(
                companions: companions, position: position, width: width, height: height,
                ledgeY: ledgeY, isDark: isDark, openness: fallbackOpenness
            )
        }
    }
}

private struct ObservedHingeShelfCarouselBackdrop: View {
    @ObservedObject var hinge: HingeOpenness
    let companions: [Companion]
    let position: Double
    let width: CGFloat
    let height: CGFloat
    let ledgeY: CGFloat
    let isDark: Bool

    var body: some View {
        ShelfCarouselBackdrop(
            companions: companions, position: position, width: width, height: height,
            ledgeY: ledgeY, isDark: isDark, openness: hinge.value
        )
    }
}

private struct ShelfCarouselBackdrop: View, Animatable {
    let companions: [Companion]
    var position: Double
    let width: CGFloat
    let height: CGFloat
    let ledgeY: CGFloat
    var isDark: Bool = false
    var openness: Double = 1.0
    var animatableData: Double { get { position } set { position = newValue } }
    var body: some View {
        ZStack {
            backdrop(companions[1])
            let incoming = companions[position < 0 ? 0 : 2]
            if abs(position) > 0.001, incoming.duoRoom != companions[1].duoRoom {
                backdrop(incoming).opacity(min(1, abs(position)))
            }
        }.frame(width: width, height: height)
    }
    private func backdrop(_ companion: Companion) -> some View {
        DeviceRoomBackdrop(room: companion.duoRoom,
            format: DeviceRoomFormat.resolve(size: CGSize(width: width, height: height), isPad: false),
            size: CGSize(width: width, height: height), ledgeY: ledgeY, characterX: width / 2,
            isDark: isDark, openness: openness)
    }
}

/// Storefronts and settings preview the same seated expressions as the live scene.
/// The painted shelf and every sprite share one seat coordinate, even in thumbnails.
struct CompanionShelfPreview: View {
    let companions: [Companion]
    var pose: CompanionPose = .idle
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let ledgeY = size.height * 0.70
            let columnWidth = size.width / CGFloat(max(1, companions.count))
            ZStack(alignment: .topLeading) {
                if let first = companions.first {
                    DeviceRoomBackdrop(room: first.duoRoom,
                        format: DeviceRoomFormat.resolve(size: size, isPad: false),
                        size: size, ledgeY: ledgeY, characterX: size.width / 2,
                        isDark: colorScheme == .dark, showsAtmosphere: false)
                }
                ForEach(Array(companions.enumerated()), id: \.element.id) { index, companion in
                    let frame = DeviceRoomSprite.perchedFrame(companion: companion,
                        width: columnWidth, height: size.height, ledgeY: ledgeY,
                        horizontalInset: min(12, columnWidth * 0.08), topInset: 6, bottomInset: 4)
                    SpriteSheetFrame(asset: companion.duoSprite, frame: pose.frameIndex, interpolation: .high)
                        .brightness(colorScheme == .dark ? -0.05 : 0)
                        .frame(width: frame.width, height: frame.height)
                        .position(x: CGFloat(index) * columnWidth + frame.midX, y: frame.midY)
                }
            }.frame(width: size.width, height: size.height)
        }.clipped()
    }
}

/// Clips horizontally to the stage while letting vertically calibrated characters
/// breathe above and below their nominal stage band without clipping at the edges.
private struct CompanionStageBounds: Shape {
    let verticalOverflow: CGFloat
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.minY - verticalOverflow,
                    width: rect.width, height: rect.height + verticalOverflow * 2))
    }
}
