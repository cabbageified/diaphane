import AppKit
import SwiftUI

/// One flat surface: the log is the page, separated by space and weight, not by rules.
struct CommandOutputView: View {
    let presenter: CommandOutputPresenter
    var inline = false

    static let initialSize = CGSize(width: 720, height: 460)

    var body: some View {
        Group {
            if let run = presenter.run {
                VStack(alignment: .leading, spacing: 0) {
                    header(run)
                    TerminalLogView(run: run)
                    footer(run)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(inline ? Color.clear : Theme.Colors.terminalSurface)
    }

    // MARK: - Header

    @ViewBuilder
    private func header(_ run: CommandRun) -> some View {
        if inline {
            HStack(spacing: Theme.Spacing.sm) {
                Text(verbatim: "$")
                    .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(Theme.Colors.textTertiary)
                Text(run.commandText)
                    .font(.system(size: 12.5, design: .monospaced))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .padding(.top, Theme.Spacing.xs)
            .padding(.horizontal, Theme.Spacing.xxl)
            .padding(.bottom, Theme.Spacing.sm)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.md) {
                SymbolImage(name: run.symbol, size: Self.headerGlyph)
                    .foregroundStyle(Theme.Colors.textSecondary)
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(run.name)
                        .font(.headline)
                    Text(run.commandText)
                        .font(Theme.Typography.code)
                        .foregroundStyle(Theme.Colors.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: Theme.Spacing.md)
                actions(run)
            }
            .padding(.top, Theme.Spacing.md)
            .padding(.horizontal, Theme.Spacing.xxl)
            .padding(.bottom, Theme.Spacing.lg)
        }
    }

    private func actions(_ run: CommandRun) -> some View {
        HStack(spacing: Theme.Spacing.xs) {
            CopyLogButton(log: run.log)
            if run.isRunning {
                iconButton("stop.fill", help: String(localized: "Stop")) { presenter.stopRunning() }
            } else {
                iconButton("arrow.clockwise", help: String(localized: "Run Again")) { presenter.runAgain() }
            }
        }
    }

    private func iconButton(
        _ symbol: String, help: String, action: @escaping () -> Void
    ) -> some View {
        BarButton(chrome: .rounded, action: action) {
            Image(systemName: symbol)
                .font(Theme.Typography.bar)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .help(help)
    }

    // MARK: - Footer

    private func footer(_ run: CommandRun) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            hint(run)
            statusLine(run)
        }
        .font(inline ? .system(size: 12) : .callout)
        .foregroundStyle(Theme.Colors.textSecondary)
        .padding(.horizontal, inline ? 22 : Theme.Spacing.xxl)
        .padding(.top, inline ? Theme.Spacing.sm : Theme.Spacing.lg)
        .padding(.bottom, inline ? 16 : Theme.Spacing.lg)
    }

    @ViewBuilder
    private func statusLine(_ run: CommandRun) -> some View {
        if inline {
            HStack(spacing: 6) {
                Circle()
                    .fill(statusTint(run))
                    .frame(width: 6, height: 6)
                if let outcome = run.outcome {
                    Text(minimalStatus(outcome))
                    Text(verbatim: "·")
                        .foregroundStyle(Theme.Colors.textTertiary)
                    Text(CommandDuration.text(from: run.startedAt, to: outcome.finishedAt))
                        .monospacedDigit()
                } else {
                    Text("running")
                    Text(verbatim: "·")
                        .foregroundStyle(Theme.Colors.textTertiary)
                    elapsed(from: run.startedAt)
                }
                Spacer(minLength: 12)
                HStack(spacing: 4) {
                    Text("↩")
                    Text(run.isRunning ? "Stop" : "Run")
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            }
        } else {
            HStack(spacing: Theme.Spacing.sm) {
                Circle()
                    .fill(statusTint(run))
                    .frame(width: Self.statusDot, height: Self.statusDot)
                if let outcome = run.outcome {
                    Text(outcome.summary)
                    Text(verbatim: "·")
                        .foregroundStyle(Theme.Colors.textTertiary)
                    Text(CommandDuration.text(from: run.startedAt, to: outcome.finishedAt))
                } else {
                    Text("Running")
                    Text(verbatim: "·")
                        .foregroundStyle(Theme.Colors.textTertiary)
                    elapsed(from: run.startedAt)
                }
                Spacer(minLength: Theme.Spacing.md)
                if let outcome = run.outcome {
                    Text(outcome.finishedAt, format: .dateTime.hour().minute().second())
                        .monospacedDigit()
                        .foregroundStyle(Theme.Colors.textTertiary)
                }
            }
        }
    }

    private func minimalStatus(_ outcome: CommandOutcome) -> String {
        if outcome.succeeded { return "done" }
        if let digits = outcome.summary.split(whereSeparator: { !$0.isNumber }).last, !digits.isEmpty {
            return "exit \(digits)"
        }
        return outcome.summary
    }

    /// Ticks itself rather than being driven by a timer the window would have to own.
    private func elapsed(from start: Date) -> some View {
        TimelineView(.periodic(from: start, by: 1)) { context in
            Text(CommandDuration.text(from: start, to: context.date))
                .monospacedDigit()
        }
    }

    @ViewBuilder
    private func hint(_ run: CommandRun) -> some View {
        if let hint = run.outcome?.hint {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.sm) {
                Text(hint)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Settings") { presenter.showCommandSettings() }
                    .buttonStyle(.link)
                    .fixedSize()
            }
        }
    }

    private static let statusDot: CGFloat = 7
    private static let headerGlyph: CGFloat = 15

    private func statusTint(_ run: CommandRun) -> Color {
        guard let outcome = run.outcome else { return Theme.Colors.progress }
        return outcome.succeeded ? Theme.Colors.success : Theme.Colors.destructive
    }
}

private struct CopyLogButton: View {
    let log: String
    @State private var copiedAt: Date?

    var body: some View {
        BarButton(chrome: .rounded) {
            Paster.copyPlainText(log)
            copiedAt = Date()
        } label: {
            Image(systemName: copiedAt == nil ? "square.on.square" : "checkmark")
                .font(Theme.Typography.bar)
                .foregroundStyle(copiedAt == nil ? Theme.Colors.textSecondary : Theme.Colors.success)
        }
        .help("Copy Output")
        .task(id: copiedAt) {
            guard copiedAt != nil else { return }
            try? await Task.sleep(for: .seconds(Theme.Duration.copyFeedback))
            copiedAt = nil
        }
    }
}

struct CommandOutputHeaderActions: View {
    let presenter: CommandOutputPresenter
    @Environment(\.metrics) private var metrics
    @State private var copiedAt: Date?

    var body: some View {
        if let run = presenter.run {
            HStack(spacing: metrics.spacing.xs) {
                BarButton(chrome: .capsule, isCompact: true) {
                    Paster.copyPlainText(run.log)
                    copiedAt = Date()
                } label: {
                    Image(systemName: copiedAt == nil ? "square.on.square" : "checkmark")
                        .font(.system(size: metrics.scaled(14), weight: .medium))
                        .frame(width: metrics.scaled(16), height: metrics.scaled(16))
                        .foregroundStyle(
                            copiedAt == nil ? Theme.Colors.textSecondary : Theme.Colors.success)
                }
                .help("Copy Output")
                .task(id: copiedAt) {
                    guard copiedAt != nil else { return }
                    try? await Task.sleep(for: .seconds(Theme.Duration.copyFeedback))
                    copiedAt = nil
                }

                BarButton(chrome: .capsule, isCompact: true) {
                    if run.isRunning { presenter.stopRunning() } else { presenter.runAgain() }
                } label: {
                    Image(systemName: run.isRunning ? "stop.fill" : "arrow.clockwise")
                        .font(.system(size: metrics.scaled(14), weight: .medium))
                        .frame(width: metrics.scaled(16), height: metrics.scaled(16))
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
                .help(run.isRunning ? String(localized: "Stop") : String(localized: "Run Again"))
            }
        }
    }
}

struct CommandOutputScreen: PaletteScreen {
    struct Row: Identifiable { let id = 0 }

    let presenter: CommandOutputPresenter
    let core: AppCore
    let vm: PaletteState

    var rows: [Row] { [] }
    var actsWithoutRows: Bool { true }
    var primaryActionTitle: String {
        presenter.run?.isRunning == true ? String(localized: "Stop") : String(localized: "Run")
    }

    func hasActions(at selection: Int) -> Bool { presenter.run != nil }

    func actions(at selection: Int) -> PopoverMenuContent? {
        guard let run = presenter.run else { return nil }
        return PopoverMenuContent(
            header: run.commandText,
            items: [
                PopoverMenuItem(
                    title: run.isRunning ? String(localized: "Stop") : String(localized: "Run Again"),
                    systemImage: run.isRunning ? "stop.fill" : "arrow.clockwise",
                    shortcut: "↩"
                ) {
                    if run.isRunning { presenter.stopRunning() } else { presenter.runAgain() }
                },
                PopoverMenuItem(
                    title: String(localized: "Copy Output"),
                    systemImage: "square.on.square",
                    shortcut: "⇧⌘C"
                ) {
                    Paster.copyPlainText(run.log)
                },
            ])
    }

    func activate(at selection: Int) {
        let typed = vm.query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !typed.isEmpty {
            core.customCommandCoordinator.runShellCommand(typed)
            return
        }
        guard let run = presenter.run else { return }
        if run.isRunning { presenter.stopRunning() } else { presenter.runAgain() }
    }

    func secondary(at selection: Int) -> Bool {
        guard let run = presenter.run else { return false }
        Paster.copyPlainText(run.log)
        return true
    }

    func body(selection: Int, scroll: ScrollIntent) -> AnyView {
        AnyView(CommandOutputView(presenter: presenter, inline: true))
    }
}

enum CommandDuration {
    static func text(from start: Date, to end: Date) -> String {
        let seconds = max(0, end.timeIntervalSince(start))
        let duration = Duration.seconds(seconds)
        if seconds < 10 {
            return duration.formatted(
                .units(allowed: [.seconds], width: .narrow, fractionalPart: .show(length: 1)))
        }
        let units: Set<Duration.UnitsFormatStyle.Unit> = seconds < 60 ? [.seconds] : [.minutes, .seconds]
        return duration.formatted(
            .units(
                allowed: units, width: .narrow, zeroValueUnits: .show(length: 1),
                fractionalPart: .hide(rounded: .down)))
    }
}
