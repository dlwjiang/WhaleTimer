import Foundation
import Testing
@testable import BankeCore

private let start = Date(timeIntervalSince1970: 1_800_000_000)

@Test(arguments: 0..<8)
func legacyAudioStatesCollapseToMasterSwitch(bits: Int) throws {
    let master = bits & 1 != 0, effects = bits & 2 != 0, voices = bits & 4 != 0
    let data = try JSONSerialization.data(withJSONObject: [
        "soundEnabled": master, "effectsEnabled": effects, "voicesEnabled": voices
    ])
    let settings = try JSONDecoder().decode(TimerSettings.self, from: data)
    #expect(settings.soundEnabled == master)
    let saved = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(settings)) as? [String: Any])
    #expect(saved["effectsEnabled"] == nil)
    #expect(saved["voicesEnabled"] == nil)
}

@Test func keepAwakeDefaultsOnAndPreservesAnExplicitOptOut() throws {
    #expect(TimerSettings().keepAwake)
    #expect(try JSONDecoder().decode(TimerSettings.self, from: Data("{}".utf8)).keepAwake)
    let settings = try JSONDecoder().decode(TimerSettings.self, from: Data(#"{"keepAwake":false}"#.utf8))
    #expect(!settings.keepAwake)
}

@Test func durationEntryAcceptsLocalizedDigitsAndBoundsPastedValues() {
    #expect(TimerDurationInput.minutes(" 25 ", in: 1...180) == 25)
    #expect(TimerDurationInput.minutes("٢٥", in: 1...180) == 25)
    #expect(TimerDurationInput.minutes("５０", in: 1...180) == 50)
    #expect(TimerDurationInput.minutes("0", in: 1...180) == 1)
    for limit in [60, 90, 180] {
        #expect(TimerDurationInput.minutes("999999999999999999999999999", in: 1...limit) == limit)
    }
    for invalid in ["", " ", "-1", "1.5", "hello", "25 minutes"] {
        #expect(TimerDurationInput.minutes(invalid, in: 1...180) == nil)
    }
}

@Test func durationDraftsAllowClearingButRejectLettersAndAmbiguousNumbers() {
    for accepted in ["", "0", "25", "180", "٢٥", "５０", "999999999999999999999"] {
        #expect(TimerDurationInput.acceptsDraft(accepted))
    }
    for rejected in ["a", "25a", "25 min", "1.5", "1,5", "-5", "+5", "1e2", "²", "½", "\n"] {
        #expect(!TimerDurationInput.acceptsDraft(rejected))
    }
}

@Test func countdownAnimatesOnlyOneTimelySecondIncludingMinuteRollover() {
    #expect(CountdownTransition.shouldAnimate(from: 60, to: 59, elapsed: 1))
    #expect(CountdownTransition.shouldAnimate(from: 1, to: 0, elapsed: 1))
    #expect(!CountdownTransition.shouldAnimate(from: nil, to: 1500, elapsed: 1))
    #expect(!CountdownTransition.shouldAnimate(from: 60, to: 55, elapsed: 5))
    #expect(!CountdownTransition.shouldAnimate(from: 60, to: 59, elapsed: 5))
    #expect(!CountdownTransition.shouldAnimate(from: 60, to: 59, elapsed: 0.1))
    #expect(!CountdownTransition.shouldAnimate(from: 60, to: 1500, elapsed: 1))
}

@Test func lateWakeCompletesOnlyOneFocusAndRestoresExactlyOnce() throws {
    var state = StudyState()
    state.session.start(at: start)
    let data = try JSONEncoder().encode(state)
    var restored = StudyState.restore(data)
    let completedNow = restored.reconcile(at: start.addingTimeInterval(86_400))
    #expect(completedNow)
    #expect(restored.session.status == .complete)
    #expect(restored.completedInCycle == 1)
    #expect(restored.session.completedAt == start.addingTimeInterval(1500))
    let completed = try JSONEncoder().encode(restored)
    restored = StudyState.restore(completed)
    let completedAgain = restored.reconcile(at: start.addingTimeInterval(172_800))
    #expect(!completedAgain)
    #expect(restored.completedInCycle == 1)
}

@Test func pauseResumePreservesTimeAcrossRelaunch() throws {
    var state = StudyState()
    state.session.start(at: start)
    state.session.pause(at: start.addingTimeInterval(90))
    var restored = StudyState.restore(try JSONEncoder().encode(state))
    #expect(restored.session.remaining == 1410)
    restored.reconcile(at: start.addingTimeInterval(10_000))
    #expect(restored.session.remaining == 1410)
    restored.session.start(at: start.addingTimeInterval(10_000))
    restored.reconcile(at: start.addingTimeInterval(10_010))
    #expect(restored.session.remaining == 1400)
}

@Test func backwardsClockNeverRefillsTimer() {
    var session = FocusSession()
    session.start(at: start)
    session.reconcile(at: start.addingTimeInterval(200))
    session.reconcile(at: start.addingTimeInterval(100))
    #expect(session.remaining == 1300)
    #expect(session.deadline == start.addingTimeInterval(1400))
    // Continues counting down immediately from the adjusted wall clock instead of freezing.
    session.reconcile(at: start.addingTimeInterval(101))
    #expect(session.remaining == 1299)
}

@Test func halfSecondRefreshesAdvanceDisplayedSecondsAtRealTimeRate() {
    var session = FocusSession()
    session.start(at: start)
    // The UI polls twice a second, at an arbitrary offset from session start.
    for sample in 0..<120 {
        let elapsed = 0.125 + Double(sample) * 0.5
        session.reconcile(at: start.addingTimeInterval(elapsed))
        #expect(Int(ceil(session.remaining)) == 1500 - Int(floor(elapsed)))
        #expect(session.deadline == start.addingTimeInterval(1500))
    }
    // Delayed rendering catches up to the deadline without replaying UI ticks.
    session.reconcile(at: start.addingTimeInterval(73.25))
    #expect(Int(ceil(session.remaining)) == 1427)
}

@Test func fourCompletedFocusSessionsEarnLongBreak() {
    var state = StudyState()
    for cycle in 1...4 {
        state.session.start(at: start)
        state.reconcile(at: start.addingTimeInterval(2000))
        #expect(state.completedInCycle == cycle)
        state.advance()
        #expect(state.session.phase == (cycle == 4 ? .longBreak : .shortBreak))
        #expect(state.session.status == .ready)
        state.session.start(at: start)
        state.reconcile(at: start.addingTimeInterval(2000))
        state.advance()
    }
    #expect(state.completedInCycle == 0)
    #expect(state.session.phase == .focus)
}

@Test func resetAndCompanionChangesNeverGrantFocusCredit() {
    var state = StudyState()
    state.session.start(at: start)
    state.reconcile(at: start.addingTimeInterval(500))
    let deadline = state.session.deadline
    state.companion = .pip
    #expect(state.session.deadline == deadline)
    state.reset()
    #expect(state.session.status == .ready)
    #expect(state.completedInCycle == 0)
}

@Test func pauseOnDeadlineStillCreditsSessionThroughState() {
    var state = StudyState()
    state.session.start(at: start)
    state.reconcile(at: start.addingTimeInterval(1500))
    state.session.pause(at: start.addingTimeInterval(1500))
    #expect(state.completedInCycle == 1)
    #expect(state.session.status == .complete)
}

@Test func invalidStorageAndDurationsRecover() {
    #expect(StudyState.restore(Data("bad json".utf8)).session.status == .ready)
    var session = FocusSession()
    session.prepare(.focus, seconds: .infinity)
    #expect(session.duration == 1500)
    session.prepare(.focus, seconds: -10)
    #expect(session.duration == 1)
    #expect(session.isValid)
}

@Test func skipLongBreakStartsAFreshCycle() {
    var state = StudyState()
    state.completedInCycle = 4
    state.session.prepare(.longBreak, seconds: 900)
    state.reset()
    #expect(state.completedInCycle == 0)
    state.session.start(at: start)
    state.reconcile(at: start.addingTimeInterval(1500))
    #expect(state.nextPhase == .shortBreak)
}

@Test func completionTimestampUsesDeadlineRatherThanReopenTime() {
    var state = StudyState()
    state.session.start(at: start)
    state.reconcile(at: start.addingTimeInterval(172_800))
    #expect(state.session.completedAt == start.addingTimeInterval(1500))
    #expect(state.completedInCycle == 1)
}

@Test func invalidStoredSettingsRecoverToUsableDefaults() throws {
    var state = StudyState()
    state.settings.focusMinutes = -100
    let restored = StudyState.restore(try JSONEncoder().encode(state))
    #expect(restored.settings.focusMinutes == 25)
}

@Test func legacyJournalAndIntentionRestoreTimerWithoutKeepingRemovedInputs() throws {
    var state = StudyState()
    state.companion = .pip
    state.completedInCycle = 3
    state.session.start(at: start)
    state.session.pause(at: start.addingTimeInterval(90))
    let data = try JSONEncoder().encode(state)
    var legacy = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    legacy["intention"] = "Read a chapter"
    legacy["records"] = [["id": UUID().uuidString, "finishedAt": 800_000_000,
                           "seconds": 1500, "companion": "pip", "intention": "Earlier session"]]
    var restored = StudyState.restore(try JSONSerialization.data(withJSONObject: legacy))
    #expect(restored.session == state.session)
    #expect(restored.companion == .pip)
    #expect(restored.completedInCycle == 3)
    let saved = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(restored)) as? [String: Any])
    #expect(saved["records"] == nil)
    #expect(saved["intention"] == nil)
    restored.session.start(at: start.addingTimeInterval(100))
    restored.reconcile(at: start.addingTimeInterval(2000))
    #expect(restored.completedInCycle == 4)
    #expect(restored.nextPhase == .longBreak)
}

@Test(arguments: [true, false], [true, false])
func breakTogglesControlTwoCompleteCycles(short: Bool, long: Bool) throws {
    var state = StudyState()
    state.settings.shortBreaksEnabled = short
    state.settings.longBreaksEnabled = long
    for _ in 0..<2 {
        for count in 1...4 {
            #expect(state.session.phase == .focus)
            state.session.start(at: start)
            state.reconcile(at: start.addingTimeInterval(2000))
            #expect(state.completedInCycle == count)
            let expected: SessionPhase = count == 4 && long ? .longBreak : short ? .shortBreak : .focus
            #expect(state.nextPhase == expected)
            // Settings and the pending choice survive relaunch.
            state = StudyState.restore(try JSONEncoder().encode(state))
            #expect(state.nextPhase == expected)
            state.advance()
            #expect(state.session.phase == expected)
            #expect(state.session.status == .ready)
            if expected != .focus {
                state.session.start(at: start)
                state.reconcile(at: start.addingTimeInterval(6000))
                state.advance()
            }
        }
        #expect(state.completedInCycle == 0)
    }
}

@Test func togglingBreaksPreservesActiveSessionAndUpdatesPendingChoice() {
    var state = StudyState()
    state.session.start(at: start)
    let running = state.session
    var settings = state.settings
    settings.shortBreaksEnabled = false
    settings.longBreaksEnabled = false
    state.updateSettings(settings)
    #expect(state.session == running)
    state.reconcile(at: start.addingTimeInterval(2000))
    #expect(state.nextPhase == .focus)
    settings.shortBreaksEnabled = true
    state.updateSettings(settings)
    #expect(state.nextPhase == .shortBreak)
    state.advance()
    state.session.start(at: start)
    state.session.pause(at: start.addingTimeInterval(40))
    let paused = state.session
    settings.shortBreaksEnabled = false
    state.updateSettings(settings)
    #expect(state.session == paused)
}

@Test func disablingAnUnstartedBreakReturnsToFocus() {
    var state = StudyState()
    state.completedInCycle = 4
    state.session.prepare(.longBreak, seconds: 900)
    var settings = state.settings
    settings.longBreaksEnabled = false
    state.updateSettings(settings)
    #expect(state.session.phase == .focus)
    #expect(state.session.status == .ready)
    #expect(state.completedInCycle == 0)
}

@Test func settingsUpdateAppliesDuringPreparationPaused() {
    var state = StudyState()
    state.session.beginPreparation()
    state.session.pause(at: start)
    #expect(state.session.status == .preparationPaused)
    var settings = state.settings
    settings.focusMinutes = 40
    state.updateSettings(settings)
    #expect(state.session.duration == 40 * 60)
    #expect(state.session.remaining == 40 * 60)
}

@Test func appearanceModeRoundTripsAndDefaultsForLegacyPayloads() throws {
    let legacy = try JSONDecoder().decode(TimerSettings.self, from: Data(#"{"focusMinutes":25}"#.utf8))
    #expect(legacy.appearanceMode == .system)
    var dark = TimerSettings()
    dark.appearanceMode = .dark
    let decoded = try JSONDecoder().decode(TimerSettings.self, from: try JSONEncoder().encode(dark))
    #expect(decoded.appearanceMode == .dark)
}

@Test func restoreSanitizesOutOfRangeSettingsWithoutWipingCompanion() throws {
    var state = StudyState()
    state.companion = .atlas
    state.completedInCycle = 3
    state.settings.focusMinutes = 999
    let restored = StudyState.restore(try JSONEncoder().encode(state))
    #expect(restored.settings.focusMinutes == 25)
    #expect(restored.companion == .atlas)
    #expect(restored.completedInCycle == 3)
}

@Test func widgetSnapshotTracksEffectiveRemainingAndProgress() {
    let deadline = start.addingTimeInterval(1500)
    let snapshot = TimerWidgetSnapshot(
        phase: .focus,
        status: .running,
        companion: .mochi,
        duration: 1500,
        remaining: 1500,
        deadline: deadline,
        completedInCycle: 1,
        updatedAt: start
    )
    #expect(snapshot.effectiveRemaining(at: start.addingTimeInterval(300)) == 1200)
    #expect(abs(snapshot.effectiveProgress(at: start.addingTimeInterval(750)) - 0.5) < 0.0001)
    #expect(snapshot.effectiveRemaining(at: start.addingTimeInterval(2000)) == 0)
    #expect(snapshot.effectiveProgress(at: start.addingTimeInterval(2000)) == 1)

    let normalized = snapshot.normalized(at: start.addingTimeInterval(2000))
    #expect(normalized.status == .complete)
    #expect(normalized.remaining == 0)
    #expect(normalized.deadline == nil)
    #expect(normalized.completedInCycle == 2)
}

@Test func startImmediatelyStartsInterruptedPreparation() {
    var session = FocusSession()
    session.beginPreparation()
    session.pause(at: start)
    #expect(session.status == .preparationPaused)
    session.startImmediately(at: start.addingTimeInterval(5))
    #expect(session.status == .running)
    #expect(session.deadline == start.addingTimeInterval(1505))
}

@Test func legacyMigrationPreservesPriorStateEvenIfExtensionWroteFirst() throws {
    let legacySuite = "BankeCoreTests.legacy.\(UUID().uuidString)"
    let groupSuite = "BankeCoreTests.group.\(UUID().uuidString)"
    let legacy = try #require(UserDefaults(suiteName: legacySuite))
    let group = try #require(UserDefaults(suiteName: groupSuite))
    defer {
        legacy.removePersistentDomain(forName: legacySuite)
        group.removePersistentDomain(forName: groupSuite)
    }

    var preUpgrade = StudyState()
    preUpgrade.companion = .atlas
    preUpgrade.completedInCycle = 3
    preUpgrade.settings.focusMinutes = 50
    preUpgrade.session.prepare(.focus, seconds: 50 * 60)
    legacy.set(try JSONEncoder().encode(preUpgrade), forKey: SharedStorage.studyStateKey)
    legacy.set("ja", forKey: L10n.preferenceKey)

    // Simulate an extension running first after upgrade and writing a default ready state.
    let freshFromExtension = StudyState()
    _ = try SharedStorage.commitState(freshFromExtension, effectiveCompanion: .mochi, to: group, postNotification: false)

    // Host app launches for the first time after upgrade.
    SharedStorage.migrateLegacyDataIfNeeded(from: legacy, into: group)
    let migrated = StudyState.restore(group.data(forKey: SharedStorage.studyStateKey))
    #expect(migrated.companion == .atlas)
    #expect(migrated.completedInCycle == 3)
    #expect(migrated.settings.focusMinutes == 50)
    #expect(group.string(forKey: L10n.preferenceKey) == "ja")
    #expect(group.bool(forKey: SharedStorage.legacyMigrationCompletedKey))
}

@Test func restoreWithRepairFlagDistinguishesCleanPayloadsFromRepairs() throws {
    let missing = StudyState.restoreWithRepairFlag(nil)
    #expect(missing.repaired)

    let corrupt = StudyState.restoreWithRepairFlag(Data("not json".utf8))
    #expect(corrupt.repaired)

    var clean = StudyState()
    clean.companion = .jun
    clean.settings.focusMinutes = 30
    clean.session.prepare(.focus, seconds: 30 * 60)
    let cleanData = try JSONEncoder().encode(clean)
    let restoredClean = StudyState.restoreWithRepairFlag(cleanData)
    #expect(!restoredClean.repaired)
    #expect(restoredClean.state == clean)

    var outOfRange = clean
    outOfRange.settings.focusMinutes = 999
    let repairedRange = StudyState.restoreWithRepairFlag(try JSONEncoder().encode(outOfRange))
    #expect(repairedRange.repaired)
    #expect(repairedRange.state.settings.focusMinutes == 25)

    var preparing = clean
    preparing.session.beginPreparation()
    let recoveredPrep = StudyState.restoreWithRepairFlag(try JSONEncoder().encode(preparing), recoverPreparing: true)
    #expect(recoveredPrep.repaired)
    #expect(recoveredPrep.state.session.status == .preparationPaused)
}

@Test func startImmediatelyStartsActivePreparation() {
    var session = FocusSession()
    session.beginPreparation()
    #expect(session.status == .preparing)
    session.startImmediately(at: start.addingTimeInterval(2))
    #expect(session.status == .running)
    #expect(session.deadline == start.addingTimeInterval(1502))
}

@Test func startFocusResetsCompletedCycleAndStartsRunning() {
    var state = StudyState()
    state.completedInCycle = 4
    state.session.prepare(.longBreak, seconds: 15 * 60)
    state.startFocus(at: start)
    #expect(state.session.phase == .focus)
    #expect(state.session.status == .running)
    #expect(state.completedInCycle == 0)
    #expect(state.session.deadline == start.addingTimeInterval(25 * 60))

    // Active preparation transitions directly to running focus without losing cycle progress.
    var preparing = StudyState()
    preparing.completedInCycle = 2
    preparing.session.beginPreparation()
    preparing.startFocus(at: start)
    #expect(preparing.session.phase == .focus)
    #expect(preparing.session.status == .running)
    #expect(preparing.completedInCycle == 2)
    #expect(preparing.session.deadline == start.addingTimeInterval(25 * 60))
}

@Test func backwardClockJumpRebasesDeadlineAndClampsWidgetSnapshot() {
    var session = FocusSession()
    session.prepare(.focus, seconds: 25 * 60)
    session.start(at: start)
    // Advance 5 minutes so remaining is 20 minutes.
    let fiveMinutesIn = start.addingTimeInterval(5 * 60)
    let completedFirst = session.reconcile(at: fiveMinutesIn)
    #expect(!completedFirst)
    #expect(session.remaining == 20 * 60)
    let originalDeadline = session.deadline!

    // System clock jumps backward by 1 hour.
    let jumpedBack = fiveMinutesIn.addingTimeInterval(-3600)
    let completedAfterJump = session.reconcile(at: jumpedBack)
    #expect(!completedAfterJump)
    #expect(session.remaining == 20 * 60)
    #expect(session.deadline != originalDeadline)
    #expect(session.deadline == jumpedBack.addingTimeInterval(20 * 60))

    // Widget snapshot carrying a pre-rebase deadline also clamps via effectiveDeadline / normalized.
    let staleSnapshot = TimerWidgetSnapshot(
        phase: .focus,
        status: .running,
        companion: .mochi,
        duration: 25 * 60,
        remaining: 20 * 60,
        deadline: originalDeadline,
        completedInCycle: 0,
        updatedAt: fiveMinutesIn
    )
    #expect(staleSnapshot.effectiveDeadline(at: jumpedBack) == jumpedBack.addingTimeInterval(20 * 60))
    #expect(staleSnapshot.effectiveRemaining(at: jumpedBack) == 20 * 60)
    let normalized = staleSnapshot.normalized(at: jumpedBack)
    #expect(normalized.deadline == jumpedBack.addingTimeInterval(20 * 60))
    #expect(normalized.status == .running)
}

@Test func widgetSnapshotTreatsPreparingAsActiveWithoutCountdownDeadline() {
    let snapshot = TimerWidgetSnapshot(
        phase: .focus,
        status: .preparing,
        companion: .mochi,
        duration: 25 * 60,
        remaining: 25 * 60,
        deadline: nil,
        completedInCycle: 1,
        updatedAt: start
    )
    #expect(snapshot.isActive)
    #expect(!snapshot.isRunning)
    #expect(snapshot.effectiveDeadline(at: start) == nil)
}

@Test func transactStateSerializesCommitsAndIncrementsRevision() throws {
    let suite = "BankeCoreTests.transact.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }

    let first = try SharedStorage.transactState(in: defaults, postNotification: false) { state, _ in
        state.session.startImmediately(at: start)
        return (state.companion, false)
    }
    #expect(first.didCommit)
    #expect(first.revision == 1)
    #expect(first.state.session.status == .running)

    let noOp = try SharedStorage.transactState(in: defaults, postNotification: false) { state, _ in
        (state.companion, false)
    }
    #expect(!noOp.didCommit)
    #expect(noOp.revision == 1)

    let second = try SharedStorage.transactState(in: defaults, postNotification: false) { state, _ in
        state.session.pause(at: start.addingTimeInterval(30))
        return (state.companion, false)
    }
    #expect(second.didCommit)
    #expect(second.revision == 2)
    #expect(second.state.session.status == .paused)
    #expect(second.state.session.remaining == 25 * 60 - 30)
}

@Test func readNormalizedSnapshotPersistsRollbackRebaseAcrossRepeatedRefreshes() throws {
    let suite = "BankeCoreTests.rollback.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defer { defaults.removePersistentDomain(forName: suite) }

    var state = StudyState()
    state.session.prepare(.focus, seconds: 25 * 60)
    state.session.start(at: start)
    let fiveMinutesIn = start.addingTimeInterval(5 * 60)
    _ = state.reconcile(at: fiveMinutesIn)
    _ = try SharedStorage.commitState(state, effectiveCompanion: .mochi, to: defaults, postNotification: false)

    // System clock jumps backward 1 hour while the app is suspended.
    let jumpedBack = fiveMinutesIn.addingTimeInterval(-3600)
    let firstRefresh = SharedStorage.readNormalizedSnapshot(at: jumpedBack, from: defaults)
    #expect(firstRefresh.status == .running)
    #expect(firstRefresh.deadline == jumpedBack.addingTimeInterval(20 * 60))
    #expect(firstRefresh.effectiveRemaining(at: jumpedBack) == 20 * 60)

    // A second widget refresh 60 seconds later must keep counting down (19m), not refill to 20m.
    let sixtySecondsLater = jumpedBack.addingTimeInterval(60)
    let secondRefresh = SharedStorage.readNormalizedSnapshot(at: sixtySecondsLater, from: defaults)
    #expect(secondRefresh.status == .running)
    #expect(secondRefresh.deadline == jumpedBack.addingTimeInterval(20 * 60))
    #expect(secondRefresh.effectiveRemaining(at: sixtySecondsLater) == 19 * 60)
}

@Test func timerSettingsMergingChangesPreservesUnchangedExternalFields() {
    var baseline = TimerSettings()
    baseline.focusMinutes = 25
    baseline.soundEnabled = true
    baseline.keepAwake = true

    var external = baseline
    external.focusMinutes = 50
    external.shortBreakMinutes = 10

    var localEdit = baseline
    localEdit.soundEnabled = false

    let merged = external.mergingChanges(from: localEdit, relativeTo: baseline)
    #expect(merged.focusMinutes == 50)
    #expect(merged.shortBreakMinutes == 10)
    #expect(merged.soundEnabled == false)
    #expect(merged.keepAwake == true)
}

@Test func clampRunningSessionPreventsRollbackRefillFromStaleDiskRemaining() {
    var initial = StudyState()
    initial.session.prepare(.focus, seconds: 25 * 60)
    initial.session.start(at: start)

    // Foreground timer ran for 10 minutes (remaining = 15m).
    let tenMinutesIn = start.addingTimeInterval(10 * 60)
    var fgObserved = initial
    _ = fgObserved.reconcile(at: tenMinutesIn)
    #expect(fgObserved.session.remaining == 15 * 60)

    // System clock jumps back 1 hour; widget rebased using stale disk remaining (25m) on the same session ID.
    let jumpedBack = tenMinutesIn.addingTimeInterval(-3600)
    var widgetObserved = initial
    widgetObserved.companion = .pip
    _ = widgetObserved.reconcile(at: jumpedBack)
    #expect(widgetObserved.session.remaining == 25 * 60)
    #expect(widgetObserved.session.deadline == jumpedBack.addingTimeInterval(25 * 60))

    // Clamping widgetObserved against foreground tightens remaining/deadline to 15m while keeping companion = .pip.
    let clamped = widgetObserved.clampRunningSession(to: fgObserved.session, at: jumpedBack)
    #expect(clamped)
    #expect(widgetObserved.companion == .pip)
    #expect(widgetObserved.session.status == .running)
    #expect(widgetObserved.session.remaining == 15 * 60)
    #expect(widgetObserved.session.deadline == jumpedBack.addingTimeInterval(15 * 60))
    #expect(widgetObserved.session.isValid)
}

@Test func clampRunningSessionDoesNotPrematurelyCompleteLegitimatelyResumedTimer() {
    // 60s focus starts; app backgrounds at +0s with remaining = 60s.
    var backgrounded = StudyState()
    backgrounded.session.prepare(.focus, seconds: 60)
    backgrounded.session.start(at: start)

    // Externally paused at +10s (remaining = 50s), resumed at +70s, checked at +71s.
    var external = backgrounded
    external.session.pause(at: start.addingTimeInterval(10))
    external.session.startImmediately(at: start.addingTimeInterval(70))
    let at71 = start.addingTimeInterval(71)
    _ = external.reconcile(at: at71)
    #expect(external.session.status == .running)
    #expect(external.session.remaining == 49)

    // Clamping against stale backgrounded observation must NOT complete the resumed session.
    let clamped = external.clampRunningSession(to: backgrounded.session, at: at71)
    #expect(!clamped)
    #expect(external.session.status == .running)
    #expect(external.session.remaining == 49)
    #expect(external.completedInCycle == 0)
}

@Test func clampRunningSessionAlsoProtectsExternallyPausedTimerAfterRollback() {
    var initial = StudyState()
    initial.session.prepare(.focus, seconds: 25 * 60)
    initial.session.start(at: start)

    // Foreground ran 10m -> remaining = 15m.
    let tenMinutesIn = start.addingTimeInterval(10 * 60)
    var fgObserved = initial
    _ = fgObserved.reconcile(at: tenMinutesIn)

    // Clock jumps back 1h; widget rebases stale disk (25m), external pauses 1s later (24m59s).
    let jumpedBack = tenMinutesIn.addingTimeInterval(-3600)
    var external = initial
    _ = external.reconcile(at: jumpedBack)
    external.session.pause(at: jumpedBack.addingTimeInterval(1))
    #expect(external.session.status == .paused)
    #expect(external.session.remaining == 25 * 60 - 1)

    let clamped = external.clampRunningSession(to: fgObserved.session, at: jumpedBack.addingTimeInterval(1))
    #expect(clamped)
    #expect(external.session.status == .paused)
    #expect(external.session.remaining == 15 * 60)
    #expect(external.session.isValid)
}

@Test func legacyMigrationSerializesWithConcurrentExtensionTransaction() throws {
    let legacySuite = "BankeCoreTests.legacy.concurrent.\(UUID().uuidString)"
    let groupSuite = "BankeCoreTests.group.concurrent.\(UUID().uuidString)"
    let legacy = try #require(UserDefaults(suiteName: legacySuite))
    let group = try #require(UserDefaults(suiteName: groupSuite))
    defer {
        legacy.removePersistentDomain(forName: legacySuite)
        group.removePersistentDomain(forName: groupSuite)
    }

    var saved = StudyState()
    saved.companion = .atlas
    saved.settings.focusMinutes = 50
    saved.completedInCycle = 3
    legacy.set(try JSONEncoder().encode(saved), forKey: SharedStorage.studyStateKey)

    // Hold an extension transaction on a background thread while host migration starts.
    let lockAcquired = DispatchSemaphore(value: 0)
    let extensionDone = DispatchSemaphore(value: 0)
    DispatchQueue.global(qos: .userInitiated).async {
        guard let workerGroup = UserDefaults(suiteName: groupSuite) else {
            lockAcquired.signal()
            extensionDone.signal()
            return
        }
        _ = try? SharedStorage.transactState(in: workerGroup, recoverPreparing: false, postNotification: false) { state, _ in
            lockAcquired.signal()
            Thread.sleep(forTimeInterval: 0.05)
            state.startFocus(at: start)
            return (state.companion, true)
        }
        extensionDone.signal()
    }

    #expect(lockAcquired.wait(timeout: .now() + 2) == .success)
    SharedStorage.migrateLegacyDataIfNeeded(from: legacy, into: group)
    #expect(extensionDone.wait(timeout: .now() + 2) == .success)

    let restored = StudyState.restore(group.data(forKey: SharedStorage.studyStateKey), recoverPreparing: false)
    #expect(restored.companion == .atlas)
    #expect(restored.settings.focusMinutes == 50)
    #expect(restored.completedInCycle == 3)
    #expect(restored.session.status == .running)
    #expect(group.bool(forKey: SharedStorage.legacyMigrationCompletedKey))
}
