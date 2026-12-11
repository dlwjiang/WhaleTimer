import UIKit

/// Tactile feedback scaled to the physical weight of Tick & Kin's controls.
@MainActor
enum Haptics {
    private static let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private static let softImpact = UIImpactFeedbackGenerator(style: .soft)
    private static let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private static let selectionGenerator = UISelectionFeedbackGenerator()
    private static let notificationGenerator = UINotificationFeedbackGenerator()

    static func keyTap() {
        lightImpact.impactOccurred(intensity: 0.72)
    }

    static func companionPoke() {
        softImpact.impactOccurred(intensity: 0.78)
    }

    static func carouselStep() {
        selectionGenerator.selectionChanged()
    }

    static func resetTick(progress: Double) {
        let intensity = min(1.0, max(0.35, 0.35 + progress * 0.55))
        softImpact.impactOccurred(intensity: intensity)
    }

    static func resetThreshold() {
        rigidImpact.impactOccurred(intensity: 0.9)
    }

    static func completion() {
        notificationGenerator.notificationOccurred(.success)
    }
}
