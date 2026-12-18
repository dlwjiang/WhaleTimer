import XCTest
import AVFoundation
import SwiftUI
import Combine
import StoreKitTest
@testable import Banke

@MainActor
final class ReleaseExperienceTests: XCTestCase {
    private var study: StudyStore!
    private var defaults: UserDefaults!
    private let suite = "BankeReleaseExperienceTests"

    override func setUp() async throws {
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        study = StudyStore(purchases: PurchaseStore(), defaults: defaults)
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
    }
    override func tearDown() async throws {
        study.background()
        study = nil
        defaults.removePersistentDomain(forName: suite)
        defaults = nil
    }

    /// Await the state transition instead of assuming a busy simulator schedules
    /// every countdown task within 400 ms of its ideal three-second duration.
    private func waitForFocusStart() async throws {
        let timeout = ContinuousClock.now.advanced(by: .seconds(10))
        while study.session.status == .preparing, ContinuousClock.now < timeout {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(study.session.status, .running)
        XCTAssertNotNil(study.session.deadline)
    }

    func testIdlePollingDoesNotPublishUnchangedState() {
        var publications = 0
        let subscription = study.objectWillChange.sink { publications += 1 }
        defer { subscription.cancel() }
        for _ in 0..<100 { study.tick() }
        XCTAssertEqual(publications, 0, "Ready timer should not invalidate the entire scene")
        study.primaryAction()
        study.primaryAction()
        XCTAssertEqual(study.session.status, .preparationPaused)
        publications = 0
        for _ in 0..<100 { study.tick() }
        XCTAssertEqual(publications, 0, "Paused timer should not invalidate the entire scene")
    }

    func testDurationFieldValidatesTypingPasteAndKeyboardCommit() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previousWindow = scene.windows.first { $0.isKeyWindow }
        let window = UIWindow(windowScene: scene)
        let host = UIHostingController(rootView: SettingsView()
            .environmentObject(study).environmentObject(study.audio).environmentObject(PurchaseStore())
            .frame(width: 320))
        window.rootViewController = host
        window.makeKeyAndVisible()
        defer { window.isHidden = true; previousWindow?.makeKey() }
        func findField(_ view: UIView) -> UITextField? {
            if let field = view as? UITextField, field.accessibilityIdentifier == "duration-focus" { return field }
            return view.subviews.lazy.compactMap { findField($0) }.first
        }
        for _ in 0..<20 {
            window.layoutIfNeeded()
            if findField(host.view) != nil { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        let field = try XCTUnwrap(findField(host.view))
        let delegate = try XCTUnwrap(field.delegate)
        XCTAssertEqual(field.keyboardType, .numberPad)
        XCTAssertNotNil(field.inputAccessoryView)
        XCTAssertNotNil(field.accessibilityLabel)
        XCTAssertTrue(field.becomeFirstResponder())
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(field.selectedTextRange.map { field.offset(from: $0.start, to: $0.end) }, 2)
        for invalid in ["a", "25 minutes", "1.5", "-5", "1e2", "²", "😀"] {
            XCTAssertEqual(delegate.textField?(field, shouldChangeCharactersIn: NSRange(location: 0, length: 2),
                                               replacementString: invalid), false)
            XCTAssertEqual(field.text, "25")
            XCTAssertEqual(study.state.settings.focusMinutes, 25)
        }
        XCTAssertEqual(delegate.textField?(field, shouldChangeCharactersIn: NSRange(location: 2, length: 0),
                                           replacementString: "x"), false)
        for valid in ["", "50", "٢٥", "５０"] {
            let range = NSRange(location: 0, length: (field.text! as NSString).length)
            XCTAssertEqual(delegate.textField?(field, shouldChangeCharactersIn: range, replacementString: valid), true)
            field.text = valid
            field.sendActions(for: .editingChanged)
        }
        let toolbar = try XCTUnwrap(field.inputAccessoryView as? UIToolbar)
        let done = try XCTUnwrap(toolbar.items?.last)
        let action = try XCTUnwrap(done.action)
        UIApplication.shared.sendAction(action, to: done.target, from: done, for: nil)
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(study.state.settings.focusMinutes, 50)
        XCTAssertEqual(field.text, "50")
        XCTAssertFalse(field.isFirstResponder)
        // Out-of-range values settle at the visible limit; clearing and leaving
        // the field restores the saved value instead of inventing a zero timer.
        for (draft, expected) in [("999", 180), ("", 180)] {
            XCTAssertTrue(field.becomeFirstResponder())
            try await Task.sleep(for: .milliseconds(100))
            field.text = draft
            field.sendActions(for: .editingChanged)
            UIApplication.shared.sendAction(action, to: done.target, from: done, for: nil)
            try await Task.sleep(for: .milliseconds(150))
            XCTAssertEqual(study.state.settings.focusMinutes, expected)
            XCTAssertEqual(field.text, String(expected))
            XCTAssertFalse(field.isFirstResponder)
        }
    }

    func testRunningPollingPublishesOnlyNewSecondsAndSkipsDelayedTicks() throws {
        var state = StudyState()
        state.settings.soundEnabled = false
        state.session.start(at: Date())
        defaults.set(try JSONEncoder().encode(state), forKey: "banke.native.study.v1")
        study = StudyStore(purchases: PurchaseStore(), defaults: defaults)
        let start = try XCTUnwrap(study.session.deadline).addingTimeInterval(-1500)
        var storePublications = 0
        var clockPublications = 0
        let storeSub = study.objectWillChange.sink { storePublications += 1 }
        let clockSub = study.clock.objectWillChange.sink { clockPublications += 1 }
        defer { storeSub.cancel(); clockSub.cancel() }
        for index in 1...9 { study.tick(now: start.addingTimeInterval(Double(index) / 10), audible: false) }
        XCTAssertEqual(clockPublications, 0)
        XCTAssertEqual(storePublications, 0)
        study.tick(now: start.addingTimeInterval(1.1), audible: false)
        XCTAssertEqual(clockPublications, 1)
        XCTAssertEqual(storePublications, 0, "1-Hz countdown ticks must not invalidate the full scene")
        study.tick(now: start.addingTimeInterval(73.25), audible: false)
        XCTAssertEqual(Int(ceil(study.session.remaining)), 1427)
        XCTAssertEqual(clockPublications, 2)
        XCTAssertEqual(storePublications, 0)
        study.tick(now: start.addingTimeInterval(2), audible: false)
        XCTAssertEqual(Int(ceil(study.session.remaining)), 1427)
        XCTAssertEqual(clockPublications, 2)
        XCTAssertEqual(storePublications, 0)
    }

    func testDefaultKeepAwakeReturnsAfterForegroundEvenWithinSameSecond() throws {
        var state = StudyState()
        state.session.start(at: Date())
        defaults.set(try JSONEncoder().encode(state), forKey: "banke.native.study.v1")
        study = StudyStore(purchases: PurchaseStore(), defaults: defaults)
        study.foreground()
        XCTAssertTrue(UIApplication.shared.isIdleTimerDisabled)
        study.background()
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
        study.foreground()
        XCTAssertTrue(UIApplication.shared.isIdleTimerDisabled)
        study.primaryAction()
        XCTAssertFalse(UIApplication.shared.isIdleTimerDisabled)
    }

    func testClosingPreviewBeforePlaybackTaskStartsCancelsIt() async throws {
        study.previewVoice(.pip)
        study.stopVoicePreview()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertNil(study.audio.caption)
        XCTAssertFalse(study.audio.previewing)
        XCTAssertFalse(study.audio.speaking)
    }

    func testClosingPreviewAfterPlaybackClearsLingeringCaption() async throws {
        _ = await study.audio.speak("greeting", companion: .pip, audible: false, preview: true)
        XCTAssertNotNil(study.audio.caption)
        study.stopVoicePreview()
        XCTAssertNil(study.audio.caption)
    }

    func testDisabledBreakCompletionKeepsFocusAndUsesNeutralCaption() async throws {
        var state = StudyState()
        state.settings.soundEnabled = false
        state.settings.shortBreaksEnabled = false
        state.settings.longBreaksEnabled = false
        state.session.start(at: Date())
        defaults.set(try JSONEncoder().encode(state), forKey: "banke.native.study.v1")
        study = StudyStore(purchases: PurchaseStore(), defaults: defaults)
        study.tick(now: try XCTUnwrap(study.session.deadline))
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(study.session.status, .complete)
        XCTAssertEqual(study.state.nextPhase, .focus)
        XCTAssertEqual(study.audio.caption, L10n.text("Well done! Ready when you are."))
        study.primaryAction()
        XCTAssertEqual(study.session.phase, .focus)
        XCTAssertEqual(study.session.status, .preparing)
    }

    func testOpeningWaitsForCuesThenResumeHasNoSecondCountdown() async throws {
        study.primaryAction()
        XCTAssertEqual(study.session.status, .preparing)
        XCTAssertNil(study.session.deadline)
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertEqual(study.session.remaining, 1500)
        try await Task.sleep(for: .milliseconds(3100))
        XCTAssertEqual(study.session.status, .running)
        study.primaryAction()
        let remaining = study.session.remaining
        XCTAssertEqual(study.session.status, .paused)
        study.primaryAction()
        XCTAssertEqual(study.session.status, .running)
        XCTAssertEqual(study.session.remaining, remaining)
    }

    func testResetAndBackgroundCancelPendingStart() async throws {
        study.primaryAction()
        try await Task.sleep(for: .milliseconds(100))
        study.reset()
        try await Task.sleep(for: .milliseconds(3200))
        XCTAssertEqual(study.session.status, .ready)
        XCTAssertNil(study.session.deadline)
        study.primaryAction()
        study.background()
        try await Task.sleep(for: .milliseconds(3200))
        XCTAssertEqual(study.session.status, .preparationPaused)
        XCTAssertNil(study.session.deadline)
        XCTAssertNil(study.audio.caption)
    }

    func testLanguageChangesAndCompanionsPreserveRunningDeadline() async throws {
        study.primaryAction()
        study.primaryAction() // Interrupt opening.
        study.primaryAction() // The unfinished opening must replay before timing starts.
        try await waitForFocusStart()
        let deadline = study.session.deadline
        XCTAssertNotNil(deadline)
        study.select(.pip)
        study.languageChanged()
        XCTAssertEqual(study.session.deadline, deadline)
        XCTAssertEqual(study.companion, .pip)
        study.reset()
        study.primaryAction()
        study.languageChanged()
        try await Task.sleep(for: .milliseconds(3200))
        XCTAssertEqual(study.session.status, .preparationPaused)
    }

    func testInterruptedOpeningReplaysLeadInWithoutSpendingFocusTime() async throws {
        study.primaryAction()
        try await Task.sleep(for: .milliseconds(900))
        study.primaryAction()
        XCTAssertEqual(study.session.status, .preparationPaused)
        XCTAssertEqual(study.session.remaining, 1500)
        study.primaryAction()
        XCTAssertEqual(study.session.status, .preparing)
        XCTAssertNil(study.session.deadline)
        try await waitForFocusStart()
        XCTAssertEqual(study.session.status, .running)
        XCTAssertNotNil(study.session.deadline)
    }

    func testSpeechCancelledBeforeTaskStartsCannotReappear() async throws {
        let audio = study.audio
        audio.say("greeting", companion: .mochi, audible: false)
        audio.stopSpeech()
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertNil(audio.caption)
        XCTAssertFalse(audio.speaking)
        audio.say("greeting", companion: .pip, audible: false)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(audio.captionCompanion, .pip)
        audio.say("pause", companion: .mochi, audible: false)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(audio.captionCompanion, .mochi)
        XCTAssertEqual(audio.caption, L10n.voice("pause", companion: .mochi))
        audio.stopSpeech()
    }

    func testRecordedPlaybackCompletesAndEffectsDoNotCancelSpeech() async throws {
        let audio = study.audio
        let directory = "Audio/Voices/\(L10n.language.voiceDirectory)/mochi"
        XCTAssertNotNil(Bundle.main.url(forResource: "greeting", withExtension: "m4a", subdirectory: directory))
        let greeting = Task { @MainActor in
            await audio.speak("greeting", companion: .mochi, audible: true)
        }
        for _ in 0..<50 {
            if audio.speaking { break }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertTrue(audio.speaking)
        XCTAssertEqual(AVAudioSession.sharedInstance().category, .playback)
        XCTAssertTrue(AVAudioSession.sharedInstance().categoryOptions.contains(.mixWithOthers))
        audio.effect("play", enabled: true)
        try await Task.sleep(for: .milliseconds(50))
        audio.stopEffects()
        XCTAssertTrue(audio.speaking)
        let completed = await greeting.value
        XCTAssertTrue(completed)
        XCTAssertFalse(audio.speaking)

        let interrupted = Task { @MainActor in
            await audio.speak("greeting", companion: .pip, audible: true)
        }
        try await Task.sleep(for: .milliseconds(100))
        audio.stopSpeech()
        let cancelled = await interrupted.value
        XCTAssertFalse(cancelled)
        XCTAssertNil(audio.caption)
        XCTAssertFalse(audio.speaking)
    }

    func testEveryLanguageIsBundledAndDynamicFormatsResolve() throws {
        for language in AppLanguage.allCases {
            XCTAssertNotNil(Bundle.main.path(forResource: language.rawValue, ofType: "lproj"), language.rawValue)
            let greeting = L10n.translate("voice.greeting.mochi", language: language)
            XCTAssertFalse(greeting.hasPrefix("voice."), language.rawValue)
            let minutes = L10n.translate("Focus: %lld min", language: language, args: [25])
            XCTAssertTrue(minutes.contains("25"), minutes)
            XCTAssertFalse(minutes.contains("%lld"), minutes)
            let title = L10n.translate("app.name", language: language)
            XCTAssertFalse(title.isEmpty)
            XCTAssertNotEqual(title, "app.name")
            let localizedBundle = try XCTUnwrap(Bundle.main.path(forResource: language.rawValue, ofType: "lproj").flatMap(Bundle.init(path:)))
            XCTAssertEqual(localizedBundle.localizedString(forKey: "CFBundleDisplayName", value: nil, table: "InfoPlist"), title)
            XCTAssertEqual(localizedBundle.localizedString(forKey: "CFBundleName", value: nil, table: "InfoPlist"), title)
            if language == .en { XCTAssertEqual(title, "Tick & Kin") }
            if language != .en {
                XCTAssertNotEqual(L10n.translate("Start focusing", language: language), "Start focusing", language.rawValue)
                XCTAssertNotEqual(L10n.translate("Cancel", language: language), "Cancel", language.rawValue)
            }
        }
        for name in ["play", "pause", "bell"] {
            XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: "wav", subdirectory: "Audio/Effects"))
        }
    }

    func testEveryCompanionHasAllPosesAndLocalizedGreeting() throws {
        for companion in Companion.allCases {
            let sprite = try XCTUnwrap(UIImage(named: companion.duoSprite))
            XCTAssertGreaterThan(sprite.size.width, sprite.size.height)
            let room = try XCTUnwrap(UIImage(named: companion.duoRoom.asset))
            XCTAssertEqual(room.size.width / room.size.height, 1.5, accuracy: 0.001)
            for language in AppLanguage.allCases {
                let key = "voice.greeting.\(companion.voiceProfile.rawValue)"
                let text = L10n.translate(key, language: language)
                XCTAssertFalse(text.isEmpty)
                XCTAssertNotEqual(text, key)
            }
        }
    }

    func testCompleteOfflineVoiceLibraryIsBundledAndFitsCountdownBeats() async throws {
        let cues = ["go", "pause", "resume", "reset", "focusComplete", "breakComplete", "1", "2", "3", "4", "5", "greeting", "poke"]
        let languages = Set(AppLanguage.allCases.map(\.voiceDirectory))
        var verified = 0
        for language in languages {
            for companion in Companion.allCases {
                for cue in cues {
                    let directory = "Audio/Voices/\(language)/\(companion.voiceProfile.rawValue)"
                    let url = try XCTUnwrap(Bundle.main.url(forResource: cue, withExtension: "m4a", subdirectory: directory), "Missing \(directory)/\(cue)")
                    let duration = try await Task.detached(priority: .userInitiated) {
                        try AVAudioPlayer(contentsOf: url).duration
                    }.value
                    XCTAssertGreaterThan(duration, 0.1, url.path)
                    XCTAssertLessThan(duration, Int(cue) == nil ? 12 : 0.9, url.path)
                    verified += 1
                }
            }
        }
        XCTAssertEqual(verified, 1560)
    }

    /// Native review captures of all room themes, at explicit native view sizes, using local StoreKit transactions.
    func testDeviceRoomVisualReview() async throws {
        let configuration = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Companions", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: configuration)
        session.resetToDefaultState()
        session.clearTransactions()
        session.disableDialogs = true
        defer { session.clearTransactions(); session.resetToDefaultState() }
        _ = try await session.buyProduct(identifier: CompanionPack.collectionProductID)
        let purchases = PurchaseStore()
        let entitlementDeadline = ContinuousClock.now.advanced(by: .seconds(5))
        repeat {
            await purchases.refreshEntitlements()
            if purchases.availableCompanions == Companion.allCases { break }
            try await Task.sleep(for: .milliseconds(100))
        } while ContinuousClock.now < entitlementDeadline
        XCTAssertEqual(purchases.availableCompanions, Companion.allCases,
            "Local StoreKit did not deliver the review transaction")
        guard purchases.availableCompanions == Companion.allCases else { return }
        try await captureDeviceRoomVisualReview(companions: [.mochi, .pip, .pebble, .jun, .luna, .nova, .maris], purchases: purchases)
    }

    /// Free-companion layout checks must not depend on store availability.
    func testFreeCompanionPhoneVisualReview() async throws {
        try await captureDeviceRoomVisualReview(companions: [.mochi, .pip, .pebble], purchases: PurchaseStore())
    }

    /// Opt-in marketing capture, never part of the shipping app or an ownership bypass.
    /// Uses actual window geometry and production views. Each run captures one device/posture.
    func testReleaseScreenshots() async throws {
        let purchases = PurchaseStore()
        let config = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Companions", withExtension: "storekit"))
        let commerce = try SKTestSession(contentsOf: config)
        commerce.resetToDefaultState(); commerce.clearTransactions(); commerce.disableDialogs = true
        defer { commerce.clearTransactions(); commerce.resetToDefaultState() }
        await purchases.start()
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previousWindow = scene.windows.first { $0.isKeyWindow }
        let window = UIWindow(windowScene: scene)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("ReleaseScreenshots")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let suite = "BankeReleaseScreenshots"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let study = StudyStore(purchases: purchases, defaults: defaults)
        var settings = study.state.settings; settings.soundEnabled = false; study.updateSettings(settings)
        defer {
            study.background(); window.isHidden = true; previousWindow?.makeKey()
            defaults.removePersistentDomain(forName: suite)
        }
        func capture<V: View>(_ name: String, _ view: V, bottom: Bool = false) async throws {
            let host = UIHostingController(rootView: view
                .environmentObject(study).environmentObject(study.audio).environmentObject(purchases)
                .environment(\.locale, Locale(identifier: "en")))
            window.rootViewController = host
            window.makeKeyAndVisible()
            try await Task.sleep(for: .milliseconds(700))
            host.view.layoutIfNeeded()
            if bottom {
                func scrollView(in view: UIView) -> UIScrollView? {
                    if let scroll = view as? UIScrollView, scroll.contentSize.height > scroll.bounds.height { return scroll }
                    return view.subviews.lazy.compactMap { scrollView(in: $0) }.first
                }
                let scroll = try XCTUnwrap(scrollView(in: host.view))
                scroll.setContentOffset(CGPoint(x: 0, y: max(0, scroll.contentSize.height - scroll.bounds.height + scroll.adjustedContentInset.bottom)), animated: false)
                try await Task.sleep(for: .milliseconds(300))
            }
            let format = UIGraphicsImageRendererFormat(); format.opaque = true
            let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
            try XCTUnwrap(image.pngData()).write(to: directory.appendingPathComponent(name + ".png"))
            print("RELEASE_CAPTURE \(name) \(image.size.width * image.scale)x\(image.size.height * image.scale)")
        }
        try await capture("01-mochi-focus", StudyView())
        study.select(.pip)
        try await capture("02-pip-focus", StudyView())
        study.select(.pebble)
        try await capture("03-pebble-focus", StudyView())
        try await capture("04-your-rhythm", SettingsView())
        try await capture("05-companion-packs", CompanionShopView())
        try await capture("iap-collection-purchase", CompanionShopView(), bottom: true)
        for pack in CompanionPack.allCases {
            try await capture("iap-\(pack.rawValue)", NavigationStack { PackDetailView(pack: pack) })
            try await capture("iap-\(pack.rawValue)-purchase", NavigationStack { PackDetailView(pack: pack) }, bottom: true)
        }
        // This real local StoreKit purchase also proves premium artwork is reachable.
        await purchases.purchase(CompanionPack.collectionProductID)
        guard purchases.ownedProductIDs.contains(CompanionPack.collectionProductID) else {
            XCTFail("Capture purchase failed: \(purchases.message ?? "No StoreKit message"); products=\(purchases.products.count)")
            print("RELEASE_CAPTURE_DIRECTORY \(directory.path)")
            return
        }
        study.select(.luna)
        XCTAssertEqual(study.companion, .luna)
        try await capture("06-luna-focus", StudyView())
        study.select(.maris)
        XCTAssertEqual(study.companion, .maris)
        try await capture("07-dawn-patrol", StudyView())
        print("RELEASE_CAPTURE_DIRECTORY \(directory.path)")
    }

    private func captureDeviceRoomVisualReview(companions: [Companion], purchases: PurchaseStore) async throws {
        let suite = "BankeDeviceRoomReview"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        let study = StudyStore(purchases: purchases, defaults: defaults)
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previousWindow = scene.windows.first { $0.isKeyWindow }
        let window = UIWindow(windowScene: scene)
        let container = UIViewController()
        window.rootViewController = container
        window.makeKeyAndVisible()
        defer {
            study.background()
            window.isHidden = true
            previousWindow?.makeKey()
            if UIDevice.current.userInterfaceIdiom != .pad {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: .portrait))
            }
            defaults.removePersistentDomain(forName: suite)
        }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("DeviceRoomReview")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "ipad" : "phone"
        let sizes: [(String, CGSize)] = device == "ipad"
            ? [("portrait", CGSize(width: 1024, height: 1366)), ("landscape", CGSize(width: 1366, height: 1024))]
            : [("portrait", CGSize(width: 393, height: 852)), ("landscape", CGSize(width: 852, height: 393))]
        for (name, requestedSize) in sizes {
            if device == "phone" {
                scene.requestGeometryUpdate(.iOS(interfaceOrientations: name == "portrait" ? .portrait : .landscapeRight)) {
                    XCTFail("Phone review rotation failed: \($0)")
                }
                // Rotation is asynchronous and can take longer than a second on a busy simulator.
                let rotationDeadline = ContinuousClock.now.advanced(by: .seconds(10))
                while (window.bounds.width > window.bounds.height) != (name == "landscape"),
                      ContinuousClock.now < rotationDeadline {
                    try await Task.sleep(for: .milliseconds(50))
                }
            }
            let size = device == "phone" ? window.bounds.size : requestedSize
            XCTAssertEqual(size.width > size.height, name == "landscape", "Expected \(name), got \(size)")
            let host = UIHostingController(rootView: StudyView()
                .environmentObject(study).environmentObject(study.audio).environmentObject(purchases))
            // iPad window mode can reject orientation changes. Render the same
            // production view at explicit portrait/landscape bounds without
            // inheriting the differently shaped parent window's safe area.
            if device == "ipad" { host.safeAreaRegions = [] }
            container.addChild(host)
            container.view.addSubview(host.view)
            host.view.frame = CGRect(origin: .zero, size: size)
            host.didMove(toParent: container)
            defer { host.willMove(toParent: nil); host.view.removeFromSuperview(); host.removeFromParent() }
            try await Task.sleep(for: .milliseconds(500))
            var captures: [UIImage] = []
            for companion in companions {
                study.select(companion)
                XCTAssertEqual(study.companion, companion)
                try await Task.sleep(for: .milliseconds(450))
                host.view.layoutIfNeeded()
                let image = UIGraphicsImageRenderer(bounds: host.view.bounds).image { _ in
                    host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
                }
                try XCTUnwrap(image.pngData()).write(to: directory.appendingPathComponent("\(device)-\(name)-\(companion.rawValue).png"))
                captures.append(image)
            }
            let cellWidth: CGFloat = name == "portrait" ? 300 : 500
            let cellHeight = cellWidth * size.height / size.width
            let format = UIGraphicsImageRendererFormat(); format.scale = 1
            let sheet = UIGraphicsImageRenderer(size: CGSize(width: cellWidth * 3, height: cellHeight * CGFloat((companions.count + 2) / 3)), format: format).image { _ in
                for (index, image) in captures.enumerated() {
                    image.draw(in: CGRect(x: CGFloat(index % 3) * cellWidth, y: CGFloat(index / 3) * cellHeight,
                                          width: cellWidth, height: cellHeight))
                }
            }
            try XCTUnwrap(sheet.pngData()).write(to: directory.appendingPathComponent("\(device)-\(name)-contact.png"))
        }
        print("Device room native captures: \(directory.path)")
    }

    func testShelfPurchasePreviewVisualReview() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("ShelfPreviewReview")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var captures: [UIImage] = []
        for pack in CompanionPack.allCases {
            for pose in CompanionPose.allCases {
                let renderer = ImageRenderer(content: CompanionShelfPreview(companions: pack.companions, pose: pose)
                    .frame(width: 600, height: 260))
                renderer.scale = 1
                let image = try XCTUnwrap(renderer.uiImage)
                XCTAssertEqual(image.size, CGSize(width: 600, height: 260))
                try XCTUnwrap(image.pngData()).write(to: directory.appendingPathComponent("\(pack.id)-\(pose.rawValue).png"))
                captures.append(image)
            }
        }
        let format = UIGraphicsImageRendererFormat(); format.scale = 1
        let sheet = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: CGFloat(captures.count / 2) * 260), format: format).image { _ in
            for (index, image) in captures.enumerated() {
                image.draw(in: CGRect(x: CGFloat(index % 2) * 600, y: CGFloat(index / 2) * 260, width: 600, height: 260))
            }
        }
        try XCTUnwrap(sheet.pngData()).write(to: directory.appendingPathComponent("packs-contact.png"))
        print("Shelf preview native captures: \(directory.path)")
    }

    func testDeviceRoomsCoverEveryFormatWithoutGapsOrDistortion() throws {
        let windows: [(CGSize, Bool, DeviceRoomFormat)] = [
            (CGSize(width: 393, height: 852), false, .phone),
            (CGSize(width: 852, height: 393), false, .phoneLandscape),
            (CGSize(width: 1024, height: 1366), true, .padPortrait),
            (CGSize(width: 1366, height: 1024), true, .padLandscape),
            (CGSize(width: 375, height: 1024), true, .phone),
            (CGSize(width: 744, height: 1133), true, .padPortrait)]
        for (size, isPad, expected) in windows {
            let format = DeviceRoomFormat.resolve(size: size, isPad: isPad)
            XCTAssertEqual(format, expected)
            for room in DuoRoom.allCases {
                let image = try XCTUnwrap(UIImage(named: format.asset(room: room)))
                XCTAssertEqual(image.size.width / image.size.height, format.aspect, accuracy: 0.003)
                let ledgeY = size.height * (format.isLandscape ? 0.65 : 0.46)
                let frame = format.imageFrame(size: size, ledgeY: ledgeY, room: room,
                    characterX: size.width * (format.isLandscape ? 0.23 : 0.5))
                XCTAssertLessThanOrEqual(frame.minX, 0.01)
                XCTAssertLessThanOrEqual(frame.minY, 0.01)
                XCTAssertGreaterThanOrEqual(frame.maxX, size.width - 0.01)
                XCTAssertGreaterThan(frame.maxY, ledgeY) // The paper layer covers the remaining canvas.
                XCTAssertEqual(frame.width / frame.height, format.aspect, accuracy: 0.001)
                XCTAssertEqual(frame.minY + frame.height * room.perchFraction, ledgeY, accuracy: 0.001)
            }
        }
    }

    func testDeviceRoomCharactersKeepFeetOnFloorAcrossPoses() {
        for width in [320.0, 393.0, 600.0, 760.0] {
            for floor in [180.0, 340.0, 540.0] {
                for companion in Companion.allCases {
                    let frame = DeviceRoomSprite.frame(companion: companion, width: width, floorY: floor)
                    let union = DeviceRoomSprite.unionBounds(companion)
                    XCTAssertEqual(frame.minY + union.maxY * frame.height, floor, accuracy: 0.001)
                    for pose in CompanionPose.allCases {
                        let bounds = DeviceRoomSprite.bounds(companion: companion, pose: pose)
                        XCTAssertGreaterThanOrEqual(frame.minY + bounds.minY * frame.height, 0)
                        XCTAssertGreaterThanOrEqual(frame.minX + bounds.minX * frame.width, 0)
                        XCTAssertLessThanOrEqual(frame.minX + bounds.maxX * frame.width, width)
                        XCTAssertLessThanOrEqual(frame.minY + bounds.maxY * frame.height, floor + 0.001)
                    }
                }
            }
        }
    }

    func testSharedShelfArtworkKeepsAllExpressionsInsideAvailableBounds() {
        for size in [CGSize(width: 320, height: 220), CGSize(width: 400, height: 400), CGSize(width: 600, height: 540)] {
            for companion in Companion.allCases {
                let frame = ShelfComposition(viewport: size, stage: size, shelfY: size.height * 0.65,
                    minimumY: 12, maximumY: size.height - 12).frame(companion: companion)
                for pose in CompanionPose.allCases {
                    let bounds = DeviceRoomSprite.bounds(companion: companion, pose: pose)
                    XCTAssertGreaterThanOrEqual(frame.minX + bounds.minX * frame.width, 11.99)
                    XCTAssertGreaterThanOrEqual(frame.minY + bounds.minY * frame.height, 11.99)
                    XCTAssertLessThanOrEqual(frame.minX + bounds.maxX * frame.width, size.width - 11.99)
                    XCTAssertLessThanOrEqual(frame.minY + bounds.maxY * frame.height, size.height - 11.99)
                }
            }
        }
    }

    /// Capture the very same renderer with all four expressions in every layout.
    /// Comparing rendered pixels catches missing or duplicated pose frames.
    func testSharedCompanionPokeArtworkAcrossDisplays() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("SharedCompanionReview")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let layouts: [(String, CGSize, CompanionArtworkLayout)] = [
            ("phone", CGSize(width: 361, height: 390), .perched(y: 280)),
            ("ipad", CGSize(width: 760, height: 600), .perched(y: 440)),
            ("duo", CGSize(width: 760, height: 620), .seated(hingeY: 480)),
            ("duo-landscape", CGSize(width: 400, height: 400), .perched(y: 260))]
        for companion in Companion.allCases {
            for (name, size, layout) in layouts {
                var images: [UIImage] = []
                for pose in CompanionPose.allCases {
                    let renderer = ImageRenderer(content: CompanionArtwork(companions: [companion, companion, companion],
                        position: 0, width: size.width, height: size.height, layout: layout,
                        reduceMotion: true, pose: pose, speech: nil))
                    renderer.scale = 1
                    images.append(try XCTUnwrap(renderer.uiImage))
                }
                XCTAssertEqual(Set(images.compactMap { $0.pngData() }).count, CompanionPose.allCases.count, "Missing pose: \(companion) / \(name)")
                let format = UIGraphicsImageRendererFormat(); format.scale = 1
                let sheet = UIGraphicsImageRenderer(size: CGSize(width: size.width * CGFloat(images.count), height: size.height), format: format).image { _ in
                    for (index, image) in images.enumerated() {
                        image.draw(in: CGRect(x: CGFloat(index) * size.width, y: 0, width: size.width, height: size.height))
                    }
                }
                try XCTUnwrap(sheet.pngData()).write(to: directory.appendingPathComponent("\(companion.rawValue)-\(name).png"))
            }
        }
        print("Shared companion review: \(directory.path)")
    }

    func testLiveTextSizeChangesThroughTimerCompletionPreserveSession() async throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previousWindow = scene.windows.first { $0.isKeyWindow }
        let sizes = TextSizeProbe()
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView:
            TextSizeProbeView(sizes: sizes)
                .environmentObject(study)
                .environmentObject(PurchaseStore())
                .environmentObject(study.audio))
        window.makeKeyAndVisible()
        defer { window.isHidden = true; previousWindow?.makeKey() }
        study.primaryAction()
        try await waitForFocusStart()
        let deadline = try XCTUnwrap(study.session.deadline)
        for size in [DynamicTypeSize.xxxLarge, .accessibility1, .accessibility2,
                     .accessibility3, .accessibility4, .accessibility5, .large] {
            sizes.value = size
            try await Task.sleep(for: .milliseconds(120))
            XCTAssertEqual(study.session.deadline, deadline)
        }
        // Exercise the layout-axis change while final digits and completion update.
        study.tick(now: deadline.addingTimeInterval(-1))
        sizes.value = .accessibility5
        try await Task.sleep(for: .milliseconds(120))
        study.tick(now: deadline)
        sizes.value = .large
        try await Task.sleep(for: .milliseconds(600))
        XCTAssertEqual(study.session.status, .complete)
        XCTAssertEqual(study.state.completedInCycle, 1)
        XCTAssertEqual(study.companion, .mochi)
    }

    func testTabletopTimerFitsItsPaneAtStandardTextSize() {
        for size in [CGSize(width: 760, height: 860), CGSize(width: 760, height: 1000),
                     CGSize(width: 900, height: 1100)] {
            for companion in Companion.free {
                let division = CGRect(x: 0, y: size.height * 0.47, width: size.width, height: 16)
                let layout = TabletopSceneLayout(size: size, division: division, companion: companion)
                let host = UIHostingController(rootView:
                    TimerPanel(compact: true, clockHeight: layout.clockHeight(width: size.width))
                        .fixedSize(horizontal: false, vertical: true)
                        .environment(\.dynamicTypeSize, .large)
                        .environmentObject(study))
                let measured = host.sizeThatFits(in: CGSize(width: min(900, size.width - 40), height: 2000))
                XCTAssertLessThanOrEqual(measured.height + 24, layout.timerHeight,
                    "\(companion): \(size) must show the complete card without scrolling or cropping")
            }
        }
    }

    func testHingeCountdownWordsStayOnOneCompactLineInEveryLanguage() {
        for language in AppLanguage.allCases {
            for cue in ["1", "2", "3", "4", "5", "go"] {
                let speech = CompanionSpeech(id: 1, text: L10n.translate("voice.\(cue)", language: language),
                                             cue: cue, speaker: .jun)
                let host = UIHostingController(rootView:
                    FloatingSpeechText(speech: speech, color: .brown, compact: true)
                        .environment(\.dynamicTypeSize, .large))
                let wide = host.sizeThatFits(in: CGSize(width: 600, height: 1000))
                for width in [96.0, 146.0, 224.0] {
                    let narrow = host.sizeThatFits(in: CGSize(width: width, height: 1000))
                    XCTAssertLessThanOrEqual(narrow.width, width + 1, "\(language): \(cue)")
                    XCTAssertLessThanOrEqual(narrow.height, wide.height + 1, "\(language): \(cue) must not wrap")
                    XCTAssertLessThan(narrow.height, 55, "Countdown should use compact typography")
                }
            }
        }
    }

    func testHingeSpeechStillRespectsAccessibilityTextSize() {
        let speech = CompanionSpeech(id: 1, text: "Take a breath. I'll wait.", cue: "pause", speaker: .jun)
        func measured(_ size: DynamicTypeSize) -> CGSize {
            UIHostingController(rootView:
                FloatingSpeechText(speech: speech, color: .brown, compact: true)
                    .environment(\.dynamicTypeSize, size))
                .sizeThatFits(in: CGSize(width: 224, height: 2000))
        }
        XCTAssertGreaterThan(measured(.accessibility3).height, measured(.large).height)
    }

    func testPipKeepsHerBookThroughSpokenLeadIn() async throws {
        study.select(.pip)
        XCTAssertEqual(study.companion, .pip)
        var settings = study.state.settings
        settings.soundEnabled = true
        study.updateSettings(settings)
        try await checkPipCountdown(status: .preparing, cues: ["3", "2", "1", "go"])
        XCTAssertEqual(study.session.status, .running)
    }

    func testPipKeepsHerCupThroughFinalBreakCountdown() async throws {
        var state = StudyState()
        state.companion = .pip
        state.settings.soundEnabled = true
        state.session.prepare(.shortBreak, seconds: 300)
        state.session.start(at: Date().addingTimeInterval(-293))
        defaults.set(try JSONEncoder().encode(state), forKey: SharedStorage.studyStateKey)
        study = StudyStore(purchases: PurchaseStore(), defaults: defaults)
        XCTAssertEqual(study.session.phase, .shortBreak)
        try await checkPipCountdown(status: .running, cues: ["5", "4", "3", "2", "1"])
        XCTAssertEqual(study.session.status, .complete)
    }

    private func checkPipCountdown(status: SessionStatus, cues: [String]) async throws {
        // Compare the left half of Pip and her prop, outside the caption and controls.
        // Render the production scene so a playback override in the view fails this test.
        func spriteSample() throws -> Data {
            let renderer = ImageRenderer(content:
                CompanionScene(access: study.companionAccess, sceneHeight: 380, showsSelector: false,
                               showsBackdrop: false, roomLedgeY: 270)
                    .frame(width: 390, height: 380)
                    .environment(\.scenePhase, .inactive)
                    .environmentObject(study))
            renderer.scale = 1
            let image = try XCTUnwrap(renderer.cgImage)
            let crop = try XCTUnwrap(image.cropping(to: CGRect(x: 115, y: 110, width: 70, height: 140)))
            return try XCTUnwrap(UIImage(cgImage: crop).pngData())
        }

        let initial = try spriteSample()
        if status == .preparing { study.primaryAction() }
        var spoken: [String] = []
        var lastCue: String?
        let timeout = ContinuousClock.now.advanced(by: .seconds(12))
        while study.session.status == status, ContinuousClock.now < timeout {
            let cue = study.audio.speaking ? study.audio.captionCue : nil
            if cue != lastCue {
                if let cue { spoken.append(cue) }
                XCTAssertEqual(try spriteSample(), initial, "Pip changed pose during \(cue ?? "a gap")")
                lastCue = cue
            }
            try await Task.sleep(for: .milliseconds(15))
        }
        XCTAssertEqual(spoken, cues)
        XCTAssertNotEqual(try spriteSample(), initial, "Pip should change pose at the timer transition")
    }

    func testPokeUsesItsOwnLocalizedResponseWithoutChangingFocusDeadline() async throws {
        study.primaryAction()
        try await waitForFocusStart()
        let deadline = study.session.deadline
        study.greet()
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(study.audio.captionCue, "poke")
        XCTAssertEqual(study.audio.caption, L10n.voice("poke", companion: .mochi))
        XCTAssertEqual(study.session.deadline, deadline)
    }

    func testLayeredDuoAssetsAreBundledForEveryCompanion() throws {
        for companion in Companion.allCases {
            let sprite = try XCTUnwrap(UIImage(named: companion.duoSprite))
            XCTAssertGreaterThan(sprite.size.width, 1000)
            XCTAssertEqual(Int(sprite.size.width) % 2, 0)
        }
        for room in DuoRoom.allCases {
            let background = try XCTUnwrap(UIImage(named: room.asset))
            XCTAssertEqual(background.size.width / background.size.height, 1.5, accuracy: 0.001)
        }
        for size in [CGSize(width: 656, height: 340), CGSize(width: 744, height: 400)] {
            let width = min(520, max(280, size.width * 0.56))
            let host = UIHostingController(rootView:
                TimerPanel(compact: true, clockHeight: min(132, max(76, (width - 82) * 96 / 304)), dense: true)
                    .fixedSize(horizontal: false, vertical: true)
                    .environment(\.dynamicTypeSize, .large)
                    .environmentObject(study))
            let measured = host.sizeThatFits(in: CGSize(width: width, height: 1000))
            XCTAssertLessThanOrEqual(measured.height + 16, size.height)
        }
    }

    func testTabletopArtworkAndLiveTimerSurviveCompanionAndTextSizeChanges() async throws {
        XCTAssertEqual(Companion.tabletopCompanions, Companion.allCases)
        for name in Companion.tabletopCompanions.compactMap({ $0.tabletopArt?.asset }) {
            let image = try XCTUnwrap(UIImage(named: name))
            XCTAssertEqual(image.size.width / image.size.height, 1.5, accuracy: 0.001)
        }
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let previousWindow = scene.windows.first { $0.isKeyWindow }
        let sizes = TextSizeProbe()
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UIHostingController(rootView:
            TextSizeProbeView(sizes: sizes, previewTabletop: true)
                .environmentObject(study)
                .environmentObject(PurchaseStore())
                .environmentObject(study.audio))
        window.makeKeyAndVisible()
        defer { window.isHidden = true; previousWindow?.makeKey() }
        study.primaryAction()
        try await waitForFocusStart()
        let deadline = try XCTUnwrap(study.session.deadline)
        for companion in Companion.free {
            study.select(companion)
            for size in [DynamicTypeSize.large, .accessibility5] {
                sizes.value = size
                window.layoutIfNeeded()
                try await Task.sleep(for: .milliseconds(120))
                XCTAssertEqual(study.companion, companion)
                XCTAssertEqual(study.session.deadline, deadline)
            }
        }
    }

    func testPauseAtExactExpirySettlesOnCompleteWithoutStartingBreak() throws {
        var fresh = StudyState()
        fresh.settings.soundEnabled = false
        fresh.session.prepare(.focus, seconds: 60)
        let startedAt = Date()
        fresh.session.start(at: startedAt)
        defaults.set(try JSONEncoder().encode(fresh), forKey: "banke.native.study.v1")
        study = StudyStore(purchases: PurchaseStore(defaults: defaults), defaults: defaults)
        // Simulate Pause tapped right at/after the exact deadline before the tick loop fires.
        let expiry = try XCTUnwrap(study.session.deadline).addingTimeInterval(0.05)
        study.primaryAction(at: expiry)
        XCTAssertEqual(study.session.status, .complete)
        XCTAssertEqual(study.session.phase, .focus)
        XCTAssertEqual(study.state.completedInCycle, 1)
    }

    func testColdStartKeepsPaidCompanionUntilEntitlementsLoad() async throws {
        var state = StudyState()
        state.companion = .atlas
        defaults.set(try JSONEncoder().encode(state), forKey: "banke.native.study.v1")
        let freshPurchases = PurchaseStore(defaults: defaults)
        let coldStudy = StudyStore(purchases: freshPurchases, defaults: defaults)
        XCTAssertFalse(freshPurchases.hasLoadedEntitlements)
        XCTAssertEqual(coldStudy.companion, .atlas, "Should not flash Mochi before StoreKit finishes loading")
        await freshPurchases.refreshEntitlements()
        coldStudy.reconcileCompanionAccess()
        XCTAssertTrue(freshPurchases.hasLoadedEntitlements)
        XCTAssertEqual(coldStudy.companion, .mochi)
        coldStudy.background()
    }

    func testStaleAppBackgroundNeverOverwritesExternalStart() async throws {
        let previousHandler = TimerCommandBridge.liveStoreHandler
        TimerCommandBridge.liveStoreHandler = nil
        defer { TimerCommandBridge.liveStoreHandler = previousHandler }

        XCTAssertEqual(study.session.status, .ready)
        // External extension starts the focus timer out-of-process.
        let externalState = await TimerCommandBridge.perform(.startFocus, defaults: defaults)
        XCTAssertEqual(externalState.session.status, .running)
        let deadline = try XCTUnwrap(externalState.session.deadline)

        // App backgrounds without having foreground-reloaded first; must NOT clobber disk.
        study.background()
        let onDisk = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey))
        XCTAssertEqual(onDisk.session.status, .running)
        XCTAssertEqual(onDisk.session.deadline, deadline)
        XCTAssertEqual(study.session.status, .running)
    }

    func testBriefInactiveReturnDoesNotInterruptPreparationAndExternalStartSucceeds() async throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.primaryAction()
        XCTAssertEqual(study.session.status, .preparing)

        // Brief Control Center / .inactive -> .active return must not convert our own
        // .preparing state to .preparationPaused.
        study.foreground()
        XCTAssertEqual(study.session.status, .preparing)

        // If preparation IS paused, external startFocus must transition it cleanly to .running.
        study.primaryAction()
        XCTAssertEqual(study.session.status, .preparationPaused)
        study.handleExternalCommand(.startFocus)
        XCTAssertEqual(study.session.status, .running)
        XCTAssertNotNil(study.session.deadline)
    }

    func testFocusFilterAppliesFullRhythmAndRestoresBaselineWhenCleared() throws {
        var settings = study.state.settings
        settings.focusMinutes = 25
        settings.shortBreakMinutes = 5
        settings.soundEnabled = true
        study.updateSettings(settings)
        study.select(.pip)

        study.handleExternalCommand(.applyFocusFilter(companion: .pebble, focusMinutes: 50, shortBreakMinutes: 10, muteSound: true))
        XCTAssertEqual(study.companion, .pebble)
        XCTAssertEqual(study.state.settings.focusMinutes, 50)
        XCTAssertEqual(study.state.settings.shortBreakMinutes, 10)
        XCTAssertFalse(study.state.settings.soundEnabled)

        // Focus turns off (all nil parameters): restores ordinary baseline.
        study.handleExternalCommand(.applyFocusFilter(companion: nil, focusMinutes: nil, shortBreakMinutes: nil, muteSound: nil))
        XCTAssertEqual(study.companion, .pip)
        XCTAssertEqual(study.state.settings.focusMinutes, 25)
        XCTAssertEqual(study.state.settings.shortBreakMinutes, 5)
        XCTAssertTrue(study.state.settings.soundEnabled)
    }

    func testPauseAndResumeExternalCommandsAreIdempotent() {
        study.handleExternalCommand(.startFocus)
        XCTAssertEqual(study.session.status, .running)
        // Saying "Resume" while already running must NOT pause.
        study.handleExternalCommand(.resume)
        XCTAssertEqual(study.session.status, .running)
        // Saying "Pause" twice must stay paused and never resume.
        study.handleExternalCommand(.pause)
        XCTAssertEqual(study.session.status, .paused)
        study.handleExternalCommand(.pause)
        XCTAssertEqual(study.session.status, .paused)
        // Saying "Resume" resumes once.
        study.handleExternalCommand(.resume)
        XCTAssertEqual(study.session.status, .running)
    }

    func testBackgroundExpiryPersistsCompletedStateToSharedStorage() throws {
        var expired = StudyState()
        expired.session.prepare(.focus, seconds: 60)
        expired.session.start(at: Date().addingTimeInterval(-120))
        _ = try SharedStorage.commitState(expired, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        study.reloadFromExternalChange()
        XCTAssertEqual(study.session.status, .complete)
        XCTAssertEqual(study.state.completedInCycle, 1)

        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey))
        XCTAssertEqual(persisted.session.status, .complete)
        XCTAssertEqual(persisted.completedInCycle, 1)
        let snapshot = SharedStorage.readSnapshot(from: defaults)
        XCTAssertEqual(snapshot.status, .complete)
        XCTAssertEqual(snapshot.completedInCycle, 1)
    }

    func testExternalStartFocusInterruptsActivePreparationAndResetsCompletedCycle() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)

        // Start active spoken lead-in (.preparing) and immediately trigger external startFocus.
        study.primaryAction()
        XCTAssertEqual(study.session.status, .preparing)
        study.handleExternalCommand(.startFocus)
        XCTAssertEqual(study.session.status, .running)
        XCTAssertNotNil(study.session.deadline)

        // Leaving a 4/4 longBreak via external startFocus resets completedInCycle cleanly.
        var longBreak = StudyState()
        longBreak.completedInCycle = 4
        longBreak.session.prepare(.longBreak, seconds: 15 * 60)
        _ = try SharedStorage.commitState(longBreak, effectiveCompanion: .mochi, to: defaults, postNotification: false)
        study.reloadFromExternalChange()
        XCTAssertEqual(study.session.phase, .longBreak)
        XCTAssertEqual(study.state.completedInCycle, 4)

        study.handleExternalCommand(.startFocus)
        XCTAssertEqual(study.session.phase, .focus)
        XCTAssertEqual(study.session.status, .running)
        XCTAssertEqual(study.state.completedInCycle, 0)
    }

    func testExternalResumeThenPauseUpdatesRemainingWhenStatusAndSessionIDMatch() throws {
        study.handleExternalCommand(.startFocus)
        study.handleExternalCommand(.pause)
        XCTAssertEqual(study.session.status, .paused)
        let originalRemaining = study.session.remaining
        let originalID = study.session.id

        // Simulate an external extension resuming, running for 45s, and pausing again.
        var modified = study.state
        let resumedAt = Date()
        modified.session.start(at: resumedAt)
        modified.session.pause(at: resumedAt.addingTimeInterval(45))
        XCTAssertEqual(modified.session.id, originalID)
        XCTAssertEqual(modified.session.status, .paused)
        XCTAssertLessThan(modified.session.remaining, originalRemaining - 40)
        _ = try SharedStorage.commitState(modified, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        study.reloadFromExternalChange()
        XCTAssertEqual(study.session.remaining, modified.session.remaining, accuracy: 0.01)
        XCTAssertEqual(study.clock.remainingSeconds, Int(ceil(modified.session.remaining)))
    }

    func testDelayedEntitlementCheckInCommandBridgeDoesNotClobberConcurrentReset() async throws {
        let previousHandler = TimerCommandBridge.liveStoreHandler
        TimerCommandBridge.liveStoreHandler = nil
        defer { TimerCommandBridge.liveStoreHandler = previousHandler }

        let now = Date()
        var initial = StudyState()
        initial.companion = .atlas
        initial.session.startImmediately(at: now)
        _ = try SharedStorage.commitState(initial, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        // While `.pause` awaits entitlement verification outside the lock, a concurrent
        // `.reset` commits a brand-new ready focus session to shared storage.
        let result = await TimerCommandBridge.perform(
            .pause,
            defaults: defaults,
            nowProvider: { now.addingTimeInterval(10) },
            verifyEntitlements: { _ in
                _ = await TimerCommandBridge.perform(
                    .reset,
                    defaults: self.defaults,
                    nowProvider: { now.addingTimeInterval(5) },
                    verifyEntitlements: { _ in Set<String>() },
                    reconcileNotifications: { _, _, _, _ in },
                    syncExtensions: { _, _, _, _ in }
                )
                return Set<String>()
            },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )

        // Pause must observe the post-reset ready state instead of clobbering it back to paused.
        XCTAssertEqual(result.session.status, .ready)
        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey))
        XCTAssertEqual(persisted.session.status, .ready)
    }

    func testColdStartFocusFilterClearPreservesPaidCompanionBackupUntilEntitlementsLoad() async throws {
        var state = StudyState()
        state.companion = .pebble
        defaults.set(try JSONEncoder().encode(state), forKey: SharedStorage.studyStateKey)
        SharedStorage.writeFocusFilterBackup(
            FocusFilterBackup(companion: .atlas, focusMinutes: 40, shortBreakMinutes: 8, soundEnabled: true),
            to: defaults
        )

        let freshPurchases = PurchaseStore(defaults: defaults)
        let coldStudy = StudyStore(purchases: freshPurchases, defaults: defaults)
        XCTAssertFalse(freshPurchases.hasLoadedEntitlements)

        // Synchronous Focus filter clear during cold start must defer restore while backup has paid companion.
        coldStudy.handleExternalCommand(.applyFocusFilter(companion: nil, focusMinutes: nil, shortBreakMinutes: nil, muteSound: nil))
        XCTAssertNotNil(SharedStorage.readFocusFilterBackup(from: defaults), "Backup must remain until entitlements load")

        // Once entitlements finish loading (unowned in test env), reconcile applies the deferred restore safely.
        await freshPurchases.refreshEntitlements()
        coldStudy.reconcileCompanionAccess()
        XCTAssertNil(SharedStorage.readFocusFilterBackup(from: defaults))
        XCTAssertEqual(coldStudy.state.settings.focusMinutes, 40)
        XCTAssertEqual(coldStudy.state.settings.shortBreakMinutes, 8)
        XCTAssertEqual(coldStudy.companion, .mochi)
        coldStudy.background()
    }

    func testResetRightAfterExpiryPreservesCompletedFocusCycleCredit() throws {
        var expired = StudyState()
        expired.settings.soundEnabled = false
        expired.completedInCycle = 1
        expired.session.prepare(.focus, seconds: 60)
        let startedAt = Date()
        expired.session.start(at: startedAt)
        defaults.set(try JSONEncoder().encode(expired), forKey: SharedStorage.studyStateKey)
        study = StudyStore(purchases: PurchaseStore(defaults: defaults), defaults: defaults)

        let afterDeadline = try XCTUnwrap(study.session.deadline).addingTimeInterval(0.2)
        study.reset(at: afterDeadline)
        XCTAssertEqual(study.session.status, .ready)
        XCTAssertEqual(study.state.completedInCycle, 2)
    }

    func testClockModelMarksCompletionFromRunningOnly() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)

        study.handleExternalCommand(.startFocus)
        XCTAssertFalse(study.clock.completedFromRunning)
        let expiry = try XCTUnwrap(study.session.deadline).addingTimeInterval(0.1)
        study.primaryAction(at: expiry)
        XCTAssertEqual(study.session.status, .complete)
        XCTAssertTrue(study.clock.completedFromRunning)

        // Advancing out of complete clears completedFromRunning.
        study.primaryAction(at: expiry.addingTimeInterval(1))
        XCTAssertFalse(study.clock.completedFromRunning)
    }

    func testStartingBreakFromCompleteCancelsCompletionSpeech() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)

        study.handleExternalCommand(.startFocus)
        let expiry = try XCTUnwrap(study.session.deadline).addingTimeInterval(0.1)
        study.primaryAction(at: expiry)
        XCTAssertEqual(study.session.status, .complete)
        // Simulate active completion speech caption.
        study.audio.say("done", companion: study.companion, audible: false)

        // Starting the break cancels lingering completion speech.
        study.primaryAction(at: expiry.addingTimeInterval(1))
        XCTAssertNil(study.audio.caption)
        XCTAssertFalse(study.audio.speaking)
    }

    func testCompanionSpeechDistinguishesPreviewFromRegularSpeech() {
        let regular = CompanionSpeech(id: 1, text: "Great focus!", cue: "done", speaker: .mochi)
        let preview = CompanionSpeech(id: 2, text: "Hello!", cue: "greeting", speaker: .luna, isPreview: true)
        XCTAssertFalse(regular.isPreview)
        XCTAssertTrue(preview.isPreview)
    }

    func testOutOfProcessToggleDuringPreparingPausesInsteadOfStarting() async throws {
        var state = StudyState()
        state.session.beginPreparation()
        _ = try SharedStorage.commitState(state, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        let previousHandler = TimerCommandBridge.liveStoreHandler
        TimerCommandBridge.liveStoreHandler = nil
        defer { TimerCommandBridge.liveStoreHandler = previousHandler }

        let result = await TimerCommandBridge.perform(
            .togglePauseResume,
            defaults: defaults,
            verifyEntitlements: { _ in Set<String>() },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )
        XCTAssertEqual(result.session.status, .preparationPaused)
        XCTAssertNil(result.session.deadline)
    }

    func testBackgroundDoesNotBumpRevisionWhenStateUnchanged() throws {
        let revReady = SharedStorage.currentRevision(in: defaults)
        study.background()
        XCTAssertEqual(SharedStorage.currentRevision(in: defaults), revReady)

        study.foreground()
        study.handleExternalCommand(.startFocus)
        XCTAssertEqual(study.session.status, .running)
        let revRunning = SharedStorage.currentRevision(in: defaults)
        study.background()
        XCTAssertEqual(SharedStorage.currentRevision(in: defaults), revRunning)
    }

    func testDelayedFocusActivationDoesNotOverrideSubsequentDeactivation() async throws {
        var baseline = StudyState()
        baseline.settings.focusMinutes = 25
        baseline.settings.soundEnabled = true
        _ = try SharedStorage.commitState(baseline, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        let freshPurchases = PurchaseStore(defaults: defaults)
        let coldStudy = StudyStore(purchases: freshPurchases, defaults: defaults)
        XCTAssertFalse(freshPurchases.hasLoadedEntitlements)

        // Start a cold-start Focus activation that suspends awaiting StoreKit entitlements.
        let activationTask = Task { @MainActor in
            await coldStudy.handleExternalCommandAsync(
                .applyFocusFilter(companion: .atlas, focusMinutes: 50, shortBreakMinutes: 10, muteSound: true)
            )
        }
        await Task.yield()
        // Before entitlements finish resolving, Focus turns off.
        await coldStudy.handleExternalCommandAsync(
            .applyFocusFilter(companion: nil, focusMinutes: nil, shortBreakMinutes: nil, muteSound: nil)
        )
        _ = await activationTask.value

        XCTAssertEqual(coldStudy.state.settings.focusMinutes, 25)
        XCTAssertTrue(coldStudy.state.settings.soundEnabled)
        XCTAssertEqual(coldStudy.companion, .mochi)
        coldStudy.background()
    }

    func testAppMutationDoesNotClobberNewerExternalReset() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        XCTAssertEqual(study.session.status, .running)

        // Simulate an extension committing Reset directly to defaults between app reads.
        var externalReset = study.state
        externalReset.reset()
        _ = try SharedStorage.commitState(externalReset, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        // App mutation adopts the newer external reset instead of clobbering it back to running.
        study.select(.pip)
        XCTAssertEqual(study.session.status, .ready)
        XCTAssertEqual(study.companion, .pip)
        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(persisted.session.status, .ready)
        XCTAssertEqual(persisted.companion, .pip)
    }

    func testUpdateSettingsMergesFieldChangesWithoutOverwritingExternalFocusDuration() throws {
        var settings = study.state.settings
        settings.focusMinutes = 25
        settings.soundEnabled = true
        study.updateSettings(settings)

        // External Focus Filter updates focusMinutes to 50m on disk before the app edits soundEnabled.
        var external = study.state
        external.updateSettings({
            var s = external.settings
            s.focusMinutes = 50
            return s
        }())
        _ = try SharedStorage.commitState(external, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        // App toggles only soundEnabled from its pre-external copy of settings.
        var local = study.state.settings
        local.soundEnabled = false
        study.updateSettings(local)

        XCTAssertEqual(study.state.settings.focusMinutes, 50)
        XCTAssertFalse(study.state.settings.soundEnabled)
        XCTAssertEqual(study.session.duration, 50 * 60)
    }

    func testSkipBreakDoesNotResetExternallyStartedFocusSession() throws {
        // Put the in-memory store into a break.
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let expiry = try XCTUnwrap(study.session.deadline).addingTimeInterval(0.1)
        study.primaryAction(at: expiry) // settles on .complete
        study.primaryAction(at: expiry.addingTimeInterval(1)) // starts short break
        XCTAssertEqual(study.session.phase, .shortBreak)

        // External process starts a fresh running focus session before the user taps Skip Break.
        var externalFocus = study.state
        externalFocus.startFocus(at: Date())
        _ = try SharedStorage.commitState(externalFocus, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        study.skipBreak()
        XCTAssertEqual(study.session.phase, .focus)
        XCTAssertEqual(study.session.status, .running)
    }

    func testPrimaryActionAtExpiryWithExternalCompanionSwitchSettlesOnComplete() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let expiry = try XCTUnwrap(study.session.deadline).addingTimeInterval(0.1)

        // External companion switch bumps disk revision while timer is still running.
        var external = study.state
        external.companion = .pip
        _ = try SharedStorage.commitState(external, effectiveCompanion: .pip, to: defaults, postNotification: false)

        // Tapping primaryAction right at expiry must settle on .complete (not jump straight into break).
        study.primaryAction(at: expiry)
        XCTAssertEqual(study.session.phase, .focus)
        XCTAssertEqual(study.session.status, .complete)
        XCTAssertEqual(study.companion, .pip)
    }

    func testOutOfProcessResumeAndSetRunningRecoverOrphanedPreparing() async throws {
        let previousHandler = TimerCommandBridge.liveStoreHandler
        TimerCommandBridge.liveStoreHandler = nil
        defer { TimerCommandBridge.liveStoreHandler = previousHandler }

        for command in [TimerExternalCommand.resume, .setRunning(true)] {
            var state = StudyState()
            state.session.beginPreparation()
            _ = try SharedStorage.commitState(state, effectiveCompanion: .mochi, to: defaults, postNotification: false)

            let result = await TimerCommandBridge.perform(
                command,
                defaults: defaults,
                verifyEntitlements: { _ in Set<String>() },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
            XCTAssertEqual(result.session.status, .running)
            XCTAssertNotNil(result.session.deadline)
        }
    }

    func testOutOfProcessDelayedFocusActivationCancelledBySubsequentClear() async throws {
        let previousHandler = TimerCommandBridge.liveStoreHandler
        TimerCommandBridge.liveStoreHandler = nil
        defer { TimerCommandBridge.liveStoreHandler = previousHandler }

        var baseline = StudyState()
        baseline.settings.focusMinutes = 25
        baseline.settings.soundEnabled = true
        _ = try SharedStorage.commitState(baseline, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        var releaseEntitlements: CheckedContinuation<Set<String>, Never>?
        let activationTask = Task {
            await TimerCommandBridge.perform(
                .applyFocusFilter(companion: .atlas, focusMinutes: 50, shortBreakMinutes: 10, muteSound: true),
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releaseEntitlements = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }

        // Wait until activation suspends inside verifyEntitlements.
        while releaseEntitlements == nil {
            await Task.yield()
        }

        // Clear Focus before verifyEntitlements finishes (even with no backup written yet).
        _ = await TimerCommandBridge.perform(
            .applyFocusFilter(companion: nil, focusMinutes: nil, shortBreakMinutes: nil, muteSound: nil),
            defaults: defaults,
            verifyEntitlements: { _ in Set<String>() },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )

        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)
        releaseEntitlements?.resume(returning: Set([atlasProductID]))
        _ = await activationTask.value

        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(persisted.settings.focusMinutes, 25)
        XCTAssertTrue(persisted.settings.soundEnabled)
        XCTAssertEqual(persisted.companion, .mochi)
    }

    func testForegroundRollbackDoesNotRefillWhenWidgetRebasedStaleDiskFirst() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let originalStart = try XCTUnwrap(study.session.deadline).addingTimeInterval(-25 * 60)

        // Advance foreground in-memory clock by 10 minutes (disk still holds 25m remaining).
        let tenMinutesIn = originalStart.addingTimeInterval(10 * 60)
        study.tick(now: tenMinutesIn, audible: false)
        XCTAssertEqual(Int(round(study.session.remaining)), 15 * 60)

        // System clock rolls back 1 hour; widget reads & rebases disk first (from stale 25m).
        let jumpedBack = tenMinutesIn.addingTimeInterval(-3600)
        let widgetSnap = SharedStorage.readNormalizedSnapshot(at: jumpedBack, from: defaults)
        XCTAssertEqual(Int(round(widgetSnap.remaining)), 25 * 60)

        // Foreground tick detects rollback & conflict, clamping back down to ~15m instead of refilling to 25m.
        study.tick(now: jumpedBack, audible: false)
        XCTAssertEqual(study.session.status, .running)
        XCTAssertLessThanOrEqual(study.session.remaining, 15 * 60 + 1)

        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertLessThanOrEqual(persisted.session.remaining, 15 * 60 + 1)
    }

    func testWidgetCompletionStillSettlesPauseOnCompleteInsteadOfStartingBreak() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let expiry = try XCTUnwrap(study.session.deadline).addingTimeInterval(0.2)

        // Widget normalizes and persists completion on disk before foreground processes Darwin notification.
        let snap = SharedStorage.readNormalizedSnapshot(at: expiry, from: defaults)
        XCTAssertEqual(snap.status, .complete)

        // User taps Pause while foreground UI still shows running -> must settle on .focus/.complete, NOT jump into .shortBreak.
        study.primaryAction(at: expiry)
        XCTAssertEqual(study.session.phase, .focus)
        XCTAssertEqual(study.session.status, .complete)
    }

    func testWidgetFirstCompletionStillFiresCompletionCallbacksOnForegroundTick() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let expiry = try XCTUnwrap(study.session.deadline).addingTimeInterval(0.2)

        // Widget persists completion just before foreground's completion tick fires.
        _ = SharedStorage.readNormalizedSnapshot(at: expiry, from: defaults)

        var stateDidChangeCount = 0
        study.onStateDidChange = { _, _ in stateDidChangeCount += 1 }
        study.tick(now: expiry, audible: false)

        XCTAssertEqual(study.session.status, .complete)
        XCTAssertEqual(stateDidChangeCount, 1)
    }

    func testOutOfProcessDelayedCompanionSelectionCannotOverwriteNewerSelection() async throws {
        let previousHandler = TimerCommandBridge.liveStoreHandler
        TimerCommandBridge.liveStoreHandler = nil
        defer { TimerCommandBridge.liveStoreHandler = previousHandler }

        let baseline = StudyState()
        _ = try SharedStorage.commitState(baseline, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        var releaseEntitlements: CheckedContinuation<Set<String>, Never>?
        let paidSelectionTask = Task {
            await TimerCommandBridge.perform(
                .selectCompanion(.atlas),
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releaseEntitlements = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }

        while releaseEntitlements == nil {
            await Task.yield()
        }

        // User selects another available companion before the older paid verification returns.
        _ = await TimerCommandBridge.perform(
            .selectCompanion(.pip),
            defaults: defaults,
            verifyEntitlements: { _ in Set<String>() },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )

        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)
        releaseEntitlements?.resume(returning: Set([atlasProductID]))
        _ = await paidSelectionTask.value

        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(persisted.companion, .pip)
    }

    func testExternalPauseAfterRollbackDoesNotRefillOnForegroundReload() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let originalStart = try XCTUnwrap(study.session.deadline).addingTimeInterval(-25 * 60)

        // Foreground runs 10 minutes (disk still holds 25m).
        let tenMinutesIn = originalStart.addingTimeInterval(10 * 60)
        study.tick(now: tenMinutesIn, audible: false)
        XCTAssertEqual(Int(round(study.session.remaining)), 15 * 60)

        // Clock rolls back 1h; widget normalizes stale 25m, then external pauses 1s later.
        let jumpedBack = tenMinutesIn.addingTimeInterval(-3600)
        _ = SharedStorage.readNormalizedSnapshot(at: jumpedBack, from: defaults)
        var paused = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        paused.session.pause(at: jumpedBack.addingTimeInterval(1))
        _ = try SharedStorage.commitState(paused, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        // Foreground reload clamps the paused session down to ~15m instead of refilling to ~25m.
        study.reloadFromExternalChange()
        XCTAssertEqual(study.session.status, .paused)
        XCTAssertLessThanOrEqual(study.session.remaining, 15 * 60 + 1)
    }

    func testStaleForegroundCompletionTickPreservesExternalPauseResume() throws {
        var settings = study.state.settings
        settings.focusMinutes = 1
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)

        let t0 = try XCTUnwrap(study.session.deadline).addingTimeInterval(-60)
        // Foreground ticks up to +50s (10s remaining).
        study.tick(now: t0.addingTimeInterval(50), audible: false)
        XCTAssertEqual(study.session.status, .running)
        XCTAssertEqual(study.session.remaining, 10, accuracy: 0.05)

        // External widget pauses at +50.1s (9.9s remaining).
        var external = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        external.session.pause(at: t0.addingTimeInterval(50.1))
        _ = try SharedStorage.commitState(external, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        // Intermediate foreground tick at +59s before Darwin observer fires must notice the external
        // revision and adopt `.paused` (9.9s) rather than extrapolating in-memory `remaining` to 1s.
        study.tick(now: t0.addingTimeInterval(59.0), audible: false)
        XCTAssertEqual(study.session.status, .paused)
        XCTAssertEqual(study.session.remaining, 9.9, accuracy: 0.1)

        // External widget resumes at +59.9s (deadline +69.8s).
        external.session.startImmediately(at: t0.addingTimeInterval(59.9))
        _ = try SharedStorage.commitState(external, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        // Foreground reload / tick at +60.0s must keep the resumed session (~9.8s left) with 0 credit.
        study.reloadFromExternalChange(at: t0.addingTimeInterval(60.0), audibleCompletion: false)
        study.tick(now: t0.addingTimeInterval(60.0), audible: false)
        XCTAssertEqual(study.session.status, .running)
        XCTAssertEqual(study.session.remaining, 9.8, accuracy: 0.15)
        XCTAssertEqual(study.state.completedInCycle, 0)

        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(persisted.session.status, .running)
        XCTAssertEqual(persisted.session.remaining, 9.8, accuracy: 0.15)
    }

    func testStalePauseTapAfterExternalPauseDoesNotResume() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let startedAt = try XCTUnwrap(study.session.deadline).addingTimeInterval(-25 * 60)

        // External widget pauses the same running session before the app reloads.
        var external = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        external.session.pause(at: startedAt.addingTimeInterval(5))
        _ = try SharedStorage.commitState(external, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        // User taps the stale Pause button in the foreground: should settle on .paused, not resume.
        study.primaryAction(at: startedAt.addingTimeInterval(6))
        XCTAssertEqual(study.session.status, .paused)
    }

    func testWidgetFirstCompletionAnnouncesOnForegroundReloadOnly() async throws {
        var settings = study.state.settings
        settings.focusMinutes = 1
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let deadline = try XCTUnwrap(study.session.deadline)

        // External widget completes the running session while the app is in the foreground.
        var external = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        _ = external.reconcile(at: deadline.addingTimeInterval(1))
        XCTAssertEqual(external.session.status, .complete)
        _ = try SharedStorage.commitState(external, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        study.reloadFromExternalChange()
        for _ in 0..<10 where study.audio.captionCue == nil {
            await Task.yield()
        }
        XCTAssertEqual(study.session.status, .complete)
        XCTAssertEqual(study.audio.captionCue, "focusComplete")

        // Contrast: returning from background (`foreground()`) stays silent on external completion.
        study.audio.stop()
        study.reset()
        study.handleExternalCommand(.startFocus)
        let secondDeadline = try XCTUnwrap(study.session.deadline)
        study.background()

        var secondExternal = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        _ = secondExternal.reconcile(at: secondDeadline.addingTimeInterval(1))
        _ = try SharedStorage.commitState(secondExternal, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        study.foreground()
        for _ in 0..<5 {
            await Task.yield()
        }
        XCTAssertEqual(study.session.status, .complete)
        XCTAssertNil(study.audio.captionCue)
    }

    func testDelayedFocusFilterDoesNotOverwriteNewerManualCompanion() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        var releaseEntitlements: CheckedContinuation<Set<String>, Never>?
        let filterTask = Task {
            await TimerCommandBridge.perform(
                .applyFocusFilter(companion: .atlas, focusMinutes: 15, shortBreakMinutes: nil, muteSound: true),
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releaseEntitlements = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }

        while releaseEntitlements == nil {
            await Task.yield()
        }

        // User manually picks Pip before the delayed Focus Filter finishes verifying Atlas.
        _ = await TimerCommandBridge.perform(
            .selectCompanion(.pip),
            defaults: defaults,
            verifyEntitlements: { _ in Set<String>() },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )

        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)
        releaseEntitlements?.resume(returning: Set([atlasProductID]))
        _ = await filterTask.value

        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(persisted.companion, .pip)
        XCTAssertEqual(persisted.settings.focusMinutes, 15)
        XCTAssertFalse(persisted.settings.soundEnabled)
        XCTAssertNotNil(SharedStorage.readFocusFilterBackup(from: defaults))
    }

    func testDelayedOutOfProcessResetDoesNotEraseNewerSession() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)

        // Start session A with a paid companion so out-of-process `.reset` awaits entitlement verification.
        var initial = StudyState()
        initial.companion = .atlas
        initial.session.startImmediately(at: Date())
        _ = try SharedStorage.commitState(initial, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        var releaseEntitlements: CheckedContinuation<Set<String>, Never>?
        let resetTask = Task {
            await TimerCommandBridge.perform(
                .reset,
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releaseEntitlements = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }

        while releaseEntitlements == nil {
            await Task.yield()
        }

        // While `.reset` is suspended, a newer focus session B starts via a newer command.
        let newer = await TimerCommandBridge.perform(
            .startFocus,
            defaults: defaults,
            verifyEntitlements: { _ in Set([atlasProductID]) },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )
        let newerSessionID = newer.session.id

        releaseEntitlements?.resume(returning: Set([atlasProductID]))
        _ = await resetTask.value

        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(persisted.session.id, newerSessionID)
        XCTAssertEqual(persisted.session.status, .running)
    }

    func testResetNotificationReconciliationDoesNotWaitOnSuspendedExtensionSync() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        var initial = StudyState()
        initial.session.startImmediately(at: Date())
        initial.session.pause(at: Date())
        _ = try SharedStorage.commitState(initial, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        var releaseResumeSync: CheckedContinuation<Void, Never>?
        let resumeTask = Task {
            await TimerCommandBridge.perform(
                .resume,
                defaults: defaults,
                verifyEntitlements: { _ in Set<String>() },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in
                    await withCheckedContinuation { continuation in
                        releaseResumeSync = continuation
                    }
                }
            )
        }

        while releaseResumeSync == nil {
            await Task.yield()
        }

        var resetNotificationReconciled = false
        let resetTask = Task {
            await TimerCommandBridge.perform(
                .reset,
                defaults: defaults,
                verifyEntitlements: { _ in Set<String>() },
                reconcileNotifications: { state, _, _, _ in
                    if state.session.status == .ready {
                        resetNotificationReconciled = true
                    }
                },
                syncExtensions: { _, _, _, _ in }
            )
        }

        for _ in 0..<40 where !resetNotificationReconciled {
            await Task.yield()
        }
        // Reset's notification cancellation must run while Resume's ActivityKit sync is still suspended.
        XCTAssertTrue(resetNotificationReconciled)

        releaseResumeSync?.resume()
        _ = await resumeTask.value
        _ = await resetTask.value
    }

    func testStalePauseTapAfterExternalResetAdoptsReadyInsteadOfStartingFocus() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let runningID = study.session.id

        // External Reset writes a brand-new `.ready` session (new UUID) before observer fires.
        var external = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        external.reset()
        XCTAssertNotEqual(external.session.id, runningID)
        _ = try SharedStorage.commitState(external, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        // Tapping the stale Pause button must adopt `.ready`, never begin preparation or start focus.
        study.primaryAction()
        XCTAssertEqual(study.session.status, .ready)
        XCTAssertEqual(study.session.id, external.session.id)
    }

    func testInterveningCompanionSelectionStillAnnouncesForegroundCompletion() async throws {
        var settings = study.state.settings
        settings.focusMinutes = 1
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let deadline = try XCTUnwrap(study.session.deadline)

        // Widget completes the running session while the app is foregrounded.
        var external = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        _ = external.reconcile(at: deadline.addingTimeInterval(1))
        XCTAssertEqual(external.session.status, .complete)
        _ = try SharedStorage.commitState(external, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        // User selects Pip BEFORE Darwin observer runs; commitMutation adopts `.complete` and must still announce.
        study.select(.pip)
        study.reloadFromExternalChange()
        study.tick(now: deadline.addingTimeInterval(2), audible: true)
        for _ in 0..<10 where study.audio.captionCue == nil {
            await Task.yield()
        }
        XCTAssertEqual(study.session.status, .complete)
        XCTAssertEqual(study.companion, .pip)
        XCTAssertEqual(study.audio.captionCue, "focusComplete")
    }

    func testStaleEntitlementVerificationDoesNotEraseNewerPaidCompanionSelection() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        var releaseEntitlements: CheckedContinuation<Set<String>, Never>?
        let filterTask = Task {
            await TimerCommandBridge.perform(
                .applyFocusFilter(companion: .atlas, focusMinutes: 20, shortBreakMinutes: nil, muteSound: nil),
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releaseEntitlements = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }

        while releaseEntitlements == nil {
            await Task.yield()
        }

        // User buys Atlas and selects Atlas before the stale verification returns empty ownership.
        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)
        defaults.set([atlasProductID], forKey: SharedStorage.ownedProductsKey)
        _ = await TimerCommandBridge.perform(
            .selectCompanion(.atlas),
            defaults: defaults,
            verifyEntitlements: { _ in Set([atlasProductID]) },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )

        // Release older verification with its original empty ownership snapshot.
        releaseEntitlements?.resume(returning: Set<String>())
        _ = await filterTask.value

        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(persisted.companion, .atlas)
        XCTAssertEqual(persisted.settings.focusMinutes, 20)
    }

    func testDelayedResetAndStartFocusRespectNewerUserActions() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)

        // Part A: Delayed external Reset against `.ready` focus must not wipe a newer Start (same session ID).
        var readyFocus = StudyState()
        readyFocus.companion = .atlas
        let readyID = readyFocus.session.id
        _ = try SharedStorage.commitState(readyFocus, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        var releaseReset: CheckedContinuation<Set<String>, Never>?
        let resetTask = Task {
            await TimerCommandBridge.perform(
                .reset,
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releaseReset = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }
        while releaseReset == nil { await Task.yield() }

        let startedSameID = await TimerCommandBridge.perform(
            .resume,
            defaults: defaults,
            verifyEntitlements: { _ in Set([atlasProductID]) },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )
        XCTAssertEqual(startedSameID.session.id, readyID)

        releaseReset?.resume(returning: Set([atlasProductID]))
        _ = await resetTask.value

        let afterReset = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(afterReset.session.status, .running)
        XCTAssertEqual(afterReset.session.id, readyID)

        // Part B: Delayed external Start Focus during a running break must not override an explicit Reset.
        var runningBreak = StudyState()
        runningBreak.companion = .atlas
        runningBreak.session.prepare(.shortBreak, seconds: 5 * 60)
        runningBreak.session.startImmediately(at: Date())
        _ = try SharedStorage.commitState(runningBreak, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        var releaseStartFocus: CheckedContinuation<Set<String>, Never>?
        let startFocusTask = Task {
            await TimerCommandBridge.perform(
                .startFocus,
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releaseStartFocus = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }
        while releaseStartFocus == nil { await Task.yield() }

        let explicitlyReset = await TimerCommandBridge.perform(
            .reset,
            defaults: defaults,
            verifyEntitlements: { _ in Set([atlasProductID]) },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )
        let resetID = explicitlyReset.session.id

        releaseStartFocus?.resume(returning: Set([atlasProductID]))
        _ = await startFocusTask.value

        let afterStartFocus = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(afterStartFocus.session.status, .ready)
        XCTAssertEqual(afterStartFocus.session.id, resetID)
    }

    func testDelayedExternalToggleAtExpirySettlesOnCompleteInsteadOfLaunchingBreak() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)

        var runningFocus = StudyState()
        runningFocus.companion = .atlas
        runningFocus.settings.focusMinutes = 1
        runningFocus.reset()
        runningFocus.session.startImmediately(at: t0)
        _ = try SharedStorage.commitState(runningFocus, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        // User tapped Pause at +59.0s while still running, then async verification
        // crossed the 60s expiry boundary before commit (+60.1s).
        var callCount = 0
        var releaseToggle: CheckedContinuation<Set<String>, Never>?
        let toggleTask = Task {
            await TimerCommandBridge.perform(
                .togglePauseResume,
                defaults: defaults,
                nowProvider: {
                    callCount += 1
                    return callCount == 1 ? t0.addingTimeInterval(59.0) : t0.addingTimeInterval(60.1)
                },
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releaseToggle = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }
        while releaseToggle == nil { await Task.yield() }

        releaseToggle?.resume(returning: Set([atlasProductID]))
        _ = await toggleTask.value

        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(persisted.session.phase, .focus)
        XCTAssertEqual(persisted.session.status, .complete)
        XCTAssertEqual(persisted.completedInCycle, 1)
    }

    func testWidgetStartAfterExpiryAdvancesToBreakOnFirstTap() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)
        let t0 = Date(timeIntervalSince1970: 1_750_000_000)

        // Part A: Out-of-process widget Start tapped AFTER expiry (+65s) advances immediately on tap 1.
        var expiredFocus = StudyState()
        expiredFocus.companion = .atlas
        expiredFocus.settings.focusMinutes = 1
        expiredFocus.reset()
        expiredFocus.session.startImmediately(at: t0)
        _ = try SharedStorage.commitState(expiredFocus, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        let afterTap = await TimerCommandBridge.perform(
            .togglePauseResume,
            defaults: defaults,
            nowProvider: { t0.addingTimeInterval(65.0) },
            verifyEntitlements: { _ in Set([atlasProductID]) },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )
        XCTAssertEqual(afterTap.session.phase, .shortBreak)
        XCTAssertEqual(afterTap.session.status, .running)
        XCTAssertEqual(afterTap.completedInCycle, 1)

        // Part B: Backgrounded live StudyStore receiving widget Start after expiry advances on tap 1.
        var bgExpired = StudyState()
        bgExpired.settings.focusMinutes = 1
        bgExpired.settings.soundEnabled = false
        bgExpired.reset()
        bgExpired.session.startImmediately(at: Date().addingTimeInterval(-70))
        _ = try SharedStorage.commitState(bgExpired, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        let bgStudy = StudyStore(purchases: PurchaseStore(), defaults: defaults)
        bgStudy.background()
        // Re-commit expired running state on disk as if the timer expired while app was suspended.
        _ = try SharedStorage.commitState(bgExpired, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        let bgResult = bgStudy.handleExternalCommand(.togglePauseResume)
        XCTAssertEqual(bgResult.session.phase, .shortBreak)
        XCTAssertEqual(bgResult.session.status, .running)
        XCTAssertEqual(bgResult.completedInCycle, 1)
    }

    func testResetCancelsNotificationImmediatelyWhileResumeRegistrationSuspended() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        var initial = StudyState()
        initial.session.startImmediately(at: Date())
        initial.session.pause(at: Date())
        _ = try SharedStorage.commitState(initial, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        var releaseResumeAdd: CheckedContinuation<Void, Never>?
        let resumeTask = Task {
            await TimerCommandBridge.perform(
                .resume,
                defaults: defaults,
                verifyEntitlements: { _ in Set<String>() },
                reconcileNotifications: { _, _, _, _ in
                    await withCheckedContinuation { continuation in
                        releaseResumeAdd = continuation
                    }
                },
                syncExtensions: { _, _, _, _ in }
            )
        }
        while releaseResumeAdd == nil { await Task.yield() }

        var resetCancelledImmediately = false
        let resetTask = Task {
            await TimerCommandBridge.perform(
                .reset,
                defaults: defaults,
                verifyEntitlements: { _ in Set<String>() },
                reconcileNotifications: { state, _, _, _ in
                    if state.session.status == .ready {
                        resetCancelledImmediately = true
                    }
                },
                syncExtensions: { _, _, _, _ in }
            )
        }

        for _ in 0..<40 where !resetCancelledImmediately {
            await Task.yield()
        }
        // Reset must cancel pending reminders immediately without waiting for Resume's `center.add`.
        XCTAssertTrue(resetCancelledImmediately)

        releaseResumeAdd?.resume()
        _ = await resumeTask.value
        _ = await resetTask.value
    }

    func testStalePrimaryActionsAdoptReplacementSessionsWithoutMutatingThem() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)

        // Case A: Paused focus + external Reset + stale "Keep going" tap must adopt `.ready`, NOT start preparing.
        study.handleExternalCommand(.startFocus)
        study.handleExternalCommand(.pause)
        XCTAssertEqual(study.session.status, .paused)

        var externalReset = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        externalReset.reset()
        _ = try SharedStorage.commitState(externalReset, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        study.primaryAction()
        XCTAssertEqual(study.session.id, externalReset.session.id)
        XCTAssertEqual(study.session.status, .ready)

        // Case B: Running short break + external Start Focus + stale "Pause" tap must adopt running focus, NOT pause it.
        study.handleExternalCommand(.startFocus)
        let expiry = try XCTUnwrap(study.session.deadline).addingTimeInterval(0.1)
        study.primaryAction(at: expiry) // settles on .complete
        study.primaryAction(at: expiry.addingTimeInterval(1)) // starts running short break
        XCTAssertEqual(study.session.phase, .shortBreak)
        XCTAssertEqual(study.session.status, .running)

        var externalFocus = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        externalFocus.startFocus(at: Date())
        _ = try SharedStorage.commitState(externalFocus, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        study.primaryAction()
        XCTAssertEqual(study.session.id, externalFocus.session.id)
        XCTAssertEqual(study.session.phase, .focus)
        XCTAssertEqual(study.session.status, .running)
    }

    func testShortExternalResumeCompletingBeforeObserverStillAnnouncesForegroundCompletion() async throws {
        var settings = study.state.settings
        settings.focusMinutes = 1
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let startedAt = try XCTUnwrap(study.session.deadline).addingTimeInterval(-60)

        // Pause in foreground with 0.1s remaining.
        study.primaryAction(at: startedAt.addingTimeInterval(59.9))
        XCTAssertEqual(study.session.status, .paused)
        XCTAssertEqual(study.session.remaining, 0.1, accuracy: 0.02)

        // External widget resumes at +60.0s; observer runs 0.2s later (+60.2s) after completion.
        var external = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        external.session.startImmediately(at: startedAt.addingTimeInterval(60.0))
        _ = try SharedStorage.commitState(external, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        study.reloadFromExternalChange(at: startedAt.addingTimeInterval(60.2), audibleCompletion: true)
        for _ in 0..<10 where study.audio.captionCue == nil {
            await Task.yield()
        }
        XCTAssertEqual(study.session.status, .complete)
        XCTAssertEqual(study.state.completedInCycle, 1)
        XCTAssertEqual(study.audio.captionCue, "focusComplete")
    }

    func testStaleTimerPauseCapturingPreCommitCompanionGenerationPreservesVerifiedAtlas() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)
        let junProductID = try XCTUnwrap(Companion.jun.pack?.productID)

        // Start running with an owned paid companion (Jun) so external Pause also runs verifyEntitlements.
        var initial = StudyState()
        initial.companion = .jun
        initial.session.startImmediately(at: Date())
        _ = try SharedStorage.commitState(initial, effectiveCompanion: .jun, to: defaults, postNotification: false)

        var releaseSelectAtlas: CheckedContinuation<Set<String>, Never>?
        let selectTask = Task {
            await TimerCommandBridge.perform(
                .selectCompanion(.atlas),
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releaseSelectAtlas = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }
        while releaseSelectAtlas == nil { await Task.yield() }

        // Pause starts AFTER selectCompanion's initiation preflight, capturing the same pre-commit revision.
        var releasePause: CheckedContinuation<Set<String>, Never>?
        let pauseTask = Task {
            await TimerCommandBridge.perform(
                .pause,
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releasePause = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }
        while releasePause == nil { await Task.yield() }

        // Atlas commits with verified ownership FIRST.
        releaseSelectAtlas?.resume(returning: Set([junProductID, atlasProductID]))
        _ = await selectTask.value
        let afterSelect = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(afterSelect.companion, .atlas)

        // Pause releases with its stale ownership snapshot excluding Atlas -> must preserve Atlas!
        releasePause?.resume(returning: Set([junProductID]))
        _ = await pauseTask.value

        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(persisted.session.status, .paused)
        XCTAssertEqual(persisted.companion, .atlas)
    }

    func testRejectedUnownedCompanionSelectionDoesNotDestroyFocusRestoration() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)

        // Start with owned Atlas, then activate a Focus Filter overriding to Mochi.
        var initial = StudyState()
        initial.companion = .atlas
        _ = try SharedStorage.commitState(initial, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        _ = await TimerCommandBridge.perform(
            .applyFocusFilter(companion: .mochi, focusMinutes: 45, shortBreakMinutes: nil, muteSound: nil),
            defaults: defaults,
            verifyEntitlements: { _ in Set([atlasProductID]) },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )

        // Begin Focus deactivation and suspend verification.
        var releaseDeactivate: CheckedContinuation<Set<String>, Never>?
        let deactivateTask = Task {
            await TimerCommandBridge.perform(
                .applyFocusFilter(companion: nil, focusMinutes: nil, shortBreakMinutes: nil, muteSound: nil),
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releaseDeactivate = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }
        while releaseDeactivate == nil { await Task.yield() }

        // While Focus deactivation is suspended, an unowned paid companion selection is attempted and rejected.
        _ = await TimerCommandBridge.perform(
            .selectCompanion(.jun),
            defaults: defaults,
            verifyEntitlements: { _ in Set([atlasProductID]) },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )

        // Release Focus deactivation -> must still restore Atlas!
        releaseDeactivate?.resume(returning: Set([atlasProductID]))
        _ = await deactivateTask.value

        let persisted = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(persisted.companion, .atlas)
        XCTAssertEqual(persisted.settings.focusMinutes, 25)
    }

    func testTimerCommandGenerationOrderingHandlesConcurrentCommandsAndAutoLeadIn() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)

        // Part A: Older Pause + newer Reset both suspended; Pause released first -> Reset must still win (`.ready`).
        var running = StudyState()
        running.companion = .atlas
        running.session.startImmediately(at: Date())
        _ = try SharedStorage.commitState(running, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        var releasePause: CheckedContinuation<Set<String>, Never>?
        let pauseTask = Task {
            await TimerCommandBridge.perform(
                .pause,
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releasePause = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }
        while releasePause == nil { await Task.yield() }

        var releaseReset: CheckedContinuation<Set<String>, Never>?
        let resetTask = Task {
            await TimerCommandBridge.perform(
                .reset,
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releaseReset = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }
        while releaseReset == nil { await Task.yield() }

        // Release older Pause FIRST — it must see it was superseded by Reset's generation token.
        releasePause?.resume(returning: Set([atlasProductID]))
        _ = await pauseTask.value
        let afterStalePause = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(afterStalePause.session.status, .running)

        releaseReset?.resume(returning: Set([atlasProductID]))
        _ = await resetTask.value
        let afterReset = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(afterReset.session.status, .ready)

        // Part B: Older Reset suspended during `.preparing`; user pauses & restarts `.preparing` -> Reset aborts.
        var preparing = StudyState()
        preparing.companion = .atlas
        preparing.session.beginPreparation()
        _ = try SharedStorage.commitState(preparing, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        var releasePrepReset: CheckedContinuation<Set<String>, Never>?
        let prepResetTask = Task {
            await TimerCommandBridge.perform(
                .reset,
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releasePrepReset = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }
        while releasePrepReset == nil { await Task.yield() }

        // User pauses preparation and restarts preparation in the app (returns to same session ID & `.preparing`).
        study.reloadFromExternalChange()
        XCTAssertEqual(study.session.status, .preparing)
        study.primaryAction() // -> .preparationPaused (bumps timer command generation)
        XCTAssertEqual(study.session.status, .preparationPaused)
        study.primaryAction() // -> .preparing (bumps timer command generation)
        XCTAssertEqual(study.session.status, .preparing)

        releasePrepReset?.resume(returning: Set([atlasProductID]))
        _ = await prepResetTask.value
        let afterPrepReset = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(afterPrepReset.session.status, .preparing)

        // Part C: Pause suspended during `.preparing`; automatic lead-in finishes (`.preparing` -> `.running`)
        // WITHOUT bumping timer command generation -> Pause still pauses the `.running` session!
        var autoPrep = StudyState()
        autoPrep.companion = .atlas
        autoPrep.session.beginPreparation()
        _ = try SharedStorage.commitState(autoPrep, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        var releasePrepPause: CheckedContinuation<Set<String>, Never>?
        let prepPauseTask = Task {
            await TimerCommandBridge.perform(
                .pause,
                defaults: defaults,
                verifyEntitlements: { _ in
                    await withCheckedContinuation { continuation in
                        releasePrepPause = continuation
                    }
                },
                reconcileNotifications: { _, _, _, _ in },
                syncExtensions: { _, _, _, _ in }
            )
        }
        while releasePrepPause == nil { await Task.yield() }

        // Simulate automatic 3-2-1 lead-in finishing (does not bump timerCommandGenerationKey).
        var autoRunning = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        autoRunning.session.finishPreparation(at: Date())
        _ = try SharedStorage.commitState(autoRunning, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        releasePrepPause?.resume(returning: Set([atlasProductID]))
        _ = await prepPauseTask.value
        let afterPrepPause = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        XCTAssertEqual(afterPrepPause.session.status, .paused)
    }

    func testForegroundTickLinearizesAgainstInFlightExternalPauseTransaction() throws {
        var settings = study.state.settings
        settings.focusMinutes = 1
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)

        let t0 = try XCTUnwrap(study.session.deadline).addingTimeInterval(-60)
        // Foreground ticks up to +50s (10s remaining).
        study.tick(now: t0.addingTimeInterval(50), audible: false)
        XCTAssertEqual(study.session.remaining, 10, accuracy: 0.05)

        // Hold the storage transaction on a background thread while pausing at +50.1s,
        // delaying publication of `stateRevisionKey` until after `study.tick(now: +59s)` starts.
        let lockAcquired = DispatchSemaphore(value: 0)
        let pauseDone = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInitiated).async { [suite] in
            guard let externalDefaults = UserDefaults(suiteName: suite) else {
                XCTFail("Couldn't open external defaults suite")
                return
            }
            _ = try? SharedStorage.transactState(in: externalDefaults, recoverPreparing: false, postNotification: false) { state, _ in
                lockAcquired.signal()
                Thread.sleep(forTimeInterval: 0.08)
                state.session.pause(at: t0.addingTimeInterval(50.1))
                return (state.companion, true)
            }
            pauseDone.signal()
        }

        XCTAssertEqual(lockAcquired.wait(timeout: .now() + 2), .success)
        // Must block on the storage transaction rather than extrapolating `remaining` to 1s.
        study.tick(now: t0.addingTimeInterval(59.0), audible: false)
        XCTAssertEqual(pauseDone.wait(timeout: .now() + 2), .success)
        XCTAssertEqual(study.session.status, .paused)
        XCTAssertEqual(study.session.remaining, 9.9, accuracy: 0.1)

        // Externally resume at +59.9s (deadline +69.8s), then tick at +60.0s and +61.1s.
        _ = try SharedStorage.transactState(in: defaults, recoverPreparing: false, postNotification: false) { state, _ in
            state.session.startImmediately(at: t0.addingTimeInterval(59.9))
            return (state.companion, true)
        }
        study.reloadFromExternalChange(at: t0.addingTimeInterval(60.0), audibleCompletion: false)
        study.tick(now: t0.addingTimeInterval(61.1), audible: false)
        XCTAssertEqual(study.session.status, .running)
        XCTAssertEqual(study.session.remaining, 8.7, accuracy: 0.15)
        XCTAssertEqual(study.state.completedInCycle, 0)
    }

    func testForegroundTickWaitingBehindExternalResumeDoesNotRebaseDeadlineEarlier() throws {
        var settings = study.state.settings
        settings.focusMinutes = 1
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)

        let t0 = try XCTUnwrap(study.session.deadline).addingTimeInterval(-60)
        study.tick(now: t0.addingTimeInterval(50), audible: false)

        // External widget pauses at +50.1s (9.9s remaining), then resumes at +59.9s (deadline +69.8s).
        var external = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        external.session.pause(at: t0.addingTimeInterval(50.1))
        external.session.startImmediately(at: t0.addingTimeInterval(59.9))
        _ = try SharedStorage.commitState(external, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        // Foreground tick with an earlier pre-Resume timestamp (+51.0s) must NOT treat +69.8s as a clock rollback.
        study.tick(now: t0.addingTimeInterval(51.0), audible: false)
        XCTAssertEqual(study.session.status, .running)
        XCTAssertEqual(study.session.deadline, t0.addingTimeInterval(69.8))
        XCTAssertEqual(study.state.completedInCycle, 0)

        study.tick(now: t0.addingTimeInterval(61.1), audible: false)
        XCTAssertEqual(study.session.status, .running)
        XCTAssertEqual(study.session.remaining, 8.7, accuracy: 0.15)
        XCTAssertEqual(study.state.completedInCycle, 0)
    }

    func testStaleKeepGoingOnExternallyCompletedPausedSessionSettlesAndAnnouncesOnce() async throws {
        var settings = study.state.settings
        settings.focusMinutes = 1
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let startedAt = try XCTUnwrap(study.session.deadline).addingTimeInterval(-60)

        // Pause in foreground with 0.1s remaining.
        study.primaryAction(at: startedAt.addingTimeInterval(59.9))
        XCTAssertEqual(study.session.status, .paused)

        // External widget resumes and completes the same session before foreground observer runs.
        var external = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        external.session.startImmediately(at: startedAt.addingTimeInterval(60.0))
        _ = external.reconcile(at: startedAt.addingTimeInterval(60.2))
        XCTAssertEqual(external.session.status, .complete)
        _ = try SharedStorage.commitState(external, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        // Tapping stale "Keep going" must settle on `.focus/.complete` and announce once, NOT launch a break.
        study.primaryAction(at: startedAt.addingTimeInterval(60.3))
        for _ in 0..<10 where study.audio.captionCue == nil {
            await Task.yield()
        }
        XCTAssertEqual(study.session.phase, .focus)
        XCTAssertEqual(study.session.status, .complete)
        XCTAssertEqual(study.state.completedInCycle, 1)
        XCTAssertEqual(study.audio.captionCue, "focusComplete")
    }

    func testStaleSlideToResetDoesNotDestroyReplacementSession() throws {
        var settings = study.state.settings
        settings.soundEnabled = false
        study.updateSettings(settings)
        study.handleExternalCommand(.startFocus)
        let expiry = try XCTUnwrap(study.session.deadline).addingTimeInterval(0.1)
        study.primaryAction(at: expiry)
        study.primaryAction(at: expiry.addingTimeInterval(1))
        XCTAssertEqual(study.session.phase, .shortBreak)

        // External Start Focus replaces the break before the user finishes sliding to reset.
        var externalFocus = StudyState.restore(defaults.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
        externalFocus.startFocus(at: Date())
        _ = try SharedStorage.commitState(externalFocus, effectiveCompanion: .mochi, to: defaults, postNotification: false)

        study.reset()
        XCTAssertEqual(study.session.id, externalFocus.session.id)
        XCTAssertEqual(study.session.phase, .focus)
        XCTAssertEqual(study.session.status, .running)
    }

    func testSwitchingFocusToUnavailableCompanionRestoresBaselineInsteadOfLeakingPriorFilter() async throws {
        TimerCommandBridge.liveStoreHandler = nil
        let atlasProductID = try XCTUnwrap(Companion.atlas.pack?.productID)

        var initial = StudyState()
        initial.companion = .atlas
        _ = try SharedStorage.commitState(initial, effectiveCompanion: .atlas, to: defaults, postNotification: false)

        // Activate Focus A with Pip and 45m.
        _ = await TimerCommandBridge.perform(
            .applyFocusFilter(companion: .pip, focusMinutes: 45, shortBreakMinutes: nil, muteSound: nil),
            defaults: defaults,
            verifyEntitlements: { _ in Set([atlasProductID]) },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )

        // Switch directly to Focus B requesting unowned Jun and 30m -> must restore baseline Atlas, not leak Pip.
        let afterSwitch = await TimerCommandBridge.perform(
            .applyFocusFilter(companion: .jun, focusMinutes: 30, shortBreakMinutes: nil, muteSound: nil),
            defaults: defaults,
            verifyEntitlements: { _ in Set([atlasProductID]) },
            reconcileNotifications: { _, _, _, _ in },
            syncExtensions: { _, _, _, _ in }
        )
        XCTAssertEqual(afterSwitch.companion, .atlas)
        XCTAssertEqual(afterSwitch.settings.focusMinutes, 30)
    }
}

@MainActor
private final class TextSizeProbe: ObservableObject {
    @Published var value: DynamicTypeSize = .large
}

private struct TextSizeProbeView: View {
    @ObservedObject var sizes: TextSizeProbe
    var previewTabletop = false
    var body: some View { StudyView(previewTabletop: previewTabletop).environment(\.dynamicTypeSize, sizes.value) }
}
