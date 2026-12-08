import AppKit

enum Haptics {
    /// Toque leve no trackpad ao trocar de formato.
    @MainActor static func tick() {
        guard AppSettings.shared.hapticsEnabled else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
    }
}
