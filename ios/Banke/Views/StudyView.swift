import SwiftUI
import StoreKit

struct StudyView: View {
    #if DEBUG
    var previewTabletop = ProcessInfo.processInfo.arguments.contains("-preview-tabletop")
    #else
    private let previewTabletop = false
    #endif
    @EnvironmentObject private var store: StudyStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var headerTextSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.requestReview) private var requestReview
    // Non-subscribing reference ownership: only backdrop and hinge-aware leaves observe these.
    @State private var roomDrag = RoomDragTransition()
    @State private var hinge = HingeOpenness()
    @State private var settingsPresented = false
    @State private var companionsPresented = false
    @State private var tabletopHeaderHeight: CGFloat = 56
    @State private var deviceHeaderHeight: CGFloat = 72
    @ScaledMetric(relativeTo: .subheadline) private var deviceNameHeight: CGFloat = 44

    private var theme: CompanionTheme { CompanionTheme(store.companion, colorScheme: colorScheme) }
    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                Group {
                    if usesDuoCanvas(proxy) || previewTabletop {
                        adaptiveCanvas(proxy)
                    } else {
                        deviceCanvas(proxy)
                    }
                }
                .background {
                    ZStack {
                        Palette.paper
                        Image("paper-texture").resizable(resizingMode: .tile)
                            .blendMode(.luminosity).opacity(isDark ? 0.06 : 0.16)
                        theme.soft.opacity(isDark ? 0.30 : 0.25)
                    }
                    .animation(CompanionTheme.transitionAnimation(reduceMotion: reduceMotion), value: store.companion)
                    .accessibilityHidden(true)
                    .ignoresSafeArea()
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $settingsPresented) {
                SettingsView()
                    .tint(theme.accent)
                    .preferredColorScheme(store.state.settings.appearanceMode.preferredColorScheme)
            }
            .sheet(isPresented: $companionsPresented) {
                CompanionShopView()
                    .tint(theme.accent)
                    .preferredColorScheme(store.state.settings.appearanceMode.preferredColorScheme)
            }
            .modifier(HingeLight(hinge: hinge, reduceMotion: reduceMotion))
            .background(Palette.paper.ignoresSafeArea())
        }
        .preferredColorScheme(store.state.settings.appearanceMode.preferredColorScheme)
        .environment(\.openTimerSettings, { settingsPresented = true })
        .task(id: store.reviewPromptNonce) {
            guard store.reviewPromptNonce > 0 else { return }
            try? await Task.sleep(for: .seconds(1.8))
            guard !Task.isCancelled,
                  store.session.status == .complete,
                  store.session.phase == .focus,
                  !settingsPresented,
                  !companionsPresented else { return }
            store.markReviewPromptRequested()
            requestReview()
        }
    }

    /// Phone and iPad rooms are composed for their actual window shape. Their
    /// seat landmark and the live sprite share the same full-screen coordinates.
    private func deviceCanvas(_ proxy: GeometryProxy) -> some View {
        let safe = proxy.safeAreaInsets
        let size = CGSize(width: proxy.size.width + safe.leading + safe.trailing,
                          height: proxy.size.height + safe.top + safe.bottom)
        let format = DeviceRoomFormat.resolve(size: size, isPad: UIDevice.current.userInterfaceIdiom == .pad)
        let landscape = format.isLandscape
        let compactPhone = !landscape && size.height < 720
        let top = safe.top + deviceHeaderHeight + (compactPhone ? 6 : 12)
        let bottom = size.height - safe.bottom - (compactPhone ? 8 : 12)
        let floorY = max(top + 96, size.height * (landscape ? 0.77 : compactPhone ? 0.44 : 0.54))
        let ledgeY = max(top + 68, size.height * (landscape ? 0.65 : compactPhone ? 0.37 : 0.46))
        let feetY = floorY + min(20, size.height * 0.025)
        let showName = UIDevice.current.userInterfaceIdiom == .pad
        let selectorSpace: CGFloat = showName ? deviceNameHeight + 24 : 24
        let sceneHeight = max(144, feetY - top + selectorSpace + (compactPhone ? 4 : 12))
        return ZStack(alignment: .topLeading) {
            CrossfadingDeviceRoomBackdrop(
                room: store.companion.duoRoom,
                drag: roomDrag,
                hinge: hinge,
                format: format,
                size: size,
                ledgeY: ledgeY,
                characterX: landscape ? safe.leading + (size.width - safe.leading - safe.trailing) * 0.23 : size.width / 2,
                isDark: isDark,
                reduceMotion: reduceMotion
            )
            if landscape {
                let contentWidth = max(0, size.width - safe.leading - safe.trailing)
                let characterWidth = contentWidth * 0.46
                let availableHeight = max(120, bottom - top)
                HStack(spacing: 0) {
                    CompanionScene(access: store.companionAccess, compact: true, hinge: hinge, sceneHeight: availableHeight,
                        showsSelector: false, showsBackdrop: false, roomLedgeY: ledgeY - top,
                        viewportSize: size, roomDrag: roomDrag)
                        .frame(width: characterWidth, height: availableHeight)
                    ScrollView {
                        TimerPanel(compact: true,
                            clockHeight: min(160, max(70, (contentWidth - characterWidth - 82) * 96 / 304)),
                            dense: size.height < 600, hinge: hinge)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(14)
                            .frame(maxWidth: .infinity, minHeight: availableHeight)
                    }
                    .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
                }
                .frame(width: contentWidth, height: availableHeight)
                .offset(x: safe.leading, y: top)
            } else {
                // Keep the seat attached to its painted ledge while the timer scrolls.
                VStack(spacing: compactPhone ? 6 : 8) {
                    CompanionScene(access: store.companionAccess, hinge: hinge, sceneHeight: sceneHeight,
                        showsName: showName, showsBackdrop: false, roomLedgeY: ledgeY - top,
                        viewportSize: size, roomDrag: roomDrag)
                        .frame(maxWidth: 760).frame(height: sceneHeight)
                    ScrollView {
                        TimerPanel(compact: size.width < 740,
                            clockHeight: compactPhone ? 74 : (size.width < 600 ? 96 : 156),
                            dense: compactPhone, hinge: hinge)
                            .padding(.horizontal, 16).frame(maxWidth: 720)
                            .padding(.bottom, compactPhone ? 10 : 16)
                            .frame(maxWidth: .infinity)
                    }
                    .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
                }
                .frame(width: proxy.size.width, height: max(0, bottom - top), alignment: .top)
                .offset(x: safe.leading, y: top)
            }

            headerContent()
                .padding(.horizontal, 14).padding(.top, 6).padding(.bottom, 8)
                .frame(width: proxy.size.width)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    if abs(deviceHeaderHeight - height) > 0.5 { deviceHeaderHeight = height }
                }
                .offset(x: safe.leading, y: safe.top)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
        .offset(x: -safe.leading, y: -safe.top)
    }

    private func usesDuoCanvas(_ proxy: GeometryProxy) -> Bool {
        if #available(iOS 27.1, *) {
            return !proxy.reservedRegions(kind: .division, options: .includeInactive).isEmpty
                || proxy.safeAreaInsets.trailing >= 80 || proxy.safeAreaInsets.leading >= 80
                || proxy.reservedRegions(kind: .occlusion).contains {
                    $0.frame.midX > proxy.size.width * 0.6 && $0.frame.width >= 80 && $0.frame.height >= 80
                }
        }
        return false
    }

    /// One full-screen coordinate space for every Duo posture. The old routes
    /// mixed a safe-area-sized canvas, a top-only offset and a separate header
    /// inset, which broke whenever the status rail moved to the right edge.
    private func adaptiveCanvas(_ proxy: GeometryProxy) -> some View {
        let safe = proxy.safeAreaInsets
        let size = CGSize(width: proxy.size.width + safe.leading + safe.trailing,
                          height: proxy.size.height + safe.top + safe.bottom)
        return GeometryReader { canvas in
            let division = canvasDivision(canvas)
            let occlusions = canvasOcclusions(canvas)
            let placement = TabletopHeaderLayout(width: size.width, topInset: safe.top,
                headerHeight: tabletopHeaderHeight, occlusions: occlusions, division: division,
                allowsInline: !headerTextSize.isAccessibilitySize)
            let controlsBottom = occlusions.filter { $0.minY >= -1 && $0.maxY <= 210 }.map(\.maxY).max() ?? safe.top
            let contentTop = max(placement.frame.maxY + 12, controlsBottom)
            let contentBottom = size.height - safe.bottom - 12
            let artworkTop = max(0, placement.frame.maxY + 12 - contentTop)
            ZStack(alignment: .topLeading) {
                if let division, division.width > division.height {
                    tabletop(size: size, division: division, bottomInset: safe.bottom,
                             minimumArtworkY: placement.frame.maxY + 8)
                } else if size.width > size.height * 1.1 {
                    sideBySide(size: size, division: division, top: contentTop, bottom: contentBottom, artworkTop: artworkTop)
                } else {
                    singleColumn(size: size, top: contentTop, bottom: contentBottom, artworkTop: artworkTop)
                }
                if let division {
                    HingeCreaseShadow(division: division, hinge: hinge, isDark: isDark)
                }
                headerContent(compactHeight: headerTextSize.isAccessibilitySize ? nil : placement.frame.height)
                    .frame(width: placement.frame.width)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                        if abs(tabletopHeaderHeight - height) > 0.5 { tabletopHeaderHeight = height }
                    }
                    .offset(x: placement.frame.minX, y: placement.frame.minY)
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .clipped()
        }
        .frame(width: size.width, height: size.height)
        .offset(x: -safe.leading, y: -safe.top)
    }

    private func canvasDivision(_ proxy: GeometryProxy) -> CGRect? {
        if previewTabletop {
            return CGRect(x: 0, y: proxy.size.height * 0.46, width: proxy.size.width, height: 16)
        }
        // Keep the same room, seated artwork and panel split when the hinge
        // opens flat; its inactive division still describes the physical fold.
        if #available(iOS 27.1, *) {
            return proxy.reservedRegions(kind: .division, options: .includeInactive).first?.frame
        }
        return nil
    }

    private func canvasOcclusions(_ proxy: GeometryProxy) -> [CGRect] {
        if #available(iOS 27.1, *) { return proxy.reservedRegions(kind: .occlusion).map(\.frame) }
        return []
    }

    private func tabletop(size: CGSize, division: CGRect, bottomInset: CGFloat, minimumArtworkY: CGFloat) -> some View {
        let layout = TabletopSceneLayout(size: CGSize(width: size.width, height: size.height - bottomInset),
                                        division: division)
        return ZStack(alignment: .top) {
            CompanionScene(access: store.companionAccess, compact: true, hinge: hinge,
                sceneHeight: layout.sceneHeight, tabletopHingeY: layout.hingeY,
                viewportSize: size, minimumArtworkY: minimumArtworkY)
            ScrollView {
                TimerPanel(compact: true, clockHeight: layout.clockHeight(width: size.width), hinge: hinge)
                    .frame(maxWidth: 900)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .top)
                    .padding(.horizontal, 20).padding(.vertical, 12)
            }
            .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
            .frame(height: layout.timerHeight)
            .padding(.top, layout.timerTop)
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .clipped()
    }

    private func sideBySide(size: CGSize, division: CGRect?, top: CGFloat, bottom: CGFloat, artworkTop: CGFloat) -> some View {
        let split = division ?? CGRect(x: size.width * 0.43, y: 0, width: 8, height: size.height)
        let height = max(0, bottom - top)
        let timerWidth = max(0, size.width - split.maxX)
        let ledgeY = height * 0.65
        return HStack(spacing: 0) {
            CompanionScene(access: store.companionAccess, compact: true, hinge: hinge, sceneHeight: height,
                           showsSelector: false, showsBackdrop: false, roomLedgeY: ledgeY,
                           viewportSize: size, minimumArtworkY: artworkTop, roomDrag: roomDrag)
                .frame(width: max(0, split.minX), height: height)
            Color.clear.frame(width: max(0, split.width), height: height)
            ScrollView {
                TimerPanel(compact: true, clockHeight: min(180, max(76, (timerWidth - 82) * 96 / 304)),
                           dense: true, hinge: hinge)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14)
                    .frame(maxWidth: .infinity, minHeight: height)
            }
            .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
            .frame(width: timerWidth, height: height)
        }
        .frame(width: size.width, height: height, alignment: .top)
        .offset(y: top)
        .background(alignment: .topLeading) {
            CrossfadingDeviceRoomBackdrop(
                room: store.companion.duoRoom,
                drag: roomDrag,
                hinge: hinge,
                format: DeviceRoomFormat.resolve(size: size, isPad: false),
                size: size,
                ledgeY: top + ledgeY,
                characterX: split.minX / 2,
                isDark: isDark,
                reduceMotion: reduceMotion
            )
        }
    }

    private func singleColumn(size: CGSize, top: CGFloat, bottom: CGFloat, artworkTop: CGFloat) -> some View {
        let height = max(0, bottom - top)
        let dense = size.width < 600
        let clockHeight = min(dense ? 112.0 : 160.0, max(76, (size.width - 110) * 96 / 304))
        let companionHeight = ShelfSceneLayout.duoPortraitHeight(size: size, availableHeight: height)
        let ledgeY = companionHeight * 0.70
        return VStack(spacing: 8) {
            CompanionScene(access: store.companionAccess, compact: true, hinge: hinge, sceneHeight: companionHeight,
                showsSelector: false, showsBackdrop: false, roomLedgeY: ledgeY,
                viewportSize: size, minimumArtworkY: artworkTop, roomDrag: roomDrag)
                .frame(maxWidth: 760).frame(height: companionHeight)
            ScrollView {
                TimerPanel(compact: true, clockHeight: clockHeight, dense: dense, hinge: hinge)
                    .frame(maxWidth: 700).padding(.horizontal, 16)
                    .frame(maxWidth: .infinity).padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize).scrollIndicators(.hidden)
        }
        .frame(width: size.width, height: height, alignment: .top)
        .offset(y: top)
        .background(alignment: .topLeading) {
            CrossfadingDeviceRoomBackdrop(
                room: store.companion.duoRoom,
                drag: roomDrag,
                hinge: hinge,
                format: DeviceRoomFormat.resolve(size: size, isPad: false),
                size: size,
                ledgeY: top + ledgeY,
                characterX: size.width / 2,
                isDark: isDark,
                reduceMotion: reduceMotion
            )
        }
    }

    private func headerContent(compactHeight: CGFloat? = nil) -> some View {
        HStack(spacing: 8) {
            Button {
                Haptics.keyTap()
                companionsPresented = true
            } label: {
                HStack(spacing: 8) {
                    Image("brand-hourglass").resizable().scaledToFit()
                        .frame(width: compactHeight == nil ? 34 : 28, height: compactHeight == nil ? 38 : 32)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: compactHeight == nil ? 4 : 1) {
                        Text("app.name")
                            .font(compactHeight == nil ? .system(.title2, weight: .semibold) : .system(size: 20, weight: .semibold))
                            .lineLimit(compactHeight == nil ? 2 : 1).minimumScaleFactor(0.8)
                            .foregroundStyle(Palette.subduedInk)
                            .accessibilityIdentifier("app-title")
                        HStack(spacing: 3) {
                            Text(store.companion.name)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                                .foregroundStyle(Palette.secondaryInk)
                                .accessibilityIdentifier("active-companion-name")
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(Palette.secondaryInk.opacity(0.75))
                                .accessibilityHidden(true)
                        }
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(L10n.text("Choose companion"))

            Spacer(minLength: 4)
            headerButton(store.state.settings.soundEnabled ? "speaker.wave.2" : "speaker.slash",
                         label: L10n.text(store.state.settings.soundEnabled ? "Mute sounds" : "Enable sounds")) {
                Haptics.keyTap()
                var settings = store.state.settings
                settings.soundEnabled.toggle()
                store.updateSettings(settings)
            }
            headerButton("gearshape", label: L10n.text("Timer settings")) {
                Haptics.keyTap()
                settingsPresented = true
            }
        }
        .padding(.leading, 12).padding(.trailing, 6).padding(.vertical, compactHeight == nil ? 6 : 0)
        .frame(height: compactHeight)
        .modifier(GlassSurface(tint: theme.soft, radius: 22, native: true, hinge: hinge))
        .animation(CompanionTheme.transitionAnimation(reduceMotion: reduceMotion), value: store.companion)
    }

    private func headerButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 17))
                .frame(width: 44, height: 44)
                .foregroundStyle(theme.accent)
                .background((isDark ? Color.white.opacity(0.10) : Color.white.opacity(0.22)), in: Circle())
                .overlay(Circle().strokeBorder(isDark ? Color.white.opacity(0.22) : Color.white.opacity(0.7)))
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
}

private struct HingeLight: ViewModifier {
    let hinge: HingeOpenness
    var reduceMotion: Bool
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.onHingeChange(isEnabled: !reduceMotion) { _, context in
                let target = context.hinge.map { min(1, max(0, $0.angle.degrees / 180)) } ?? 1
                guard target != hinge.value else { return }
                withAnimation(.interactiveSpring(response: 0.28, dampingFraction: 0.86)) {
                    hinge.value = target
                }
            }
        } else { content }
    }
}

/// Observes `RoomDragTransition` and `HingeOpenness` independently so live
/// horizontal drag crossfades and hinge changes only update the room layer and
/// never re-evaluate the header or timer panel.
private struct CrossfadingDeviceRoomBackdrop: View {
    let room: DuoRoom
    @ObservedObject var drag: RoomDragTransition
    @ObservedObject var hinge: HingeOpenness
    let format: DeviceRoomFormat
    let size: CGSize
    let ledgeY: CGFloat
    let characterX: CGFloat
    let isDark: Bool
    let reduceMotion: Bool

    private struct FadingRoomLayer: Identifiable {
        let id = UUID()
        let room: DuoRoom
        var opacity: Double
        var didStartFade = false
        var settledAt: Date?
    }

    @State private var baseRoom: DuoRoom
    @State private var layers: [FadingRoomLayer] = []
    @State private var fadeGeneration = 0
    @State private var fadeTask: Task<Void, Never>?

    init(
        room: DuoRoom,
        drag: RoomDragTransition,
        hinge: HingeOpenness,
        format: DeviceRoomFormat,
        size: CGSize,
        ledgeY: CGFloat,
        characterX: CGFloat,
        isDark: Bool,
        reduceMotion: Bool
    ) {
        self.room = room
        self.drag = drag
        self.hinge = hinge
        self.format = format
        self.size = size
        self.ledgeY = ledgeY
        self.characterX = characterX
        self.isDark = isDark
        self.reduceMotion = reduceMotion
        self._baseRoom = State(initialValue: room)
    }

    var body: some View {
        ZStack {
            DeviceRoomBackdrop(room: baseRoom, format: format, size: size, ledgeY: ledgeY,
                               characterX: characterX, isDark: isDark, openness: hinge.value)
            ForEach(layers) { layer in
                DeviceRoomBackdrop(room: layer.room, format: format, size: size, ledgeY: ledgeY,
                                   characterX: characterX, isDark: isDark, openness: hinge.value,
                                   showsAtmosphere: false)
                    .opacity(layer.opacity)
            }
            if let incoming = drag.incomingRoom, incoming != baseRoom || !layers.isEmpty {
                DeviceRoomBackdrop(room: incoming, format: format, size: size, ledgeY: ledgeY,
                                   characterX: characterX, isDark: isDark, openness: hinge.value,
                                   showsAtmosphere: false)
                    .id(incoming)
                    .opacity(drag.progress)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            fadeGeneration += 1
            fadeTask?.cancel(); fadeTask = nil
            var snap = Transaction(); snap.disablesAnimations = true
            withTransaction(snap) {
                _ = drag.consumeHandoff(for: room)
                _ = drag.consumeCarryOver(for: room)
                if baseRoom != room || !layers.isEmpty {
                    baseRoom = room
                    layers.removeAll()
                }
            }
        }
        .onChange(of: room) { _, newRoom in
            handleRoomChange(to: newRoom)
        }
        .onDisappear {
            fadeGeneration += 1
            fadeTask?.cancel(); fadeTask = nil
        }
    }

    private func pruneObscuredLayers(at now: Date = Date()) {
        // Any layer whose fade-in to full opacity has already completed completely
        // obscures baseRoom and every layer beneath it; promote it to baseRoom so
        // sustained rapid switching stays bounded without popping visible layers.
        if let opaqueIndex = layers.lastIndex(where: { layer in
            guard let settledAt = layer.settledAt else { return false }
            return layer.opacity >= 0.999 && settledAt <= now
        }) {
            baseRoom = layers[opaqueIndex].room
            layers.removeFirst(opaqueIndex + 1)
        }
        // Drop layers that never began animating (still at 0 opacity) or whose
        // fade-out to 0 has already finished.
        layers.removeAll { layer in
            guard layer.opacity <= 0.001 else { return false }
            if !layer.didStartFade { return true }
            if let settledAt = layer.settledAt, settledAt <= now { return true }
            return false
        }
    }

    private func handleRoomChange(to newRoom: DuoRoom) {
        fadeGeneration += 1
        let generation = fadeGeneration
        fadeTask?.cancel(); fadeTask = nil
        var snap = Transaction(); snap.disablesAnimations = true
        withTransaction(snap) {
            pruneObscuredLayers()
        }
        if drag.handedOffRoom == newRoom {
            withTransaction(snap) {
                _ = drag.consumeHandoff(for: newRoom)
                baseRoom = newRoom
                layers.removeAll()
            }
            return
        }
        if let carriedProgress = drag.consumeCarryOver(for: newRoom) {
            if reduceMotion || carriedProgress >= 0.99 {
                withTransaction(snap) {
                    baseRoom = newRoom
                    layers.removeAll()
                }
                return
            }
            let remainingDuration = max(0.08, 0.45 * (1 - carriedProgress))
            let targetID: UUID
            if let lastIndex = layers.indices.last, layers[lastIndex].room == newRoom {
                targetID = layers[lastIndex].id
                withTransaction(snap) {
                    layers[lastIndex].opacity = max(layers[lastIndex].opacity, carriedProgress)
                    layers[lastIndex].didStartFade = true
                    layers[lastIndex].settledAt = nil
                }
            } else {
                let layer = FadingRoomLayer(room: newRoom, opacity: carriedProgress, didStartFade: carriedProgress > 0.001, settledAt: nil)
                targetID = layer.id
                withTransaction(snap) {
                    layers.append(layer)
                }
            }
            startProgrammaticFade(to: newRoom, layerID: targetID, generation: generation, duration: remainingDuration, needsInitialCommit: true)
            return
        }
        if reduceMotion || (baseRoom == newRoom && layers.isEmpty) {
            withTransaction(snap) {
                baseRoom = newRoom
                layers.removeAll()
            }
            return
        }
        // Reversing back to the base room while intermediate layers are mid-fade:
        // smoothly fade the active overlay layers down to 0 without popping.
        if baseRoom == newRoom {
            let fadeOutDone = Date().addingTimeInterval(0.45)
            withAnimation(CompanionTheme.transitionAnimation(reduceMotion: false)) {
                for index in layers.indices where layers[index].opacity > 0.001 {
                    layers[index].opacity = 0
                    layers[index].settledAt = fadeOutDone
                }
            }
            fadeTask = Task { @MainActor in
                do { try await Task.sleep(for: .milliseconds(460)) } catch { return }
                guard !Task.isCancelled, fadeGeneration == generation else { return }
                var finish = Transaction(); finish.disablesAnimations = true
                withTransaction(finish) {
                    layers.removeAll()
                }
                fadeTask = nil
            }
            return
        }
        // Re-selecting the current top layer (e.g. A -> B -> A -> B mid-fade):
        // reverse its in-flight opacity animation straight to 1.0 without snapping to 0.
        if let lastIndex = layers.indices.last, layers[lastIndex].room == newRoom {
            let targetID = layers[lastIndex].id
            startProgrammaticFade(to: newRoom, layerID: targetID, generation: generation, duration: 0.45, needsInitialCommit: false)
            return
        }
        // Switching to a third room mid-fade (A -> B -> C -> D -> E): retain all
        // still-animating layers beneath the incoming layer; completed layers above
        // were already promoted to baseRoom by pruneObscuredLayers().
        let layer = FadingRoomLayer(room: newRoom, opacity: 0, didStartFade: false, settledAt: nil)
        withTransaction(snap) {
            layers.append(layer)
        }
        startProgrammaticFade(to: newRoom, layerID: layer.id, generation: generation, duration: 0.45, needsInitialCommit: true)
    }

    private func startProgrammaticFade(
        to newRoom: DuoRoom,
        layerID: UUID,
        generation: Int,
        duration: TimeInterval,
        needsInitialCommit: Bool
    ) {
        fadeTask = Task { @MainActor in
            if needsInitialCommit {
                // Allow SwiftUI to commit the initial opacity frame before animating to 1.0.
                do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
            }
            guard !Task.isCancelled, fadeGeneration == generation else { return }
            withAnimation(.easeInOut(duration: duration)) {
                if let index = layers.firstIndex(where: { $0.id == layerID }) {
                    layers[index].opacity = 1
                    layers[index].didStartFade = true
                    layers[index].settledAt = Date().addingTimeInterval(duration)
                }
            }
            do { try await Task.sleep(for: .milliseconds(Int(ceil(duration * 1000)) + 20)) } catch { return }
            guard !Task.isCancelled, fadeGeneration == generation else { return }
            var finish = Transaction(); finish.disablesAnimations = true
            withTransaction(finish) {
                baseRoom = newRoom
                layers.removeAll()
            }
            fadeTask = nil
        }
    }
}

struct TimerPanel: View {
    @EnvironmentObject private var store: StudyStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openTimerSettings) private var openTimerSettings
    @Environment(\.colorScheme) private var colorScheme
    private var theme: CompanionTheme { CompanionTheme(store.companion, colorScheme: colorScheme) }
    var compact = false
    var clockHeight: CGFloat = 96
    var dense = false
    var hinge: HingeOpenness? = nil

    private var phaseHeading: String {
        if store.session.status == .complete {
            return L10n.text(store.session.phase == .focus ? "Focus complete" : "Break complete").uppercased()
        }
        return store.session.phase.title.uppercased()
    }

    private var showsResetControl: Bool {
        !(store.session.status == .ready && store.session.phase == .focus)
    }

    private var buttonTitle: String {
        switch store.session.status {
        case .ready: L10n.text(store.session.phase == .focus ? "Start focusing" : "Start break")
        case .running, .preparing: L10n.text("Pause")
        case .paused, .preparationPaused: L10n.text("Keep going")
        case .complete: L10n.text(store.state.nextPhase == .focus ? "Start next focus" : store.state.nextPhase == .shortBreak ? "Start short break" : "Start long break")
        }
    }

    var body: some View {
        VStack(spacing: dense ? 10 : 14) {
            HStack {
                Text(phaseHeading)
                    .font(.system(.caption2, weight: .semibold)).tracking(1.8)
                    .lineLimit(1).minimumScaleFactor(0.6)
                Spacer()
                HStack(spacing: 6) {
                    ForEach(0..<4, id: \.self) { index in
                        Circle().fill(index < store.state.completedInCycle ? theme.accent : theme.accent.opacity(0.2))
                            .frame(width: 5, height: 5)
                    }
                }.accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.text("%lld of 4 focus sessions complete", store.state.completedInCycle))
            }.foregroundStyle(theme.accent)

            TimerClockReadout(clock: store.clock, theme: theme, clockHeight: clockHeight, openSettings: openTimerSettings)

            let actions = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
            actions {
                Button { store.primaryAction() } label: {
                    HStack(spacing: dense ? 6 : 10) {
                        Image(systemName: [SessionStatus.running, .preparing].contains(store.session.status) ? "pause.fill" : "play.fill")
                            .frame(width: 18, height: 18)
                            .accessibilityHidden(true)
                        Text(buttonTitle)
                            .font(.system(dense ? .caption : .subheadline, weight: .semibold))
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                            .minimumScaleFactor(dynamicTypeSize.isAccessibilitySize ? 1 : 0.8)
                    }
                    .padding(.horizontal, 8)
                }
                .buttonStyle(GlassKey(theme: theme, engaged: [SessionStatus.running, .preparing].contains(store.session.status)))
                .keyboardShortcut(.space, modifiers: [])
                .accessibilityIdentifier("timer-primary")

                if showsResetControl {
                    SlideToReset(theme: theme, compact: dense) { store.reset() }
                }
            }

            if store.session.phase != .focus {
                Button("Back to focus") { store.skipBreak() }
                    .font(.caption).foregroundStyle(theme.accent).frame(minHeight: 32)
            }
            if let message = store.notificationMessage ?? store.storageMessage {
                Text(L10n.text(message)).font(.footnote).foregroundStyle(Palette.clay).multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, dense ? 16 : compact ? 20 : 28).padding(.top, dense ? 14 : 24).padding(.bottom, 8)
        .foregroundStyle(Palette.ink)
        .modifier(GlassSurface(tint: theme.soft, radius: 28, native: true, hinge: hinge))
        .animation(CompanionTheme.transitionAnimation(reduceMotion: reduceMotion), value: store.companion)
    }
}

/// Isolated 1-Hz subscriber so countdown ticks only redraw the flip clock and
/// progress bar instead of invalidating the full room and companion hierarchy.
private struct TimerClockReadout: View {
    @ObservedObject var clock: TimerClockModel
    let theme: CompanionTheme
    let clockHeight: CGFloat
    let openSettings: () -> Void

    var body: some View {
        let language = L10n.language
        VStack(spacing: 10) {
            Button(action: openSettings) {
                FlipClock(seconds: clock.remainingSeconds, theme: theme,
                          maximumHeight: clockHeight, isRunning: clock.isRunning,
                          allowCompletionFlip: clock.completedFromRunning)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L10n.translate("Remaining: %lld:%02lld", language: language, clock.remainingSeconds / 60, clock.remainingSeconds % 60))
            .accessibilityHint("Timer settings")
            .accessibilityIdentifier("timer-settings-board")
            ProgressView(value: clock.progress).tint(theme.accent)
                .accessibilityLabel("Session progress")
        }
    }
}

private struct OpenTimerSettingsKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var openTimerSettings: () -> Void {
        get { self[OpenTimerSettingsKey.self] }
        set { self[OpenTimerSettingsKey.self] = newValue }
    }
}

/// The original painted ledge stays intact at every aspect ratio. Only its quiet
/// paper footer blends into the root paper texture; architecture scales uniformly.
struct DeviceRoomBackdrop: View {
    let room: DuoRoom
    let format: DeviceRoomFormat
    let size: CGSize
    let ledgeY: CGFloat
    let characterX: CGFloat
    var isDark: Bool = false
    var openness: Double = 1.0
    var showsAtmosphere: Bool = true

    var body: some View {
        let frame = format.imageFrame(size: size, ledgeY: ledgeY, room: room, characterX: characterX)
        ZStack(alignment: .topLeading) {
            paperColor
                .frame(width: size.width, height: size.height)
            Image(format.asset(room: room)).resizable().interpolation(.high)
                .frame(width: frame.width, height: frame.height)
                .modifier(EveningSceneGrade(isDark: isDark,
                    focusCenter: UnitPoint(x: characterX / max(1, size.width), y: ledgeY / max(1, size.height)),
                    openness: openness))
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0),
                        .init(color: .black, location: 0.90), .init(color: .clear, location: 1)],
                        startPoint: .top, endPoint: .bottom)
                }
                .position(x: frame.midX, y: frame.midY)
            if showsAtmosphere {
                // Keep animated dust/stars inside the upper room window band so they never
                // sit behind TimerPanel's Liquid Glass card and trigger full-screen glass re-blurs.
                let bandHeight = max(120, min(ledgeY + 24, size.height * 0.54))
                RoomAtmosphereView(room: room, isDark: isDark, openness: openness)
                    .frame(width: size.width, height: bandHeight)
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    private var paperColor: Color {
        if isDark {
            switch room {
            case .window: Color(hex: 0x161d2b)
            case .study: Color(hex: 0x1e1917)
            case .river: Color(hex: 0x151d28)
            case .cafe: Color(hex: 0x1e1819)
            case .academy: Color(hex: 0x191625)
            case .orbit: Color(hex: 0x111c24)
            case .harbor: Color(hex: 0x152729)
            }
        } else {
            switch room {
            case .window: Color(hex: 0xfaecda)
            case .study: Color(hex: 0xffe3b9)
            case .river: Color(hex: 0xfce8d2)
            case .cafe: Color(hex: 0xffe0bc)
            case .academy: Color(hex: 0xf6e0dc)
            case .orbit: Color(hex: 0xfce5c6)
            case .harbor: Color(hex: 0xffe6ca)
            }
        }
    }
}
