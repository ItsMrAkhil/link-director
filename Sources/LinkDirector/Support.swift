import AppKit

// Small helpers shared by the picker, the menu bar menu, the notice and Settings.

extension URL {
    /// The host in lower case, without "www.": the key rules and "last used" are stored under.
    var siteKey: String { Rule.bare(host ?? "") }

    /// The site, or the file name for a local file.
    var siteName: String { siteKey.isEmpty ? lastPathComponent : siteKey }

    /// "github.com/acme/pull/218": the site and path, for menus and notices.
    var shortDisplay: String {
        guard !siteKey.isEmpty else { return lastPathComponent }
        var s = siteKey + path
        if s.hasSuffix("/") { s.removeLast() }
        return s
    }

    /// "Google Chrome" for /Applications/Google Chrome.app.
    var appDisplayName: String {
        let name = FileManager.default.displayName(atPath: path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }
}

extension Array {
    /// The elements that pass, then the rest, each in their original order.
    func partitioned(by test: (Element) -> Bool) -> (matching: [Element], rest: [Element]) {
        var yes: [Element] = [], no: [Element] = []
        for e in self { if test(e) { yes.append(e) } else { no.append(e) } }
        return (yes, no)
    }
}

/// App icons, looked up once: SwiftUI asks for them on every redraw.
enum AppIcon {
    private static var cache: [String: NSImage] = [:]

    static func of(_ appURL: URL) -> NSImage {
        if let icon = cache[appURL.path] { return icon }
        let icon = NSWorkspace.shared.icon(forFile: appURL.path)
        cache[appURL.path] = icon
        return icon
    }

    /// Forget them, so an updated app shows its new icon.
    static func reset() { cache.removeAll() }
}

extension NSScreen {
    /// The usable area of the screen the pointer is on.
    static var pointerArea: NSRect {
        let p = NSEvent.mouseLocation
        let screen = screens.first { NSMouseInRect(p, $0.frame, false) } ?? main
        return screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    }
}

extension NSPanel {
    /// A borderless, shadowed panel sized to its content, that floats over every space and full-screen app.
    convenience init(floating content: NSView, level: NSWindow.Level) {
        content.layoutSubtreeIfNeeded()
        self.init(contentRect: NSRect(origin: .zero, size: content.fittingSize),
                  styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        self.level = level
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        contentView = content
    }
}

/// A borderless panel that can still take keyboard focus.
final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    var onKey: ((NSEvent) -> Bool)?

    /// Keys nothing else took come here last; hand them to the owner instead of beeping.
    override func keyDown(with event: NSEvent) { _ = onKey?(event) }
    override func noResponder(for eventSelector: Selector) {}
}

/// Event monitors and notification observers that go away together when a panel closes.
final class MonitorBag {
    private var monitors: [Any] = []
    private var observers: [NSObjectProtocol] = []

    /// Events sent to Link Director's own windows. Return nil to stop an event there.
    func local(_ mask: NSEvent.EventTypeMask, _ handler: @escaping (NSEvent) -> NSEvent?) {
        if let m = NSEvent.addLocalMonitorForEvents(matching: mask, handler: handler) { monitors.append(m) }
    }

    /// Events sent to other apps: seen, not changed.
    func global(_ mask: NSEvent.EventTypeMask, _ handler: @escaping (NSEvent) -> Void) {
        if let m = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: handler) { monitors.append(m) }
    }

    func observe(_ name: Notification.Name, _ handler: @escaping () -> Void) {
        observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in handler() })
    }

    func removeAll() {
        monitors.forEach(NSEvent.removeMonitor)
        observers.forEach(NotificationCenter.default.removeObserver)
        monitors.removeAll()
        observers.removeAll()
    }

    deinit { removeAll() }
}

/// One entry of a menu built from closures.
struct MenuChoice {
    let title: String
    var image: NSImage? = nil
    var checked = false
    var separatorBefore = false
    let run: () -> Void
}

final class ClosureMenuItem: NSMenuItem {
    private let run: () -> Void

    init(_ title: String, run: @escaping () -> Void) {
        self.run = run
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func fire() { run() }
}

extension NSMenu {
    convenience init(choices: [MenuChoice]) {
        self.init()
        autoenablesItems = false
        for c in choices {
            if c.separatorBefore { addItem(.separator()) }
            let item = ClosureMenuItem(c.title, run: c.run)
            item.state = c.checked ? .on : .off
            if let image = c.image?.copy() as? NSImage {
                image.size = NSSize(width: 16, height: 16)
                item.image = image
            }
            addItem(item)
        }
    }

    /// Opens like a pop-up button, with the ticked choice over the view.
    func popUp(over view: NSView, dx: CGFloat = 0) {
        let checked = items.first { $0.state == .on }
        popUp(positioning: checked, at: NSPoint(x: dx, y: view.isFlipped ? view.bounds.height - 3 : 3), in: view)
    }

    /// Opens to the right of the view, like a submenu.
    func popUp(beside view: NSView) {
        popUp(positioning: nil, at: NSPoint(x: view.bounds.width + 4, y: view.isFlipped ? -4 : view.bounds.height + 4), in: view)
    }
}
