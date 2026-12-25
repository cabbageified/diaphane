import AppKit

/// A panel that opens and closes with AppKit's document-window animation while Tinycast animates.
@MainActor
protocol AnimatedPanel: NSPanel {}

extension AnimatedPanel {
    func followMotion() {
        if self is PalettePanel {
            animationBehavior = .none
        } else {
            animationBehavior = Motion.isEnabled ? .documentWindow : .none
        }
    }
}
