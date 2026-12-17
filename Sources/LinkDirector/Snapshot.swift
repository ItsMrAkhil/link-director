import AppKit
import SwiftUI

/// `LinkDirector --snapshot <folder>` draws the main screens to PNG files, for checking the UI
/// without clicking links.
enum Snapshot {
    static func run(to folder: String) {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let dir = URL(fileURLWithPath: folder)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // Draw from a copy of the settings, so nothing the views touch is saved to the real file.
        let real = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Link Director/settings.json")
        let copy = FileManager.default.temporaryDirectory.appendingPathComponent("linkdirector-snapshot-settings.json")
        try? FileManager.default.removeItem(at: copy)
        try? FileManager.default.copyItem(at: real, to: copy)
        if ProcessInfo.processInfo.environment["LINKDIRECTOR_SETTINGS"] == nil { setenv("LINKDIRECTOR_SETTINGS", copy.path, 1) }
        let store = Store.shared
        // Sample recent links, saved only to the snapshot's copy of the settings. Demo mode always
        // uses them, so screenshots never show your own links.
        let demo = ProcessInfo.processInfo.environment["LINKDIRECTOR_DEMO"] != nil
        if store.prefs.recent.isEmpty || demo, let b = store.visibleBrowsers.first {
            let now = Date()
            store.prefs.recent = [
                RecentLink(url: URL(string: "https://www.figma.com/design/8x2Hq/Checkout-flow")!, openedIn: "Figma", targetID: "app:figma",
                           source: "Slack", date: now.addingTimeInterval(-120)),
                RecentLink(url: URL(string: "https://github.com/acme/checkout/pull/218")!, openedIn: store.name(for: b), targetID: b.id,
                           source: "Mail", date: now.addingTimeInterval(-900)),
                RecentLink(url: URL(string: "https://docs.google.com/document/d/1Qx")!, openedIn: store.name(for: b) + " (private)",
                           targetID: b.id, source: nil, date: now.addingTimeInterval(-3700)),
            ]
        }

        let url = URL(string: "https://www.figma.com/design/8x2Hq/Checkout-flow?node-id=1-2")!
        let slack = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.tinyspeck.slackmacgap")
        let source = LinkSource(name: "Slack", bundleID: "com.tinyspeck.slackmacgap",
                                icon: slack.map(AppIcon.of))

        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            let look = NSAppearance(named: appearance)!

            let model = PickerModel(url: url, source: source, showSource: true, options: PickerWindow.options(for: url, includeApp: true))
            model.selection = 0
            save(PickerView(model: model), look: look, background: true, to: dir.appendingPathComponent("picker-\(name).png"))

            let timed = PickerModel(url: url, source: source, showSource: true, options: PickerWindow.options(for: url, includeApp: true))
            timed.selection = 0
            timed.countdown = 0.62
            save(PickerView(model: timed), look: look, background: true, to: dir.appendingPathComponent("picker-countdown-\(name).png"))
            save(PickerView(model: model, metrics: .compact), look: look, background: true, to: dir.appendingPathComponent("picker-compact-\(name).png"))
            save(PickerView(model: timed, metrics: .compact), look: look, background: true,
                 to: dir.appendingPathComponent("picker-compact-countdown-\(name).png"))

            let priv = PickerModel(url: url, source: source, showSource: true, options: PickerWindow.options(for: url, includeApp: true))
            priv.selection = 1
            priv.optionHeld = true
            save(PickerView(model: priv), look: look, background: true, to: dir.appendingPathComponent("picker-private-\(name).png"))

            let filtered = PickerModel(url: url, source: nil, showSource: true, options: PickerWindow.options(for: url, includeApp: true))
            filtered.query = "br"
            save(PickerView(model: filtered), look: look, background: true, to: dir.appendingPathComponent("picker-filter-\(name).png"))

            if let m = store.appTarget(for: URL(string: "https://zoom.us/j/84213377")!) {
                save(NoticeView(title: "Opened in \(m.target.title)", subtitle: "zoom.us/j/84213377", icon: m.target.icon,
                                action: "Choose a browser", onAction: {}, onClose: {}),
                     look: look, background: true, to: dir.appendingPathComponent("notice-\(name).png"))
            }

            save(StatusMenuView(close: {}), look: look, background: true, to: dir.appendingPathComponent("menu-\(name).png"))

            for tab in SettingsTab.allCases {
                SettingsState.shared.tab = tab
                save(SettingsView(), look: look, background: false, to: dir.appendingPathComponent("settings-\(tab.rawValue)-\(name).png"))
            }

            // The Buy Me a Coffee banner after its button is clicked, and after "Yes, I did".
            if Distribution.supportURL != nil {
                SettingsState.shared.tab = .general
                for step in [SettingsState.CoffeeStep.asked, .thanked] {
                    SettingsState.shared.coffee = step
                    save(SettingsView(), look: look, background: false, to: dir.appendingPathComponent("settings-general-coffee-\(step)-\(name).png"))
                }
                SettingsState.shared.coffee = .invite
            }

            // One browser switched off from its row.
            if let b = store.browsers.last {
                store.setVisible(b, false)
                SettingsState.shared.tab = .browsers
                save(SettingsView(), look: look, background: false, to: dir.appendingPathComponent("settings-browsers-hidden-\(name).png"))
                store.setVisible(b, true)
            }

            // With a newer release waiting, as after an update check.
            let latest = store.prefs.latestRelease
            store.prefs.latestRelease = Release(version: "9.0.0", url: Updater.releasesPage)
            save(StatusMenuView(close: {}), look: look, background: true, to: dir.appendingPathComponent("menu-update-\(name).png"))
            SettingsState.shared.tab = .general
            save(SettingsView(), look: look, background: false, to: dir.appendingPathComponent("settings-general-update-\(name).png"))
            save(NoticeView(title: "Link Director 9.0.0 is available", subtitle: "You have \(Updater.currentVersion)",
                            icon: NSApp.applicationIconImage, action: "Download", onAction: {}, onClose: {}),
                 look: look, background: true, to: dir.appendingPathComponent("notice-update-\(name).png"))
            store.prefs.latestRelease = latest
        }
        // The menu bar icon at real size and 2x, black as a template image draws it.
        let glyph = Glyph.menuBar()
        for scale in [1, 2] {
            let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 18 * scale, pixelsHigh: 18 * scale, bitsPerSample: 8,
                                       samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                       bytesPerRow: 0, bitsPerPixel: 0)!
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
            glyph.draw(in: NSRect(x: 0, y: 0, width: 18 * scale, height: 18 * scale))
            NSGraphicsContext.restoreGraphicsState()
            try? rep.representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent("menubar-icon@\(scale)x.png"))
        }
        print("Saved snapshots to \(dir.path)")
    }

    /// `--window-shot <png>`: the real Settings window, title bar included. Exits when done.
    static func settingsWindow(to png: String, tab: SettingsTab?, scrollToBottom: Bool) -> Never {
        _ = NSApplication.shared
        SettingsWindow.shared.show(tab: tab)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            guard let frame = SettingsWindow.shared.contentView?.superview else { exit(1) }
            if scrollToBottom {
                func scrollViews(_ v: NSView) -> [NSScrollView] { (v as? NSScrollView).map { [$0] } ?? v.subviews.flatMap(scrollViews) }
                for doc in scrollViews(frame).compactMap(\.documentView) {
                    doc.scroll(NSPoint(x: 0, y: doc.isFlipped ? doc.bounds.height : 0))
                }
                frame.displayIfNeeded()
            }
            write(frame, to: URL(fileURLWithPath: png))
            exit(0)
        }
        NSApp.run()
        exit(0)
    }

    /// `LinkDirector --demo-frames <folder>`: the picker and a notice in dark mode on a clear
    /// background, for Tools/make-demo.swift to put together. Run with LINKDIRECTOR_DEMO=1.
    static func demoFrames(to folder: String) {
        NSApplication.shared.setActivationPolicy(.accessory)
        let dir = URL(fileURLWithPath: folder)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if ProcessInfo.processInfo.environment["LINKDIRECTOR_SETTINGS"] == nil {
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent("linkdirector-demo-settings.json")
            try? FileManager.default.removeItem(at: copy)
            setenv("LINKDIRECTOR_SETTINGS", copy.path, 1)
        }
        let store = Store.shared
        let look = NSAppearance(named: .darkAqua)!
        let slack = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.tinyspeck.slackmacgap")
        let source = LinkSource(name: "Slack", bundleID: "com.tinyspeck.slackmacgap", icon: slack.map(AppIcon.of))
        let docs = URL(string: "https://docs.google.com/document/d/1Qx7rT/Q3-roadmap")!
        for (i, sel) in [1, 0].enumerated() {
            let m = PickerModel(url: docs, source: source, showSource: true, options: PickerWindow.options(for: docs, includeApp: true))
            m.selection = sel
            saveClear(PickerView(model: m), look: look, to: dir.appendingPathComponent("picker-\(i).png"))
        }
        if let m = store.appTarget(for: URL(string: "https://zoom.us/j/84213377")!) {
            saveClear(NoticeView(title: "Opened in \(m.target.title)", subtitle: "zoom.us/j/84213377", icon: m.target.icon,
                                 action: "Choose a browser", onAction: {}, onClose: {}),
                      look: look, to: dir.appendingPathComponent("notice-zoom.png"))
        }
        if let chrome = store.visibleBrowsers.first(where: { $0.bundleID == "com.google.Chrome" }) {
            let icon = chrome.icon
            icon.size = NSSize(width: 256, height: 256)
            if let tiff = icon.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) {
                try? rep.representation(using: .png, properties: [:])?.write(to: dir.appendingPathComponent("chrome-icon.png"))
            }
        }
        print("Saved demo frames to \(dir.path)")
    }

    /// Like `save`, on a clear background with no padding.
    private static func saveClear<V: View>(_ view: V, look: NSAppearance, to file: URL) {
        let host = NSHostingView(rootView: view)
        host.appearance = look
        host.layoutSubtreeIfNeeded()
        let size = host.fittingSize
        let window = NSWindow(contentRect: NSRect(x: -10000, y: -10000, width: size.width, height: size.height),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = look
        window.isOpaque = false
        window.backgroundColor = .clear
        host.frame = NSRect(origin: .zero, size: size)
        window.contentView = host
        window.orderFrontRegardless()
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        write(host, to: file)
        window.orderOut(nil)
    }

    private static func write(_ view: NSView, to file: URL) {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: file)
    }

    private static func save<V: View>(_ view: V, look: NSAppearance, background: Bool, to file: URL) {
        let host = NSHostingView(rootView: view)
        host.appearance = look
        host.layoutSubtreeIfNeeded()
        let size = host.fittingSize
        let pad: CGFloat = background ? 24 : 0
        let window = NSWindow(contentRect: NSRect(x: -10000, y: -10000, width: size.width + pad * 2, height: size.height + pad * 2),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = look
        let container = NSView(frame: NSRect(x: 0, y: 0, width: size.width + pad * 2, height: size.height + pad * 2))
        container.wantsLayer = true
        container.layer?.backgroundColor = (look.name == .darkAqua ? NSColor(white: 0.12, alpha: 1) : NSColor(white: 0.86, alpha: 1)).cgColor
        host.frame = NSRect(x: pad, y: pad, width: size.width, height: size.height)
        container.addSubview(host)
        window.contentView = container
        window.orderFrontRegardless()
        container.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        write(container, to: file)
        window.orderOut(nil)
    }
}
