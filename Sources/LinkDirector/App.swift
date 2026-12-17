import AppKit
import ServiceManagement
import Carbon.HIToolbox

@main
enum LinkDirectorMain {
    static func main() {
        let args = CommandLine.arguments
        func value(after flag: String) -> String? {
            args.firstIndex(of: flag).flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil }
        }
        // Checks for development, run from a terminal.
        if args.contains("--list") { CLI.list(); exit(0) }
        if args.contains("--check-updates") { CLI.checkUpdates() }
        if args.contains("--check-sounds") { print(Sounds.describe()); exit(0) }
        if let what = value(after: "--login-item") { CLI.loginItem(what); exit(0) }
        if let url = value(after: "--route") { CLI.route(url); exit(0) }
        if let dir = value(after: "--snapshot") { Snapshot.run(to: dir); exit(0) }
        if let dir = value(after: "--demo-frames") { Snapshot.demoFrames(to: dir); exit(0) }
        if let png = value(after: "--window-shot") {
            Snapshot.settingsWindow(to: png, tab: value(after: "--tab").flatMap(SettingsTab.init(rawValue:)),
                                    scrollToBottom: args.contains("--scroll-bottom"))
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Links arrive as a "get URL" Apple event; the event also says which app sent it.
        NSAppleEventManager.shared().setEventHandler(self, andSelector: #selector(handleGetURL(_:withReply:)),
                                                     forEventClass: AEEventClass(kInternetEventClass), andEventID: AEEventID(kAEGetURL))
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Store.shared.applyAppearance()
        NSApp.mainMenu = MainMenu.make()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = Glyph.menuBar()
        statusItem.button?.image?.accessibilityDescription = "Link Director"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusClicked(_:))

        HotKey.register { PickerWindow.shared.reopenLast() }
        Store.shared.startWatchingBrowsers()
        Updater.shared.start()

        if !Store.shared.prefs.onboarded {
            Store.shared.prefs.onboarded = true
            SettingsWindow.shared.show(tab: .general)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        SettingsWindow.shared.show()
        return true
    }

    /// Local .html files, when Link Director handles them.
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls { Router.shared.handle(url, source: nil) }
    }

    @objc private func handleGetURL(_ event: NSAppleEventDescriptor, withReply reply: NSAppleEventDescriptor) {
        guard let text = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let url = URL(string: text) ?? URL(string: text.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) ?? "") else { return }
        var source: LinkSource?
        if let pid = event.attributeDescriptor(forKeyword: AEKeyword(keySenderPIDAttr))?.int32Value,
           let app = SourceApp.find(from: pid_t(pid)) {
            source = LinkSource(name: app.localizedName ?? "", bundleID: app.bundleIdentifier, icon: app.icon)
        }
        Router.shared.handle(url, source: source)
    }

    @objc private func statusClicked(_ sender: NSStatusBarButton) {
        StatusMenu.shared.toggle(from: sender)
    }
}

enum MainMenu {
    /// Agent apps still need Edit and Window menus for ⌘C, ⌘V and ⌘W to work in Settings.
    static func make() -> NSMenu {
        let main = NSMenu()

        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Settings…", action: #selector(SettingsWindow.showFromMenu), keyEquivalent: ",").target = SettingsWindow.shared
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Link Director", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        main.addItem(withTitle: "Link Director", action: nil, keyEquivalent: "").submenu = appMenu

        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        main.addItem(withTitle: "Edit", action: nil, keyEquivalent: "").submenu = edit

        let window = NSMenu(title: "Window")
        window.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        window.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        main.addItem(withTitle: "Window", action: nil, keyEquivalent: "").submenu = window
        return main
    }
}

enum Glyph {
    /// The menu bar symbol: a megaphone with two sound waves over a chain link, as on the app icon.
    /// Drawn as a template image in an 18-point square, y up.
    static func menuBar() -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.set()
            chain(center: NSPoint(x: 9, y: 4.3), length: 7.4, width: 4.1, apart: 6.2, line: 1.6)
            megaphone(origin: NSPoint(x: 2.6, y: 12), size: 7.6, angle: 10)
            waves(from: NSPoint(x: 10, y: 13.3), size: 6.2, angle: 10, line: 1.4)
            return true
        }
        img.isTemplate = true
        return img
    }

    /// Two side-by-side links that overlap, each a stroked capsule.
    private static func chain(center c: NSPoint, length: CGFloat, width: CGFloat, apart: CGFloat, line: CGFloat) {
        for sign in [-1.0, 1.0] as [CGFloat] {
            let link = NSBezierPath(roundedRect: NSRect(x: c.x + sign * apart / 2 - length / 2, y: c.y - width / 2,
                                                        width: length, height: width),
                                    xRadius: width / 2, yRadius: width / 2)
            link.lineWidth = line
            link.stroke()
        }
    }

    /// A rounded megaphone pointing along +x from `o`, `u` long, turned by `angle` degrees.
    private static func megaphone(origin o: NSPoint, size u: CGFloat, angle: CGFloat) {
        let body = NSBezierPath()
        body.move(to: NSPoint(x: 0.04 * u, y: 0.15 * u))
        body.line(to: NSPoint(x: 0.26 * u, y: 0.15 * u))
        body.line(to: NSPoint(x: 0.9 * u, y: 0.42 * u))
        body.curve(to: NSPoint(x: 0.9 * u, y: -0.42 * u),
                   controlPoint1: NSPoint(x: 1.02 * u, y: 0.16 * u), controlPoint2: NSPoint(x: 1.02 * u, y: -0.16 * u))
        body.line(to: NSPoint(x: 0.26 * u, y: -0.15 * u))
        body.line(to: NSPoint(x: 0.04 * u, y: -0.15 * u))
        body.close()
        let handle = NSBezierPath()
        handle.move(to: NSPoint(x: 0.3 * u, y: -0.2 * u))
        handle.line(to: NSPoint(x: 0.36 * u, y: -0.44 * u))
        var t = AffineTransform(translationByX: o.x, byY: o.y)
        t.rotate(byDegrees: angle)
        body.transform(using: t)
        handle.transform(using: t)
        // Filled, with a thin stroke of the same colour to round off every corner.
        body.lineJoinStyle = .round
        body.lineWidth = 0.9
        body.fill()
        body.stroke()
        handle.lineWidth = max(1.5, 0.14 * u)
        handle.lineCapStyle = .round
        handle.stroke()
    }

    /// Two arcs in front of the megaphone's mouth.
    private static func waves(from o: NSPoint, size u: CGFloat, angle: CGFloat, line: CGFloat) {
        for i in 0..<2 {
            let w = NSBezierPath()
            w.appendArc(withCenter: .zero, radius: u * (0.32 + 0.28 * CGFloat(i)), startAngle: -38, endAngle: 38)
            var t = AffineTransform(translationByX: o.x, byY: o.y)
            t.rotate(byDegrees: angle)
            w.transform(using: t)
            w.lineWidth = line
            w.lineCapStyle = .round
            w.stroke()
        }
    }
}

enum CLI {
    /// Asks GitHub for the latest release and compares it with this copy.
    static func checkUpdates() -> Never {
        Updater.fetchLatest { r in
            guard let r else { print("Couldn't reach GitHub"); exit(1) }
            let newer = Updater.isNewer(r.version, than: Updater.currentVersion)
            print("Latest release \(r.version), this copy \(Updater.currentVersion): \(newer ? "update available" : "up to date")")
            print(r.url.absoluteString)
            exit(0)
        }
        RunLoop.main.run()
        exit(1)
    }

    static func list() {
        let store = Store.shared
        print("Browsers (picker order):")
        var n = 0
        for b in store.browsers {
            let shown = store.isVisible(b)
            if shown { n += 1 }
            let key = shown ? (n <= 9 ? "\(n)" : " ") : "-"
            print("  [\(key)] \(b.displayName)  ·  \(b.engine.rawValue)\(b.profileDir.map { "  ·  profile \($0)" } ?? "")")
        }
        print("Apps for key 0:")
        for a in store.catalog {
            let installed = store.appURL(for: a) != nil
            print("  \(a.name): \(installed ? "installed" : "not installed"), \(store.mode(for: a).label.lowercased())")
        }
        print("Default browser: \(DefaultBrowser.isDefault ? "Link Director" : "another app")")
    }

    /// `--login-item status|on|off`: what macOS has for Open at login, after turning it on or off.
    static func loginItem(_ what: String) {
        let service = SMAppService.mainApp
        do {
            switch what {
            case "on": try service.register()
            case "off": try service.unregister()
            case "status": break
            default: print("Use status, on or off"); return
            }
        } catch {
            print("Failed: \(error.localizedDescription)")
        }
        print("Open at login: \(LoginItem.describe(service.status))")
    }

    static func route(_ text: String) {
        guard let url = URL(string: text) else { print("Not a URL: \(text)"); return }
        let cleaned = Router.shared.prepare(url)
        if cleaned != url { print("Cleaned: \(cleaned.absoluteString)") }
        if let m = Store.shared.appTarget(for: cleaned), case .app(_, _, let openURL) = m.target {
            print("App link: \(m.entry.name) → \(openURL.absoluteString)")
        } else if let e = Store.shared.allApps.first(where: { $0.transform(cleaned) != nil }), let u = e.transform(cleaned) {
            print("App link: \(e.name), not installed → \(u.absoluteString)")
        }
        let r = Router.shared.explain(url)
        print(r.lead + r.result)
    }
}

/// ⌥⌘L from any app: reopen the last link in the picker.
enum HotKey {
    private static var handler: () -> Void = {}
    private static var ref: EventHotKeyRef?

    static func register(_ run: @escaping () -> Void) {
        handler = run
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { HotKey.handler() }
            return noErr
        }, 1, &spec, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x4C44_4952), id: 1)
        RegisterEventHotKey(UInt32(kVK_ANSI_L), UInt32(cmdKey | optionKey), id, GetApplicationEventTarget(), 0, &ref)
    }
}

/// Finds the app a link came from. The sender is often not the app itself: `open` run in a
/// terminal, or an app's helper process. Walk up the parent processes to the first real app.
enum SourceApp {
    static func find(from pid: pid_t) -> NSRunningApplication? {
        var current = pid
        for _ in 0..<12 {
            guard current > 1 else { return nil }
            if let app = NSRunningApplication(processIdentifier: current) {
                if app.bundleIdentifier == Bundle.main.bundleIdentifier { return nil }
                if app.activationPolicy == .regular { return app }
            }
            guard let parent = parentPID(of: current), parent != current else { return nil }
            current = parent
        }
        return nil
    }

    private static func parentPID(of pid: pid_t) -> pid_t? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
        return info.kp_eproc.e_ppid
    }
}
