import AppKit

enum PaletteMode: String, CaseIterable, Identifiable {
    case launcher
    case clipboard
    case ai
    case aiHistory
    case calculatorHistory
    case emoji
    case fileSearch
    case menuSearch
    case switchWindows
    case rooms
    /// Choosing a room's windows and apps; the room was named on the Rooms screen.
    case roomWindows
    case schedule
    case eventEditor
    case customCommandEditor
    case customCommands
    case commandOutput
    /// One meeting's read-only page, pushed from that meeting's own actions.
    case meetingDetails
    case flightDetails
    case uninstall
    case quicklinks
    case quicklinkEditor
    case snippets
    case snippetEditor
    case dictionary
    /// A running extension's view command.
    case extensionCommand

    var id: String { rawValue }

    var isNativeEditor: Bool {
        self == .snippetEditor || self == .quicklinkEditor || self == .eventEditor
            || self == .customCommandEditor
    }

    var systemImage: String {
        switch self {
        case .launcher: return "magnifyingglass"
        case .clipboard: return "doc.on.doc"
        case .ai: return "sparkles"
        case .aiHistory: return "clock.arrow.circlepath"
        case .calculatorHistory: return "plus.forwardslash.minus"
        case .emoji: return "face.smiling"
        case .fileSearch: return "doc.text.magnifyingglass"
        case .menuSearch: return "menubar.rectangle"
        case .switchWindows: return "macwindow.on.rectangle"
        case .rooms: return "door.left.hand.open"
        case .roomWindows: return "macwindow.badge.plus"
        case .schedule: return "calendar"
        case .eventEditor: return "calendar.badge.plus"
        case .customCommandEditor, .customCommands, .commandOutput: return CustomCommand.sfSymbol
        case .meetingDetails: return "calendar"
        case .flightDetails: return LauncherWidget.flightTracker.symbol
        case .uninstall: return "trash"
        case .quicklinks, .quicklinkEditor: return Quicklink.sfSymbol
        case .snippets, .snippetEditor: return "curlybraces"
        case .dictionary: return "book.closed"
        case .extensionCommand: return "puzzlepiece.extension"
        }
    }
    var placeholder: String {
        switch self {
        case .launcher: return String(localized: "search")
        case .clipboard: return String(localized: "filter")
        case .ai: return String(localized: "ask")
        case .aiHistory: return String(localized: "chats")
        case .calculatorHistory: return String(localized: "calculate")
        case .emoji: return String(localized: "emoji")
        case .fileSearch: return String(localized: "files")
        case .menuSearch: return String(localized: "menu")
        case .switchWindows: return String(localized: "windows")
        case .rooms: return String(localized: "rooms")
        case .roomWindows: return String(localized: "windows")
        case .schedule: return String(localized: "schedule")
        case .eventEditor: return String(localized: "event")
        case .customCommandEditor: return String(localized: "command")
        case .customCommands: return String(localized: "commands")
        case .commandOutput: return String(localized: "run")
        case .meetingDetails: return String(localized: "meeting")
        case .flightDetails: return String(localized: "flight")
        case .uninstall: return String(localized: "uninstall")
        case .quicklinks: return String(localized: "quicklinks")
        case .quicklinkEditor: return String(localized: "quicklink")
        case .snippets: return String(localized: "snippets")
        case .snippetEditor: return String(localized: "snippet")
        case .dictionary: return String(localized: "define")
        // The tree's own placeholder replaces this once it renders.
        case .extensionCommand: return String(localized: "search")
        }
    }
}

/// The app a paste lands in, resolved once per show so nothing re-reads it per render.
struct PasteTarget: Equatable {
    let name: String
    /// Bundle path for `IconCache` — nil for a target with no on-disk bundle.
    let iconPath: String?

    init?(app: NSRunningApplication?) {
        guard let app, let name = app.localizedName else { return nil }
        self.name = name
        iconPath = app.bundleURL?.path
    }

    var pasteTitle: String { String(localized: "Paste to \(name)") }
}
