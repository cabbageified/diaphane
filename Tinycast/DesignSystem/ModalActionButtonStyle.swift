import SwiftUI

struct ModalActionButtonStyle: ButtonStyle {
    enum Role { case standard, primary, cancel, destructive }

    let role: Role
    var fillsWidth = true

    func makeBody(configuration: Configuration) -> some View {
        ButtonBody(configuration: configuration, role: role, fillsWidth: fillsWidth)
    }

    private struct ButtonBody: View {
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.metrics) private var metrics
        let configuration: ButtonStyleConfiguration
        let role: Role
        let fillsWidth: Bool
        @State private var hovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: CGFloat(11), style: .continuous)
            configuration.label
                .font(.system(size: metrics.scaled(13.5), weight: role == .primary ? .semibold : .medium))
                .foregroundStyle(labelColor)
                .padding(.horizontal, metrics.spacing.lg)
                .frame(maxWidth: fillsWidth ? .infinity : nil)
                .frame(height: CGFloat(36))
                .contentShape(shape)
                .background(shape.fill(fill))
                .animation(.easeOut(duration: Theme.Duration.hover), value: hovered)
                .opacity(isEnabled ? 1 : 0.45)
                .onHover { hovered = $0 }
        }

        private var fill: Color {
            switch role {
            case .primary:
                if configuration.isPressed {
                    return Color.white.opacity(0.30)
                } else if hovered {
                    return Color.white.opacity(0.24)
                } else {
                    return Color.white.opacity(0.18)
                }
            case .destructive:
                if configuration.isPressed {
                    return Theme.Colors.destructive.opacity(0.95)
                } else if hovered {
                    return Theme.Colors.destructive.opacity(0.85)
                } else {
                    return Theme.Colors.destructive.opacity(0.75)
                }
            case .standard:
                if configuration.isPressed {
                    return Color.white.opacity(0.22)
                } else if hovered {
                    return Color.white.opacity(0.16)
                } else {
                    return Color.white.opacity(0.12)
                }
            case .cancel:
                if configuration.isPressed {
                    return Color.white.opacity(0.16)
                } else if hovered {
                    return Color.white.opacity(0.12)
                } else {
                    return Color.white.opacity(0.08)
                }
            }
        }

        private var labelColor: Color {
            switch role {
            case .primary, .destructive, .standard: .white
            case .cancel: Color.white.opacity(0.85)
            }
        }
    }
}

extension ButtonStyle where Self == ModalActionButtonStyle {
    static func modalAction(
        _ role: ModalActionButtonStyle.Role, fillsWidth: Bool = true
    ) -> ModalActionButtonStyle {
        ModalActionButtonStyle(role: role, fillsWidth: fillsWidth)
    }
}
