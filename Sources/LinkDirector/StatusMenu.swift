import AppKit
import Carbon.HIToolbox
import SwiftUI

/// The menu under the menu bar icon, drawn like the design instead of a plain NSMenu.
final class StatusMenu: NSObject {
    static let shared = StatusMenu()

    private var panel: KeyPanel?
    private let monitors = MonitorBag()
    private weak var button: NSStatusBarButton?
    private var opened: Date?

    var isShowing: Bool { panel != nil }

    func toggle(from button: NSStatusBarButton) {
        // One click can send the action twice (press and release); ignore the echo.
        if let opened, Date().timeIntervalSince(opened) < 0.4 { return }
        if isShowing { close(); return }
        // Show once the click has finished, with Link Director brought forward: macOS doesn't
        // put a window from a background app on screen.
        opened = Date()
        DispatchQueue.main.async { [weak self] in
            NSApp.activate(ignoringOtherApps: true)
            self?.show(from: button)
        }
    }

    func show(from button: NSStatusBarButton) {
        close()
        self.button = button
        Store.shared.refreshDefault()

        let p = KeyPanel(floating: FirstClickHostingView(rootView: StatusMenuView(close: { [weak self] in self?.close() })),
                         level: .popUpMenu)
        let size = p.frame.size

        // Left edge under the icon, like a menu; kept on screen.
        var origin = NSPoint(x: 0, y: 0)
        if let w = button.window {
            let r = w.convertToScreen(button.convert(button.bounds, to: nil))
            let screen = NSScreen.screens.first { $0.frame.contains(NSPoint(x: r.midX, y: r.midY)) } ?? w.screen ?? NSScreen.main
            let area = screen?.frame ?? r
            origin = NSPoint(x: min(max(r.minX - 6, area.minX + 6), area.maxX - size.width - 6), y: r.minY - 5 - size.height)
        }
        p.setFrameOrigin(origin)
        panel = p
        opened = Date()
        button.highlight(true)
        p.orderFrontRegardless()
        p.makeKey()

        // Close on a click anywhere else, or esc.
        monitors.global([.leftMouseDown, .rightMouseDown]) { [weak self] _ in self?.close() }
        monitors.local(.keyDown) { [weak self] e in
            guard Int(e.keyCode) == kVK_Escape else { return e }
            self?.close()
            return nil
        }
        // Clicks in our other windows (Settings) also close it; clicks on the icon toggle it.
        monitors.local([.leftMouseDown, .rightMouseDown]) { [weak self] e in
            guard let self, let panel = self.panel else { return e }
            if e.window !== panel && e.window !== self.button?.window { self.close() }
            return e
        }
    }

    func close() {
        monitors.removeAll()
        button?.highlight(false)
        panel?.orderOut(nil)
        panel = nil
    }
}

struct StatusMenuView: View {
    @ObservedObject private var store = Store.shared
    let close: () -> Void

    @Environment(\.colorScheme) private var scheme
    private let divider = Color.primary.opacity(0.1)

    /// Buy Me a Coffee. Settings then asks whether they bought one. Not in the App Store build.
    @ViewBuilder private var coffeeRow: some View {
        if let support = Distribution.supportURL {
            MenuRow(title: "Buy Me a Coffee…", icon: Distribution.supportIcon(dark: scheme == .dark)) {
                run {
                    NSWorkspace.shared.open(support)
                    SettingsState.shared.coffee = .asked
                }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            // At the top, except during the break after someone said they bought one.
            if !store.prefs.supportOnBreak() {
                coffeeRow
                if Distribution.supportURL != nil { line }
            }
            header
            line
            if let update = store.availableUpdate {
                MenuRow(title: "Link Director \(update.version) is available", detail: "You have \(Updater.currentVersion) · Install and relaunch",
                        icon: NSApp.applicationIconImage, trailingGlyph: "download-circle-01") {
                    run { Updater.shared.check() }
                }
                line
            }
            // Only matters while links skip the picker.
            if !store.pickerActive {
                heading(store.isPaused ? "While paused, links open in" : "Links open in")
                if let fb = store.fallback { FallbackRow(current: fb) }
                line
            }
            heading("Recent links")
            if store.recent.isEmpty {
                Text("Links you open show up here")
                    .font(.system(size: 12)).foregroundStyle(.secondary)
                    .padding(.horizontal, 10).frame(height: 26, alignment: .leading)
                    .padding(.top, -2)
            } else {
                ForEach(store.recent) { r in recentRow(r) }
            }
            MenuRow(title: "Open last link in another browser…", glyph: "link-square-02", shortcut: "⌥⌘L", enabled: !store.recent.isEmpty) {
                run { PickerWindow.shared.reopenLast() }
            }
            line
            if store.isPaused {
                MenuRow(title: "Resume picker", glyph: "play-circle") { store.resume() }
            } else if store.prefs.askEnabled {
                PauseRow(close: close)
            }
            if !store.isDefaultBrowser {
                MenuRow(title: "Make Link Director your default browser…", glyph: "internet") {
                    run { DefaultBrowser.make { store.refreshDefault() } }
                }
            }
            if !Distribution.isAppStore {
                MenuRow(title: "Check for Updates…", glyph: "reload") {
                    run { Updater.shared.check() }
                }
            }
            if store.prefs.supportOnBreak() { coffeeRow }
            MenuRow(title: "Settings…", glyph: "settings-01", shortcut: "⌘,") { run { SettingsWindow.shared.show() } }
            line
            MenuRow(title: "Quit Link Director", glyph: "power", shortcut: "⌘Q") { NSApp.terminate(nil) }
        }
        .padding(6)
        .frame(width: 320)
        .background(VisualEffect(material: .menu))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.5))
    }

    private func run(_ action: @escaping () -> Void) {
        close()
        DispatchQueue.main.async(execute: action)
    }

    private var line: some View {
        Rectangle().fill(divider).frame(height: 1).padding(.horizontal, 10).padding(.vertical, 4)
    }

    private func heading(_ s: String) -> some View {
        Text(s).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            .padding(.horizontal, 10).padding(.top, 6).padding(.bottom, 2)
    }

    private var statusLine: String {
        if store.isPaused { return "Paused until \(store.pausedUntilText)" }
        if !store.prefs.askEnabled { return "Off: links open in \(store.fallback.map(store.name(for:)) ?? "your browser")" }
        return "Shows the picker for every link"
    }

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Ask where to open links").font(.system(size: 13, weight: .semibold))
                Text(statusLine).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            LDSwitch(isOn: Binding(get: { store.pickerActive }, set: store.setPickerActive))
        }
        .padding(.horizontal, 10).padding(.top, 8).padding(.bottom, 10)
    }

    private func recentRow(_ r: RecentLink) -> some View {
        MenuRow(title: r.url.shortDisplay, detail: r.openedIn + (r.source.map { " · from \($0)" } ?? ""),
                icon: store.icon(forOptionID: r.targetID), trailing: Self.ago(r.date)) {
            run { PickerWindow.shared.show(url: r.url, source: nil, includeApp: true) }
        }
        .help(r.url.absoluteString)
    }

    static func ago(_ d: Date) -> String {
        let s = Int(Date().timeIntervalSince(d))
        if s < 60 { return "now" }
        if s < 3600 { return "\(s / 60)m" }
        if s < 86400 { return "\(s / 3600)h" }
        return "\(s / 86400)d"
    }
}

/// One row of the menu: highlights blue on hover, like a native menu item.
struct MenuRow: View {
    let title: String
    var detail: String? = nil
    var icon: NSImage? = nil
    /// A line icon from Resources/Icons in the icon's place, for rows that act rather than open a link.
    var glyph: String? = nil
    var trailing: String? = nil
    var shortcut: String? = nil
    /// A symbol at the right edge: a submenu arrow or pop-up chevrons.
    var symbol: String? = nil
    /// A line icon from Resources/Icons at the right edge.
    var trailingGlyph: String? = nil
    var enabled = true
    /// Set for rows that open an NSMenu from themselves.
    var anchor: AnchorHolder? = nil
    let action: () -> Void
    @State private var hover = false

    var body: some View {
        let on = hover && enabled
        let quiet = on ? Color.white.opacity(0.88) : Color.secondary
        HStack(spacing: 8) {
            if let icon {
                Image(nsImage: icon).resizable().interpolation(.high).frame(width: 18, height: 18)
            } else if let glyph {
                LineIcon(name: glyph, size: 16).frame(width: 18, height: 18)
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.system(size: 13)).lineLimit(1).truncationMode(.middle)
                if let detail {
                    Text(detail).font(.system(size: 11)).lineLimit(1).foregroundStyle(quiet)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let t = trailing ?? shortcut {
                Text(t).font(.system(size: trailing != nil ? 11 : 12)).foregroundStyle(quiet)
            }
            if let symbol {
                Image(systemName: symbol).font(.system(size: 9.5, weight: .semibold)).foregroundStyle(quiet)
            }
            if let trailingGlyph {
                LineIcon(name: trailingGlyph, size: 14).foregroundStyle(quiet)
            }
        }
        .foregroundStyle(on ? Color.white : (enabled ? Color.primary : Color.secondary))
        .padding(.horizontal, 10)
        .frame(height: detail == nil ? 26 : 40)
        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(on ? T.accent : Color.clear))
        .background { if let anchor { AnchorView(holder: anchor) } }
        .contentShape(Rectangle())
        .onHover { hover = $0 }
        .onTapGesture { if enabled { action() } }
        .pointerCursor(enabled)
    }
}

/// A Hugeicons line icon (MIT, see Resources/Icons/LICENSE.md), tinted like text.
/// Draws nothing when the app runs without its bundle, as in `swift run`.
struct LineIcon: View {
    let name: String
    let size: CGFloat

    private static var cache: [String: NSImage] = [:]

    static func image(_ name: String) -> NSImage? {
        if let hit = cache[name] { return hit }
        guard let url = Bundle.main.url(forResource: name, withExtension: "pdf", subdirectory: "Icons"),
              let image = NSImage(contentsOf: url) else { return nil }
        image.isTemplate = true
        cache[name] = image
        return image
    }

    var body: some View {
        Group {
            if let image = Self.image(name) {
                Image(nsImage: image).renderingMode(.template).resizable().interpolation(.high)
            } else {
                Color.clear
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// The browser links go to when the picker is off; click to change it.
struct FallbackRow: View {
    @ObservedObject private var store = Store.shared
    let current: BrowserProfile
    @State private var anchor = AnchorHolder()

    var body: some View {
        MenuRow(title: store.name(for: current), icon: current.icon, symbol: "chevron.up.chevron.down", anchor: anchor) {
            guard let v = anchor.view else { return }
            NSMenu(choices: store.visibleBrowsers.map { b in
                MenuChoice(title: store.name(for: b), image: b.icon, checked: b.id == current.id) { store.prefs.fallbackID = b.id }
            }).popUp(over: v)
        }
        .help("Where links open when the picker is off or paused")
    }
}

/// "Pause picker" with a menu of how long.
struct PauseRow: View {
    @ObservedObject private var store = Store.shared
    let close: () -> Void
    @State private var anchor = AnchorHolder()

    var body: some View {
        MenuRow(title: "Pause picker", glyph: "pause-circle", symbol: "chevron.right", anchor: anchor) {
            guard let v = anchor.view else { return }
            let hours = [1, 2, 4, 8].map { h in
                MenuChoice(title: h == 1 ? "For 1 hour" : "For \(h) hours") { store.pause(for: TimeInterval(h) * 3600); close() }
            }
            let tomorrow = MenuChoice(title: "Until tomorrow, 9:00 AM", separatorBefore: true) { store.pauseUntilTomorrow(); close() }
            NSMenu(choices: hours + [tomorrow]).popUp(beside: v)
        }
    }
}
