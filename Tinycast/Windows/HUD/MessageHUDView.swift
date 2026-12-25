import SwiftUI

struct MessageHUDView: View {
    enum Accessory {
        case tone(DialogTone)
        case progress
    }

    struct Action {
        let title: String
        let perform: () -> Void
    }

    let message: String
    let accessory: Accessory
    var onCancel: (() -> Void)?
    var action: Action?
    @State private var hovered = false
    @Environment(\.metrics) private var metrics

    var body: some View {
        Group {
            if let onCancel {
                Button(action: onCancel) {
                    content
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel \(message)")
            } else {
                content
            }
        }
        .onHover { isHovered in
            if onCancel != nil {
                withAnimation(.easeOut(duration: Theme.Duration.hover)) {
                    hovered = isHovered
                }
            }
        }
    }

    private var content: some View {
        HStack(spacing: metrics.spacing.md) {
            mark
                .accessibilityHidden(true)
            Text(message)
                .font(.system(size: metrics.scaled(13), weight: .medium))
                .foregroundStyle(Color.primary)
                .lineLimit(1)
            if let action {
                BarButton(isSelected: true, action: action.perform) {
                    Text(action.title)
                        .font(.system(size: metrics.scaled(13), weight: .medium))
                        .lineLimit(1)
                }
                .layoutPriority(1)
            }
        }
        .padding(.horizontal, metrics.scaled(14))
        .padding(.vertical, metrics.scaled(8))
        .frame(maxWidth: metrics.size.hudMaxWidth, alignment: .leading)
        .fixedSize()
        .background(hovered ? Theme.Colors.controlHover : Color.clear)
        .background {
            Color.clear.glassEffect(.regular, in: Rectangle())
        }
        .clipShape(Capsule())
    }

    /// One box for both marks, so swapping a spinner for its outcome cannot resize the pill.
    private var mark: some View {
        Group {
            if hovered, onCancel != nil {
                Image(systemName: "xmark")
                    .font(metrics.typography.menuIcon.weight(.semibold))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .frame(width: metrics.size.menuIcon, height: metrics.size.menuIcon)
                    .transition(.opacity)
            } else {
                symbol
                    .font(metrics.typography.menuIcon)
                    .frame(width: metrics.size.menuIcon, height: metrics.size.menuIcon)
                    .transition(.opacity)
            }
        }
    }

    @ViewBuilder
    private var symbol: some View {
        switch accessory {
        case .tone(let tone):
            Image(systemName: tone.hudSymbol)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tone == .neutral ? Color.secondary : tone.tint)
        case .progress:
            // A `ProgressView` spinner is drawn by AppKit and ignores every tint it is given.
            Image(systemName: "progress.indicator")
                .foregroundStyle(Theme.Colors.progress)
                .symbolEffect(.variableColor.iterative.dimInactiveLayers.nonReversing)
        }
    }
}

/// File-scoped on purpose, so nothing can reach for it when building a dialog.
extension DialogTone {
    fileprivate var hudSymbol: String {
        switch self {
        case .neutral: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .danger: return "exclamationmark.circle.fill"
        }
    }
}
