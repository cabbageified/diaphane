import AppKit
import SwiftUI

/// The ⌘K menu's own window, so glass renders against the desktop and nothing clips it.
final class MenuPanel: NSPanel, AnimatedPanel {
    weak var paletteState: PaletteState?
    var onKeyDown: ((NSEvent) -> Bool)?
    var onResignKey: ((_ stayedInPalette: Bool) -> Void)?

    override var canBecomeKey: Bool { true }

    init() {
        super.init(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isFloatingPanel = true
        followMotion()
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        acceptsMouseMovedEvents = true
        ignoresMouseEvents = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    /// Mirrors `PalettePanel`: rows light on real pointer movement, never on a scroll under it.
    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        case .mouseMoved: paletteState?.notePointerMoved(to: NSEvent.mouseLocation)
        case .keyDown, .scrollWheel:
            paletteState?.disarmHoverHighlight(pointerAt: NSEvent.mouseLocation)
            if event.type == .keyDown, event.modifierFlags.contains(.command) {
                paletteState?.noteCommandChord()
            }
        case .flagsChanged:
            paletteState?.noteCommandHeld(event.modifierFlags.contains(.command))
        default: break
        }
        if event.type == .keyDown, onKeyDown?(event) == true {
            return
        }
        super.sendEvent(event)
    }

    override func resignKey() {
        super.resignKey()
        paletteState?.noteCommandHeld(false)
        guard onKeyDown != nil else { return }
        let presentation = paletteState?.menuPresentationToken
        Task { @MainActor [weak self] in
            await Task.yield()
            guard let self, onKeyDown != nil, !isKeyWindow,
                paletteState?.menuPresentationToken == presentation
            else { return }
            onResignKey?(parent?.isKeyWindow == true)
        }
    }

}

/// Presents one menu at a time in a `MenuPanel` hung off a corner of the palette.
@MainActor
final class MenuPanelController {
    /// The geometry `layout` last applied, as requested rather than as AppKit rounded it.
    private struct Placement: Equatable {
        let frame: CGRect
        let corner: MenuPanelCorner
    }

    private var panel: MenuPanel?
    private var hosting: NSHostingView<AnyView>?
    private weak var parent: NSWindow?
    private var placement: Placement?

    func show(
        _ content: AnyView, corner: MenuPanelCorner, parent: NSWindow, core: AppCore,
        onKeyDown: @escaping (NSEvent) -> Bool, onDismiss: @escaping () -> Void
    ) {
        let panel = ensurePanel(state: core.palette)
        configureCallbacks(
            for: panel, core: core, onKeyDown: onKeyDown, onDismiss: onDismiss)
        setContent(AnyView(content.paletteEnvironment(core)), in: panel)
        self.parent = parent
        (parent as? PalettePanel)?.onDismissMenu = onDismiss
        // Open disarmed: a menu opened by click lands under the pointer, which chose no row of it.
        core.palette.disarmHoverHighlight(pointerAt: NSEvent.mouseLocation)
        layout(
            corner: corner, parent: parent, metrics: core.settings.interfaceSize.metrics,
            force: true)
        if panel.parent == nil { parent.addChildWindow(panel, ordered: .above) }
        panel.makeKey()
        refreshShadow(panel)
    }

    /// Rebuilds the hosted tree in place: the panel keeps its window, so nothing flickers.
    func update(_ content: AnyView, corner: MenuPanelCorner, core: AppCore) {
        guard let panel, panel.isVisible, let parent else { return }
        setContent(AnyView(content.paletteEnvironment(core)), in: panel)
        layout(
            corner: corner, parent: parent, metrics: core.settings.interfaceSize.metrics,
            force: false)
    }

    private func setContent(_ root: AnyView, in panel: MenuPanel) {
        if let hosting {
            hosting.rootView = root
            return
        }
        let view = NSHostingView(rootView: root)
        view.sizingOptions = [.intrinsicContentSize]
        let container = NSView(frame: .zero)
        container.addSubview(view)
        panel.contentView = container
        // AppKit owns the hosting layer's first layout; let it settle before ours.
        panel.displayIfNeeded()
        hosting = view
    }

    private func configureCallbacks(
        for panel: MenuPanel, core: AppCore, onKeyDown: @escaping (NSEvent) -> Bool,
        onDismiss: @escaping () -> Void
    ) {
        panel.onKeyDown = onKeyDown
        panel.onResignKey = { [weak core] stayedInPalette in
            if stayedInPalette {
                onDismiss()
            } else {
                core?.paletteCoordinator.hidePalette(restoreFocus: false)
            }
        }
    }

    private func refreshShadow(_ panel: MenuPanel) {
        hosting?.layoutSubtreeIfNeeded()
        panel.displayIfNeeded()
        panel.invalidateShadow()
    }

    func hide() {
        (parent as? PalettePanel)?.onDismissMenu = nil
        guard let panel else { return }
        panel.onKeyDown = nil
        panel.onResignKey = nil
        if panel.isKeyWindow { parent?.makeKey() }
        // A hidden child must detach or AppKit restores it with its parent on the next summon.
        panel.parent?.removeChildWindow(panel)
        panel.orderOutAnimated { [weak self] in self?.releaseHiddenContent() }
    }

    private func ensurePanel(state: PaletteState) -> MenuPanel {
        if let panel {
            panel.paletteState = state
            return panel
        }
        let panel = MenuPanel()
        panel.paletteState = state
        self.panel = panel
        return panel
    }

    /// A menu reopened during the close animation keeps the tree it was given.
    private func releaseHiddenContent() {
        guard panel?.isVisible == false else { return }
        hosting?.rootView = AnyView(EmptyView())
    }

    private func layout(
        corner: MenuPanelCorner, parent: NSWindow, metrics: InterfaceMetrics, force: Bool
    ) {
        guard let panel, let hosting else { return }
        let size = hosting.intrinsicContentSize
        guard size.width > 0, size.height > 0 else { return }
        // `bottomBar`'s own padding: a menu's edge must line up with the button it hangs off.
        let inset = metrics.spacing.md
        let frame = corner.frame(
            contentSize: size, parentFrame: parent.frame,
            visibleFrame: parent.screen?.visibleFrame ?? parent.frame, inset: inset,
            headerExtent: metrics.size.headerPadding + metrics.size.headerHeight)
        let next = Placement(frame: frame, corner: corner)
        guard force || next != placement else { return }
        placement = next
        panel.setFrame(frame, display: true)
        hosting.frame = NSRect(origin: .zero, size: size)
        refreshShadow(panel)
    }
}


/// Presents `PopoverMenuContent` as a native macOS `NSMenu` dropdown.
@MainActor
enum NativeMenuPresenter {
    @MainActor
    private final class CallbackMenuItem: NSMenuItem {
        private let onTrigger: @MainActor () -> Void

        init(title: String, onTrigger: @escaping @MainActor () -> Void) {
            self.onTrigger = onTrigger
            super.init(title: title, action: #selector(fire), keyEquivalent: "")
            self.target = self
        }

        @available(*, unavailable)
        required init(coder: NSCoder) { fatalError() }

        @objc private func fire() {
            onTrigger()
        }
    }

    /// Captured in `rightMouseDown`, because SwiftUI's `onChange` runs on the next tick.
    private static var lastRightClickPoint: NSPoint?
    private static var lastRightClickTime: TimeInterval = 0

    static func recordRightClick(at screenPoint: NSPoint) {
        lastRightClickPoint = screenPoint
        lastRightClickTime = ProcessInfo.processInfo.systemUptime
    }

    static func consumeRecentRightClick() -> NSPoint? {
        defer { lastRightClickPoint = nil }
        guard let point = lastRightClickPoint,
            ProcessInfo.processInfo.systemUptime - lastRightClickTime < 0.35
        else { return nil }
        return point
    }

    enum Placement {
        case cursor(NSPoint)
        case bottomTrailing
        case topTrailing
    }

    static func present(
        content: PopoverMenuContent,
        in parent: NSWindow,
        placement: Placement,
        onDismiss: @escaping @MainActor () -> Void
    ) {
        guard let contentView = parent.contentView else {
            onDismiss()
            return
        }
        var pendingAction: (() -> Void)?
        let menu = buildMenu(from: content) { action in
            pendingAction = action
        }
        let bounds = contentView.bounds
        let menuSize = menu.size
        let anchor: NSPoint
        switch placement {
        case .cursor(let screenPoint):
            let windowPoint = parent.convertPoint(fromScreen: screenPoint)
            anchor = contentView.convert(windowPoint, from: nil)
        case .bottomTrailing:
            let inset: CGFloat = 36
            let x = max(bounds.minX + inset, bounds.maxX - menuSize.width - inset)
            let y = contentView.isFlipped
                ? max(bounds.minY + inset, bounds.maxY - menuSize.height - inset)
                : min(bounds.maxY - inset, bounds.minY + menuSize.height + inset)
            anchor = NSPoint(x: x, y: y)
        case .topTrailing:
            // Align cleanly beneath the concentric top-right filter icon button (24 outset + 17 margin = 41).
            let trailingInset: CGFloat = 41
            let topDrop: CGFloat = 24 + 49
            let x = max(bounds.minX + 36, bounds.maxX - menuSize.width - trailingInset)
            let y = contentView.isFlipped
                ? bounds.minY + topDrop
                : bounds.maxY - topDrop
            anchor = NSPoint(x: x, y: y)
        }
        menu.popUp(positioning: nil, at: anchor, in: contentView)
        onDismiss()
        pendingAction?()
    }

    private static func buildMenu(
        from content: PopoverMenuContent,
        capture: @escaping (@escaping () -> Void) -> Void
    ) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        var lastSectionTitle: String?
        for item in content.items {
            if item.startsSection, !menu.items.isEmpty {
                menu.addItem(.separator())
            }
            if let section = item.sectionTitle, section != lastSectionTitle {
                menu.addItem(.sectionHeader(title: section))
                lastSectionTitle = section
            }
            let menuItem = CallbackMenuItem(title: item.title) {
                capture(item.action)
            }
            menuItem.isEnabled = item.isEnabled && !item.isLoading
            menuItem.state = item.isCurrent ? .on : .off
            menuItem.image = menuImage(for: item.icon, title: item.title)
            if item.isDestructive {
                menuItem.attributedTitle = NSAttributedString(
                    string: item.title,
                    attributes: [.foregroundColor: NSColor.systemRed]
                )
            }
            if let shortcut = item.shortcut {
                let parsed = parseShortcut(shortcut)
                menuItem.keyEquivalent = parsed.key
                menuItem.keyEquivalentModifierMask = parsed.modifiers
            }
            if let submenu = item.submenu {
                menuItem.submenu = buildMenu(from: submenu.content, capture: capture)
                menuItem.isEnabled = item.isEnabled && !item.isLoading
            }
            menu.addItem(menuItem)
        }
        return menu
    }

    private static func menuImage(for icon: PopoverMenuIcon, title: String) -> NSImage? {
        let target = NSSize(width: 16, height: 16)
        switch icon {
        case .symbol(let name):
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .regular)
            return NSImage(systemSymbolName: name, accessibilityDescription: title)?
                .withSymbolConfiguration(config)
        case .file(let path):
            let img = NSWorkspace.shared.icon(forFile: path)
            img.size = target
            return img
        case .image(let path, _):
            guard let img = NSImage(contentsOfFile: path) else { return nil }
            img.size = target
            return img
        case .asset(let name):
            guard let img = NSImage(named: name) else { return nil }
            img.size = target
            return img
        case .thumbnail(_, let data):
            guard let img = NSImage(data: data) else { return nil }
            img.size = target
            return img
        case .custom, .blank:
            return nil
        }
    }

    private static func parseShortcut(_ raw: String) -> (key: String, modifiers: NSEvent.ModifierFlags) {
        var modifiers: NSEvent.ModifierFlags = []
        var key = ""
        for ch in raw {
            switch ch {
            case "⌘": modifiers.insert(.command)
            case "⌥": modifiers.insert(.option)
            case "⌃": modifiers.insert(.control)
            case "⇧": modifiers.insert(.shift)
            case "↩": key = "\r"
            case "⌫": key = String(UnicodeScalar(NSBackspaceCharacter)!)
            case "⌦": key = String(UnicodeScalar(NSDeleteCharacter)!)
            case "⎋": key = "\u{1b}"
            case "⇥": key = "\t"
            case " ": key = " "
            default: key.append(ch.lowercased())
            }
        }
        return (key, modifiers)
    }
}
