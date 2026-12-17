import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum SettingsTab: String, CaseIterable {
    case general, browsers, apps, rules
    var title: String { rawValue.capitalized }
}

final class SettingsState: ObservableObject {
    static let shared = SettingsState()
    @Published var tab: SettingsTab = .general
    /// Where the Buy Me a Coffee banner is: inviting, asking whether they bought one, or saying thanks.
    @Published var coffee: CoffeeStep = .invite

    enum CoffeeStep { case invite, asked, thanked }

    /// "Yes, I did": hide the banner for a while, after a moment to say thanks.
    func thank() {
        Store.shared.prefs.supportHiddenUntil = Date().addingTimeInterval(Prefs.supportBreak)
        withAnimation(.easeInOut(duration: 0.2)) { coffee = .thanked }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            withAnimation(.easeInOut(duration: 0.3)) { self?.coffee = .invite }
        }
    }

    /// Whether the banner shows: unless it's on its break, but still while saying thanks.
    func showsSupport(_ prefs: Prefs) -> Bool {
        Distribution.supportURL != nil && (!prefs.supportOnBreak() || coffee == .thanked)
    }
}

final class SettingsWindow: NSObject, NSWindowDelegate {
    static let shared = SettingsWindow()
    static let size = NSSize(width: 940, height: 640)
    private var window: NSWindow?

    /// The window's content, for `--window-shot`.
    var contentView: NSView? { window?.contentView }

    @objc func showFromMenu() { show() }

    func show(tab: SettingsTab? = nil) {
        if let tab { SettingsState.shared.tab = tab }
        if window == nil {
            let host = SettingsHostingView(rootView: SettingsView())
            host.sizingOptions = []     // the window sets the size, not the view
            let w = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size),
                             styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = "Link Director Settings"
            w.titleVisibility = .hidden
            w.titlebarAppearsTransparent = true
            // An empty unified toolbar makes the title bar 52pt tall with the traffic lights
            // centred in it, so they share one row with the tabs.
            let tb = NSToolbar(identifier: "settings")
            tb.showsBaselineSeparator = false
            w.toolbar = tb
            w.toolbarStyle = .unified
            w.contentView = host
            // The toolbar grows the frame by its height; the content runs under it, so keep the design's size.
            w.setFrame(NSRect(origin: w.frame.origin, size: Self.size), display: false)
            w.isReleasedWhenClosed = false
            // macOS would also move the window when the tabs in the title bar are dragged;
            // WindowDragArea moves it from the empty parts of the bar instead.
            w.isMovable = false
            // Open on the desktop you're on, instead of switching to the one it was last on.
            w.collectionBehavior.insert(.moveToActiveSpace)
            w.delegate = self
            w.center()
            window = w
        }
        Store.shared.refreshDefault()
        Store.shared.refreshBrowsers()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func windowDidBecomeKey(_ notification: Notification) { Store.shared.refreshDefault() }
}

/// The content runs under the title bar. A see-through view there would tell macOS that a
/// click can move the window, so only WindowDragArea moves it.
final class SettingsHostingView: NSHostingView<SettingsView> {
    override var mouseDownCanMoveWindow: Bool { false }
}

struct SettingsView: View {
    @ObservedObject private var state = SettingsState.shared
    @ObservedObject private var store = Store.shared

    var body: some View {
        VStack(spacing: 0) {
            topBar.zIndex(1)
            if let support = Distribution.supportURL, state.showsSupport(store.prefs) { SupportBanner(url: support) }
            Group {
                switch state.tab {
                case .general: GeneralPage()
                case .browsers: BrowsersPage()
                case .apps: AppsPage()
                case .rules: RulesPage()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Page backgrounds would otherwise stretch up under the title bar, over the tabs.
            .clipped()
        }
        .font(.system(size: 13))
        .foregroundStyle(T.text)
        .frame(width: SettingsWindow.size.width, height: SettingsWindow.size.height)
        .background(T.window)
        // Draw under the title bar: the tabs share its row with the traffic lights.
        .ignoresSafeArea()
        .environment(\.openURL, OpenURLAction { url in
            if url.scheme == "linkdirector", let tab = SettingsTab(rawValue: url.host ?? "") {
                state.tab = tab
                return .handled
            }
            return .systemAction
        })
    }

    /// The tabs, centred in the title bar, with drag areas on either side: none sits under the tabs.
    private var topBar: some View {
        HStack(spacing: 0) {
            WindowDragArea()
            tabs.fixedSize()
            WindowDragArea()
        }
        .frame(height: 52)
        .background(T.topBar)
        .hairline(.bottom, T.topBorder)
    }

    private var tabs: some View {
        HStack(spacing: 2) {
            ForEach(SettingsTab.allCases, id: \.self) { tab in
                let on = state.tab == tab
                Button { state.tab = tab } label: {
                    HStack(spacing: 6) {
                        TabGlyph(tab: tab).frame(width: 16, height: 16)
                            .foregroundStyle(on ? T.link : T.tabText)
                        Text(tab.title).font(.system(size: 13, weight: on ? .semibold : .medium))
                            .foregroundStyle(on ? T.text : T.tabText)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(on ? T.segOn : Color.clear)
                            .shadow(color: .black.opacity(on ? 0.12 : 0), radius: 1, y: 0.5)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointerCursor()
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(T.segBg))
    }
}

/// The four toolbar icons: outlines drawn on a 20×20 grid, and Apple's pencil and ruler for Rules.
struct TabGlyph: View {
    let tab: SettingsTab

    var body: some View {
        if tab == .rules {
            Image(systemName: "pencil.and.ruler").font(.system(size: 14, weight: .regular))
        } else {
            outline
        }
    }

    private var outline: some View {
        Canvas { ctx, size in
            let s = size.width / 20
            func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
            func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
                Path(roundedRect: CGRect(x: x * s, y: y * s, width: w * s, height: h * s), cornerRadius: r * s)
            }
            var p = Path()
            switch tab {
            case .general:
                // A gear: eight teeth around a hole.
                func polar(_ r: CGFloat, _ degrees: CGFloat) -> CGPoint {
                    let a = degrees * .pi / 180
                    return pt(10 + r * cos(a), 10 + r * sin(a))
                }
                for i in 0..<8 {
                    let a = CGFloat(i) * 45
                    let corners = [polar(5.6, a - 14), polar(7.5, a - 8), polar(7.5, a + 8), polar(5.6, a + 14)]
                    if i == 0 { p.move(to: corners[0]) } else { p.addLine(to: corners[0]) }
                    corners.dropFirst().forEach { p.addLine(to: $0) }
                }
                p.closeSubpath()
                p.addEllipse(in: CGRect(x: (10 - 2.4) * s, y: (10 - 2.4) * s, width: 4.8 * s, height: 4.8 * s))
            case .browsers:
                p.addPath(rr(2.5, 3.5, 15, 13, 2.5))
                p.move(to: pt(2.5, 7.5)); p.addLine(to: pt(17.5, 7.5))
            case .apps:
                for (x, y) in [(3.0, 3.0), (11.5, 3.0), (3.0, 11.5), (11.5, 11.5)] { p.addPath(rr(x, y, 5.5, 5.5, 1.5)) }
            case .rules:
                break
            }
            ctx.stroke(p, with: .foreground, style: StrokeStyle(lineWidth: 1.5 * s, lineCap: .round, lineJoin: .round))
        }
    }
}

// MARK: - Shared pieces

/// Buy Me a Coffee, in its own yellow, across the top of every Settings page. Not in the App Store build.
/// After the button is clicked it asks whether they bought one; "Yes, I did" thanks them and hides it
/// for `Prefs.supportBreak`. The app can't see payments, so it takes their word for it.
struct SupportBanner: View {
    let url: URL
    @ObservedObject private var state = SettingsState.shared
    @State private var hover = false
    @State private var shine = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Buy Me a Coffee's yellow and ink. The same in dark mode: it's their brand, and it stands out there too.
    private static let yellow = Color(red: 1, green: 0xDD / 255, blue: 0)
    private static let ink = Color(red: 0x0D / 255, green: 0x0C / 255, blue: 0x22 / 255)

    var body: some View {
        Group {
            switch state.coffee {
            case .invite: invite
            case .asked:
                strip {
                    message("Thanks for stopping by!", "Did you buy a coffee?")
                    Spacer(minLength: 8)
                    Button("Not yet") { withAnimation(.easeInOut(duration: 0.2)) { state.coffee = .invite } }
                        .buttonStyle(.plain).font(.system(size: 13, weight: .medium)).foregroundStyle(Self.ink)
                        .padding(.horizontal, 10).frame(height: 32).contentShape(Rectangle()).pointerCursor()
                    Button { state.thank() } label: { pill("Yes, I did", arrow: false) }
                        .buttonStyle(.plain).pointerCursor()
                }
            case .thanked:
                strip {
                    message("Thank you so much!", "It really helps. This banner will take a 30-day break.")
                    Spacer(minLength: 0)
                }
            }
        }
        .transition(.opacity)
    }

    /// The first look: the whole strip opens the page.
    private var invite: some View {
        Button {
            NSWorkspace.shared.open(url)
            withAnimation(.easeInOut(duration: 0.2)) { state.coffee = .asked }
        } label: {
            strip {
                message("Enjoying Link Director?", "It’s free, open source and made by one person. A coffee keeps it going.")
                Spacer(minLength: 8)
                pill("Buy me a coffee", arrow: true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .onHover { on in withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { hover = on } }
        .help("Opens buymeacoffee.com")
        .accessibilityLabel("Buy me a coffee")
        .task {
            // A light sweeps across the button every few seconds, to catch the eye.
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 4_000_000_000)
                var reset = Transaction()
                reset.disablesAnimations = true
                withTransaction(reset) { shine = false }
                withAnimation(.easeInOut(duration: 1.1)) { shine = true }
            }
        }
    }

    private func strip<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 12) {
            cup.frame(width: 26, height: 26)
            content()
        }
        .padding(.horizontal, PageInset.side)
        .frame(maxWidth: .infinity)
        .frame(height: 50)
        .background(Self.yellow)
    }

    private func message(_ title: String, _ detail: String) -> some View {
        Text("\(Text(title).fontWeight(.bold)) \(detail)")
            .font(.system(size: 13))
            .foregroundStyle(Self.ink)
            .lineLimit(1).minimumScaleFactor(0.85)
    }

    @ViewBuilder private var cup: some View {
        if let icon = Distribution.supportIcon(dark: false) {
            Image(nsImage: icon).resizable().interpolation(.high)
                .rotationEffect(.degrees(hover ? -10 : 0))
        } else {
            Image(systemName: "cup.and.saucer.fill").font(.system(size: 18)).foregroundStyle(Self.ink)
        }
    }

    private func pill(_ title: String, arrow: Bool) -> some View {
        HStack(spacing: 6) {
            Text(title).font(.system(size: 13, weight: .semibold))
            if arrow {
                Image(systemName: "arrow.right").font(.system(size: 11, weight: .bold))
                    .offset(x: hover ? 3 : 0)
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .frame(height: 32)
        .background(Capsule().fill(Self.ink))
        .overlay {
            if arrow {
                GeometryReader { g in
                    LinearGradient(colors: [.clear, .white.opacity(0.45), .clear], startPoint: .leading, endPoint: .trailing)
                        .frame(width: 40)
                        .rotationEffect(.degrees(20))
                        .offset(x: shine ? g.size.width + 40 : -80)
                }
                .clipShape(Capsule())
                .allowsHitTesting(false)
            }
        }
        .shadow(color: Self.ink.opacity(hover && arrow ? 0.35 : 0.2), radius: hover && arrow ? 6 : 3, y: 2)
        .scaleEffect(hover && arrow ? 1.05 : 1)
    }
}

struct PageTitle: View {
    let title: String
    var body: some View { Text(title).font(.system(size: 17, weight: .bold)) }
}

/// A bordered group with a grey header, like the design's sections.
struct SectionBox<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(T.headerText)
                .padding(.horizontal, 14).padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(T.headerBg)
            content
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(T.box, lineWidth: 1))
    }
}

struct SettingRow<Control: View>: View {
    let title: String
    var detail: String? = nil
    @ViewBuilder let control: Control

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail { Text(detail).note(11) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            control
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(minHeight: 44)
        .hairline(.top)
    }
}

struct InfoBox: View {
    let text: AttributedString
    var body: some View {
        Text(text).font(.system(size: 12)).lineSpacing(2).foregroundStyle(T.infoText).tint(T.link)
            .frame(maxWidth: .infinity, alignment: .leading)
            .callout(T.info, radius: 8)
    }
}

/// An app's logo: its own icon when it's installed, otherwise the copy bundled in
/// Contents/Resources/AppIcons (full-bleed squares, rounded here), otherwise its initials.
struct AppLogo: View {
    let app: AppEntry
    var size: CGFloat = 22

    var body: some View {
        if let icon = Store.shared.appIcon(for: app) {
            Image(nsImage: icon).resizable().interpolation(.high)
                .frame(width: size, height: size)
        } else if let img = Self.bundled(app.id) {
            // macOS icons leave a margin around the artwork; match it so rows line up.
            let inner = size * 0.82
            Image(nsImage: img).resizable().interpolation(.high)
                .frame(width: inner, height: inner)
                .clipShape(RoundedRectangle(cornerRadius: inner * 0.225, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: inner * 0.225, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
                .frame(width: size, height: size)
        } else {
            LetterGlyph(name: app.name, color: app.color, size: size, faded: true)
        }
    }

    private static var cache: [String: NSImage] = [:]
    static func bundled(_ id: String) -> NSImage? {
        if let i = cache[id] { return i }
        guard let url = Bundle.main.url(forResource: id, withExtension: "png", subdirectory: "AppIcons"),
              let i = NSImage(contentsOf: url) else { return nil }
        cache[id] = i
        return i
    }
}

/// A coloured square with a letter, for apps with no logo.
struct LetterGlyph: View {
    let name: String
    let color: UInt32
    var size: CGFloat = 22
    var faded = false
    var body: some View {
        Text(String(name.prefix(name.count > 5 ? 2 : 1)))
            .font(.system(size: size * 0.45, weight: .bold)).foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(RoundedRectangle(cornerRadius: size * 0.27, style: .continuous).fill(Color(nsColor: NSColor(hex: color))))
            .opacity(faded ? 0.5 : 1)
    }
}

func chooseApplication() -> URL? {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.application]
    panel.directoryURL = URL(fileURLWithPath: "/Applications")
    panel.canChooseDirectories = false
    panel.allowsMultipleSelection = false
    panel.prompt = "Add"
    NSApp.activate(ignoringOtherApps: true)
    return panel.runModal() == .OK ? panel.url : nil
}

// MARK: - General

struct GeneralPage: View {
    @ObservedObject private var store = Store.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PageTitle(title: "General")
            banner
                // The default browser can change in System Settings: look again when you come back.
                .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                    store.refreshDefault()
                }
            HStack(alignment: .top, spacing: 16) {
                pickerSection.frame(maxWidth: .infinity)
                VStack(spacing: 16) {
                    linksSection
                    appSection
                }
                .frame(maxWidth: .infinity)
            }
            Spacer(minLength: 0)
        }
        .pageInsets()
    }

    @ViewBuilder private var banner: some View {
        if store.isDefaultBrowser {
            Banner(ok: true, title: "Link Director is your default browser.", detail: " Links from every app come here first.") {
                if Distribution.isAppStore {
                    PlainButton(title: "Change in System Settings…", height: 26) {
                        NSWorkspace.shared.open(Distribution.defaultBrowserSettings)
                    }
                } else if let prev = DefaultBrowser.previous {
                    PlainButton(title: "Give it back to \(prev.name)", height: 26) {
                        DefaultBrowser.giveBack { store.refreshDefault() }
                    }
                }
            }
        } else {
            Banner(ok: false, title: "Link Director isn’t your default browser.",
                   detail: Distribution.isAppStore
                       ? " In System Settings, choose Link Director as the default web browser."
                       : " Links from other apps reach the picker only once it is.") {
                PlainButton(title: Distribution.isAppStore ? "Open System Settings…" : "Make Default…", primary: true, height: 26) {
                    DefaultBrowser.make { store.refreshDefault() }
                }
            }
        }
    }

    private var pickerSection: some View {
        SectionBox(title: "Picker") {
            SettingRow(title: "Show it") {
                Seg(options: [(.pointer, "Near the pointer"), (.center, "Centre of screen")], value: $store.prefs.pickerPosition)
            }
            SettingRow(title: "Size", detail: "Compact keeps everything, smaller") {
                Seg(options: [(.normal, "Normal"), (.compact, "Compact")], value: $store.prefs.pickerSize)
            }
            SettingRow(title: "Select first", detail: "The ↩ key opens this one") {
                PopupPill(label: store.prefs.selectFirst == .lastUsed ? "Last one used for that site" : "The first in the list", choices: [
                    MenuChoice(title: "Last one used for that site", checked: store.prefs.selectFirst == .lastUsed) { store.prefs.selectFirst = .lastUsed },
                    MenuChoice(title: "The first in the list", checked: store.prefs.selectFirst == .first) { store.prefs.selectFirst = .first },
                ])
            }
            SettingRow(title: "Open the selected one automatically", detail: "A countdown shows on the selected row") {
                PopupPill(label: delayLabel(store.prefs.autoOpenDelay), choices: [0, 3, 5, 10].map { d in
                    MenuChoice(title: delayLabel(d), checked: store.prefs.autoOpenDelay == d) { store.prefs.autoOpenDelay = d }
                })
            }
            SettingRow(title: "Show which app the link came from") { LDSwitch(isOn: $store.prefs.showSource) }
            SettingRow(title: "Play sounds", detail: "A soft tick as you move, a chime when you choose") {
                LDSwitch(isOn: Binding(get: { store.prefs.sounds }, set: { on in
                    store.prefs.sounds = on
                    if on { Sounds.playAlways(.choose) }
                }))
            }
        }
    }

    private var updateDetail: String {
        let current = Updater.currentVersion
        if let update = store.availableUpdate { return "\(update.version) is available. You have \(current)" }
        if store.prefs.latestRelease != nil { return "You have \(current), the latest" }
        return "You have \(current)"
    }

    private func delayLabel(_ d: Int) -> String { d == 0 ? "Never" : "After \(d) seconds" }

    private var linksSection: some View {
        SectionBox(title: "Links") {
            SettingRow(title: "Remove tracking parameters", detail: "utm_source, fbclid, gclid and similar") {
                LDSwitch(isOn: $store.prefs.stripTracking)
            }
            SettingRow(title: "Expand short links first", detail: "So rules can match bit.ly and t.co links") {
                LDSwitch(isOn: $store.prefs.expandShortLinks)
            }
        }
    }

    private var appSection: some View {
        SectionBox(title: "App") {
            SettingRow(title: "Open at login", detail: store.loginItemError
                       ?? (store.loginItemNeedsApproval ? "Turned off in System Settings, so it won’t open yet" : nil)) {
                if store.loginItemNeedsApproval {
                    PlainButton(title: "Allow…", height: 24) { store.openLoginItemsSettings() }
                        .help("Opens System Settings → General → Login Items")
                }
                LDSwitch(isOn: Binding(get: { store.opensAtLogin }, set: { store.opensAtLogin = $0 }))
            }
            // Login items can be changed in System Settings: read them again when you come back.
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
                store.objectWillChange.send()
            }
            SettingRow(title: "Appearance") {
                Seg(options: Appearance.allCases.map { ($0, $0.label) }, value: $store.prefs.appearance)
            }
            // The App Store updates its own copies.
            if !Distribution.isAppStore {
                SettingRow(title: "Check for updates", detail: updateDetail) {
                    if let update = store.availableUpdate {
                        PlainButton(title: "Download", primary: true, height: 24) { NSWorkspace.shared.open(update.url) }
                    } else {
                        PlainButton(title: Updater.shared.isChecking ? "Checking…" : "Check Now", height: 24) {
                            Updater.shared.check(manual: true)
                        }
                        .disabled(Updater.shared.isChecking)
                    }
                    LDSwitch(isOn: $store.prefs.checkForUpdates).help("Check once a day")
                }
            }
            SettingRow(title: "Reopen last link in another browser") {
                Text("⌥⌘L").font(.system(size: 12, weight: .semibold)).tracking(0.5)
                    .padding(.horizontal, 10).frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(T.codeBg))
                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(T.controlBorder, lineWidth: 0.5))
                    .help("Works from any app")
            }
        }
    }
}

/// The green or amber strip at the top of General.
struct Banner<Action: View>: View {
    let ok: Bool
    let title: String
    let detail: String
    @ViewBuilder let action: Action

    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(ok ? T.okIcon : T.warnIcon).frame(width: 22, height: 22)
                .overlay {
                    if ok { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)) }
                    else { Text("!").font(.system(size: 13, weight: .bold)) }
                }
                .foregroundStyle(.white)
            (Text(title).fontWeight(.semibold) + Text(detail))
                .foregroundStyle(ok ? T.okText : T.warnText).frame(maxWidth: .infinity, alignment: .leading)
            action
        }
        .callout(ok ? T.okBg : T.warnBg)
    }
}

/// The grey column titles over the Apps and Rules tables. Columns are fractions of the width.
struct TableHeader: View {
    let titles: [String]
    let widths: [CGFloat]
    /// Right-align the last column (the Rules "On" switches).
    var lastTrailing = false

    var body: some View {
        HStack(spacing: 0) {
            ForEach(titles.indices, id: \.self) { i in
                Text(titles[i]).font(.system(size: 11, weight: .semibold)).foregroundStyle(T.secondary)
                    .padding(.horizontal, 12)
                    .frame(width: widths[i], alignment: lastTrailing && i == titles.count - 1 ? .trailing : .leading)
            }
        }
        .frame(height: 32)
        .background(T.headerBg)
    }
}

// MARK: - Browsers

struct BrowsersPage: View {
    @ObservedObject private var store = Store.shared
    // LINKDIRECTOR_SELECT_BROWSER opens on a given browser ID, for screenshots.
    @State private var selectedID: String? = ProcessInfo.processInfo.environment["LINKDIRECTOR_SELECT_BROWSER"]
    @State private var dragging: String?

    private var selected: BrowserProfile? {
        selectedID.flatMap(store.browser(id:)) ?? store.browsers.first
    }

    var body: some View {
        HStack(spacing: 0) {
            list.frame(width: 410)
            Rectangle().fill(T.paneDivider).frame(width: 1)
            detail.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                PageTitle(title: "In the picker")
                Text("Drag to reorder. Order sets the number key.").note()
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(store.browsers.enumerated()), id: \.element.id) { i, b in
                        row(b, first: i == 0)
                    }
                }
            }
            .background(T.window)
            .boxed()
            HStack(spacing: 6) {
                PlainButton(title: "+", height: 24, fontSize: 15) {
                    if let url = chooseApplication() { store.addBrowser(at: url) }
                }
                .help("Add a browser that wasn’t found")
                PlainButton(title: "−", height: 24, fontSize: 15) {
                    if let b = selected, b.addedByUser { store.removeBrowser(b); selectedID = nil }
                }
                .disabled(!(selected?.addedByUser ?? false))
                .opacity(selected?.addedByUser ?? false ? 1 : 0.45)
                .help("Remove a browser you added. To leave out a found one, turn off its switch.")
                Spacer()
                PlainButton(title: "Scan now", height: 24) { store.refreshBrowsers() }
                    .help("Link Director also checks for new browsers and profiles every minute")
            }
        }
        .pageInsets()
    }

    private func row(_ b: BrowserProfile, first: Bool) -> some View {
        let on = b.id == selected?.id
        let shown = store.isVisible(b)
        let locked = store.isLastVisible(b)
        return HStack(spacing: 10) {
            // Everything but the switch drags, so pressing the switch never starts a reorder.
            HStack(spacing: 10) {
                Canvas { ctx, _ in
                    for (x, y) in [(3.0, 3.0), (7.0, 3.0), (3.0, 7.0), (7.0, 7.0), (3.0, 11.0), (7.0, 11.0)] {
                        ctx.fill(Path(ellipseIn: CGRect(x: (x - 1.2) * 0.8, y: (y - 1.2) * 0.857, width: 1.92, height: 2.06)),
                                 with: .color(on ? Color.white.opacity(0.7) : T.grip))
                    }
                }
                .frame(width: 8, height: 12)
                SettingsKey(key: store.numberKey(for: b), selected: on)
                BadgedIcon(icon: b.icon, badge: store.badge(for: b), badgeColor: store.badgeColor(for: b),
                           size: 28, ring: on ? T.accent : T.window)
                    .opacity(shown ? 1 : 0.45)
                // The name, with the profile's account or what the browser supports under it.
                VStack(alignment: .leading, spacing: 1) {
                    Text(store.name(for: b)).font(.system(size: 13, weight: .semibold))
                        .lineLimit(1).truncationMode(.tail)
                    let m = meta(b)
                    if !m.isEmpty {
                        Text(m).font(.system(size: 11)).lineLimit(1).truncationMode(.tail)
                            .foregroundStyle(on ? Color.white.opacity(0.85) : T.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
            .onDrag { dragging = b.id; selectedID = b.id; return NSItemProvider(object: b.id as NSString) }
            // Show or hide right from the list. On the blue selected row the switch turns white
            // with a blue knob, so on and off stay easy to tell apart.
            LDSwitch(isOn: Binding(get: { store.isVisible(b) }, set: { store.setVisible(b, $0) }), small: true,
                     onTint: on ? Color.white : nil, offTint: on ? Color.black.opacity(0.25) : nil,
                     knobTint: on && shown ? T.accent : nil)
                .disabled(locked)
                .opacity(locked ? 0.5 : 1)
                .help(locked ? "At least one browser stays in the picker."
                      : shown ? "Shown in the picker. Turn off to hide it." : "Hidden from the picker. Turn on to show it.")
                .accessibilityLabel("Show \(store.name(for: b)) in the picker")
        }
        .foregroundStyle(on ? Color.white : (shown ? T.text : T.muted))
        .padding(.horizontal, 12)
        .frame(height: 50)
        .background(on ? T.accent : Color.clear)
        .hairline(.top, on ? T.accent : T.divider, hidden: first)
        .contentShape(Rectangle())
        .onTapGesture { selectedID = b.id }
        .pointerCursor()
        .onDrop(of: [.text], delegate: ReorderDrop(item: b.id, dragging: $dragging) { from, to in
            guard let f = store.browsers.firstIndex(where: { $0.id == from }),
                  let t = store.browsers.firstIndex(where: { $0.id == to }) else { return }
            store.moveBrowsers(from: IndexSet(integer: f), to: t > f ? t + 1 : t)
        })
    }

    private func meta(_ b: BrowserProfile) -> String {
        if b.addedByUser { return "Added by you" }
        switch b.engine {
        case .arc: return "Current space"
        default: return b.profileName != nil || b.detail.contains("@") ? b.detail : BrowserProfile.noProfile
        }
    }

    private func source(_ b: BrowserProfile) -> String {
        if b.addedByUser { return "\(b.appName) · added by you" }
        switch b.engine {
        case .safari: return "Safari · no profile"
        case .arc: return "Arc · opens in the current space"
        case .chromium:
            if let dir = b.profileDir {
                return "\(b.appName) · profile “\(dir)”" + (b.detail.contains("@") ? " · \(b.detail)" : "")
            }
            return "\(b.appName) · no profile" + (b.detail.contains("@") ? " · \(b.detail)" : "")
        case .firefox:
            return b.profileDir.map { "\(b.appName) · profile “\($0)”" } ?? "\(b.appName) · no profile"
        case .other: return b.appName
        }
    }

    @ViewBuilder private var detail: some View {
        if let b = selected {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    BadgedIcon(icon: b.icon, badge: store.badge(for: b), badgeColor: store.badgeColor(for: b),
                               size: 52, ring: T.detail)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.name(for: b)).font(.system(size: 18, weight: .bold)).lineLimit(1)
                        Text(source(b)).note().lineLimit(2)
                    }
                }
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 14) {
                    // Only profiles get a name of their own; a browser keeps its app's name.
                    if let profile = b.profileName {
                        GridRow {
                            fieldLabel("Name in picker")
                            BoxField(placeholder: profile, text: Binding(
                                get: { store.label(for: b) }, set: { store.setLabel($0, for: b) }))
                                .frame(width: 240)
                        }
                    }
                    GridRow {
                        fieldLabel("Number key")
                        HStack(spacing: 8) {
                            SettingsKey(key: store.numberKey(for: b), size: 24)
                            Text(store.isVisible(b) ? "Set by position in the list" : "None while hidden").note()
                        }
                    }
                    GridRow {
                        fieldLabel("Open link in")
                        HStack(spacing: 8) {
                            Seg(options: [(false, "New tab"), (true, "New window")], value: Binding(
                                get: { store.opensNewWindow(b) }, set: { store.setOpensNewWindow($0, for: b) }),
                                disabled: !b.supportsNewWindow)
                            if !b.supportsNewWindow {
                                Text("\(b.shortName) decides").note()
                            }
                        }
                    }
                    GridRow {
                        fieldLabel("With ⌥ held")
                        Toggle("Open a private window", isOn: Binding(
                            get: { store.optionOpensPrivate(b) }, set: { store.setOptionOpensPrivate($0, for: b) }))
                            .toggleStyle(.checkbox)
                            .pointerCursor()
                            .disabled(!b.supportsPrivate)
                            .help(b.supportsPrivate ? "" : "\(b.shortName) can’t be asked for a private window")
                    }
                    if b.profileName != nil {
                        GridRow {
                            fieldLabel("Badge colour")
                            HStack(spacing: 8) {
                                ForEach(BadgeColor.palette.indices, id: \.self) { i in
                                    let on = store.badgeIndex(for: b) == i
                                    Circle().fill(BadgeColor.palette[i]).frame(width: 20, height: 20)
                                        .overlay(Circle().strokeBorder(T.detail, lineWidth: 2).padding(-2).opacity(on ? 1 : 0))
                                        .overlay(Circle().strokeBorder(T.accent, lineWidth: 2).padding(-4).opacity(on ? 1 : 0))
                                        .contentShape(Circle())
                                        .onTapGesture { store.prefs.badgeColors[b.id] = i }
                                        .pointerCursor()
                                }
                            }
                            .padding(.leading, 4)
                        }
                    }
                }
                Spacer(minLength: 0)
                if let note = profileNote(b) { InfoBox(text: AttributedString(note)) }
                InfoBox(text: appsNote)
            }
            .pageInsets()
            .background(T.detail)
        } else {
            Text("No browsers found").foregroundStyle(T.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(T.detail)
        }
    }

    /// Why a browser can't open a chosen profile, for browsers where Link Director can't pick one.
    private func profileNote(_ b: BrowserProfile) -> String? {
        switch b.engine {
        case .chromium, .firefox: return nil
        case .safari: return "Safari doesn’t let other apps choose a profile, so links open in the Safari profile you have open."
        case .arc: return "Arc doesn’t let other apps choose a profile, so links open in the space you’re in."
        case .other: return "Link Director can’t choose profiles in \(b.shortName) yet, so \(b.shortName) decides where links open."
        }
    }

    private var appsNote: AttributedString {
        var s = AttributedString("Apps such as Figma, Slack, Notion and Zoom are found on their own and shown as key 0 when a link belongs to them. ")
        var link = AttributedString("Manage them in Apps.")
        link.link = URL(string: "linkdirector://apps")
        link.foregroundColor = T.link
        s.append(link)
        return s
    }

    private func fieldLabel(_ s: String) -> some View {
        Text(s).foregroundStyle(T.label).frame(width: 130, alignment: .trailing).gridColumnAlignment(.trailing)
    }
}

// MARK: - Apps

struct AppsPage: View {
    @ObservedObject private var store = Store.shared
    @State private var showMissing = ProcessInfo.processInfo.environment["LINKDIRECTOR_EXPAND_APPS"] != nil
    private let widths: [CGFloat] = [0.20, 0.34, 0.16, 0.30]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    PageTitle(title: "Apps")
                    Text("Apps that can open a link directly instead of a browser. In the picker, the matching app is always key 0.")
                        .note()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                PlainButton(title: "Add app…", action: addApp)
            }
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("When the app is installed").fontWeight(.semibold)
                    Text("The default for every app below. Change any app on its own.").note(11)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Seg(options: [(.auto, "Open in the app automatically"), (.ask, "Show it as option 0")],
                    value: Binding(get: { store.prefs.defaultAppMode == .auto ? .auto : .ask }, set: { store.prefs.defaultAppMode = $0 }))
            }
            .callout(T.headerBg)

            GeometryReader { g in
                let w = widths.map { $0 * g.size.width }
                ScrollView {
                    VStack(spacing: 0) {
                        TableHeader(titles: ["App", "What it opens", "On this Mac", "When a link is clicked"], widths: w)
                        // Apps you added stay at the top even when they aren't installed.
                        let (installed, missing) = store.allApps.partitioned { $0.isCustom || store.appURL(for: $0) != nil }
                        ForEach(installed) { app in
                            appRow(app, w)
                        }
                        if !missing.isEmpty {
                            missingHeader(missing)
                            if showMissing {
                                ForEach(missing) { app in appRow(app, w) }
                            }
                        }
                    }
                }
                .boxed()
            }

            HStack(spacing: 16) {
                Text("When an app opens a link automatically, this notice shows for 4 seconds (longer while you hover) so you can still pick a browser.")
                    .font(.system(size: 12)).lineSpacing(2).foregroundStyle(T.infoText)
                    .frame(maxWidth: .infinity, alignment: .leading)
                miniNotice
            }
            .callout(T.info)
        }
        .pageInsets()
    }

    /// Apps Link Director knows but that aren't on this Mac: hidden until asked for.
    private func missingHeader(_ missing: [AppEntry]) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                .rotationEffect(.degrees(showMissing ? 90 : 0))
                .foregroundStyle(T.secondary)
                .frame(width: 12)
            (Text("Not installed").fontWeight(.semibold)
                + Text("  ·  \(missing.count) more apps, used as soon as you install them").foregroundColor(T.secondary))
                .font(.system(size: 12))
            Spacer(minLength: 8)
            if !showMissing {
                HStack(spacing: 3) {
                    ForEach(missing.prefix(6)) { app in
                        AppLogo(app: app, size: 20)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(T.headerBg.opacity(0.6))
        .hairline(.top)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { showMissing.toggle() } }
        .pointerCursor()
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(showMissing ? "Hide apps that aren't installed" : "Show \(missing.count) apps that aren't installed")
    }

    private var miniNotice: some View {
        HStack(spacing: 10) {
            if let figma = store.app(id: "figma") { AppLogo(app: figma, size: 24) }
            (Text("Opened in Figma").fontWeight(.semibold) + Text(" · ").foregroundColor(T.secondary)
                + Text("Choose a browser").fontWeight(.semibold).foregroundColor(T.link))
                .font(.system(size: 12))
            Image(systemName: "xmark").font(.system(size: 9, weight: .semibold)).foregroundStyle(T.secondary)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(T.control))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(T.controlBorder, lineWidth: 0.5))
        .shadow(color: .black.opacity(0.14), radius: 8, y: 6)
        .fixedSize()
    }

    private func appRow(_ app: AppEntry, _ w: [CGFloat]) -> some View {
        let appURL = store.appURL(for: app)
        let installed = appURL != nil
        return HStack(alignment: .center, spacing: 0) {
            HStack(spacing: 8) {
                AppLogo(app: app, size: 22)
                Text(app.name).fontWeight(.semibold).lineLimit(1)
            }
            .foregroundStyle(installed ? T.text : T.muted)
            .padding(.horizontal, 12).frame(width: w[0], alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(app.opens).foregroundStyle(installed ? T.label : T.muted).lineLimit(2)
                if let note = app.partialNote { Text(note).font(.system(size: 11)).foregroundStyle(T.warn) }
            }
            .padding(.horizontal, 12).frame(width: w[1], alignment: .leading)

            Text(installed ? "Installed" : "Not installed").foregroundStyle(installed ? T.installed : T.muted)
                .padding(.horizontal, 12).frame(width: w[2], alignment: .leading)

            Group {
                if installed {
                    PopupPill(label: modeLabel(app), choices: modeChoices(app), height: 24)
                } else {
                    Text("Browser only until installed").foregroundStyle(T.muted)
                }
            }
            .padding(.horizontal, 12).frame(width: w[3], alignment: .leading)
        }
        .padding(.vertical, 9)
        .frame(minHeight: 42)
        .hairline(.top)
        .contextMenu {
            if app.isCustom { Button("Remove \(app.name)") { store.removeCustomApp(app) } }
        }
    }

    private func defaultLabel() -> String {
        store.prefs.defaultAppMode == .auto ? "Default: open automatically" : "Default: show as option 0"
    }

    private func modeLabel(_ app: AppEntry) -> String { store.ownMode(for: app)?.label ?? defaultLabel() }

    private func modeChoices(_ app: AppEntry) -> [MenuChoice] {
        let own = store.prefs.appModes[app.id]
        var list = [MenuChoice(title: defaultLabel(), checked: store.ownMode(for: app) == nil) {
            store.setMode(nil, for: app)
            // Zoom starts set to open automatically; choosing the default needs an explicit value then.
            if app.defaultMode == .auto { store.setMode(store.prefs.defaultAppMode, for: app) }
        }]
        for (i, m) in [AppMode.auto, .ask, .never].enumerated() {
            list.append(MenuChoice(title: m.label, checked: own == m || (own == nil && app.defaultMode == m && m == .auto),
                                   separatorBefore: i == 0) { store.setMode(m, for: app) })
        }
        if app.isCustom {
            list.append(MenuChoice(title: "Remove \(app.name)", separatorBefore: true) { store.removeCustomApp(app) })
        }
        return list
    }

    private func addApp() {
        guard let url = chooseApplication(), let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { return }
        let name = url.appDisplayName
        let alert = NSAlert()
        alert.messageText = "Which sites should open in \(name)?"
        alert.informativeText = "Enter domains, separated by commas. Links to these sites and their subdomains will offer \(name) as key 0."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 300, height: 24))
        field.placeholderString = "e.g. miro.com, app.example.com"
        alert.accessoryView = field
        alert.addButton(withTitle: "Add App")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let domains = field.stringValue.split(separator: ",").map { Rule.bare(String($0)) }.filter { !$0.isEmpty }
        guard !domains.isEmpty else { return }
        store.prefs.customApps.append(CustomApp(name: name, bundleID: id, domains: domains))
    }
}

// MARK: - Rules

struct RulesPage: View {
    @ObservedObject private var store = Store.shared
    @State private var selected: UUID?
    @State private var dragging: UUID?
    @State private var editing: Rule?
    @State private var isNew = false
    @State private var test = ""
    private let widths: [CGFloat] = [0.05, 0.36, 0.15, 0.32, 0.12]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    PageTitle(title: "Rules")
                    Text("Checked top to bottom, before the Apps settings. The first match decides. Anything that matches no rule shows the picker.")
                        .note()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                PlainButton(title: "Add rule", primary: true) {
                    isNew = true
                    editing = Rule(match: .domainEndsWith, pattern: "", kind: .browser, targetID: store.visibleBrowsers.first?.id ?? "")
                }
            }

            GeometryReader { g in
                let w = widths.map { $0 * g.size.width }
                VStack(spacing: 0) {
                    TableHeader(titles: ["#", "If it matches", "Clicked in", "Open in", "On"], widths: w, lastTrailing: true)
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(Array(store.prefs.rules.enumerated()), id: \.element.id) { i, r in
                                ruleRow(i, r, w)
                            }
                        }
                    }
                    .frame(maxHeight: .infinity)
                    footer(w)
                }
                .boxed()
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Test a link").font(.system(size: 12, weight: .semibold)).foregroundStyle(T.label)
                HStack(spacing: 12) {
                    BoxField(placeholder: "Paste any link", text: $test, height: 30)
                    testResult
                }
            }
            .callout(T.headerBg, vertical: 14)
        }
        .pageInsets()
        .sheet(item: $editing) { rule in
            RuleEditor(rule: rule, isNew: isNew) { saved in
                if let i = store.prefs.rules.firstIndex(where: { $0.id == saved.id }) {
                    store.prefs.rules[i] = saved
                } else {
                    store.prefs.rules.append(saved)
                }
                selected = saved.id
                editing = nil
            } onCancel: { editing = nil }
        }
    }

    private func ruleRow(_ i: Int, _ r: Rule, _ w: [CGFloat]) -> some View {
        let on = selected == r.id
        let off = !r.enabled
        return HStack(spacing: 0) {
            Text("\(i + 1)").foregroundStyle(off ? T.muted : T.secondary)
                .padding(.horizontal, 12).frame(width: w[0], alignment: .leading)
            HStack(spacing: 5) {
                if let b = r.match.before { Text(b).foregroundStyle(off ? T.muted : T.text).fixedSize() }
                if r.match != .any {
                    Text(r.pattern).font(.system(size: 12, design: .monospaced)).foregroundStyle(off ? T.muted : T.text)
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(RoundedRectangle(cornerRadius: 4).fill(on ? T.control : T.codeBg))
                        .lineLimit(1).truncationMode(.middle)
                        .layoutPriority(-1)
                }
                if let a = r.match.after { Text(a).foregroundStyle(off ? T.muted : T.secondary).lineLimit(1).fixedSize() }
            }
            .padding(.horizontal, 12).frame(width: w[1], alignment: .leading)
            Text(r.sourceName ?? "Any app").foregroundStyle(off ? T.muted : T.label).lineLimit(1)
                .padding(.horizontal, 12).frame(width: w[2], alignment: .leading)
            targetCell(r).opacity(off ? 0.6 : 1)
                .padding(.horizontal, 12).frame(width: w[3], alignment: .leading)
            HStack {
                Spacer()
                LDSwitch(isOn: Binding(get: { r.enabled }, set: { v in
                    if let k = store.prefs.rules.firstIndex(where: { $0.id == r.id }) { store.prefs.rules[k].enabled = v }
                }), small: true)
            }
            .padding(.horizontal, 12).frame(width: w[4])
        }
        .frame(height: 40)
        .background(on ? T.rowSelected : Color.clear)
        .hairline(.bottom)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { isNew = false; editing = r }
        .simultaneousGesture(TapGesture().onEnded { selected = r.id })
        .pointerCursor()
        .onDrag { dragging = r.id; return NSItemProvider(object: r.id.uuidString as NSString) }
        .onDrop(of: [.text], delegate: ReorderDrop(item: r.id, dragging: $dragging) { from, to in
            guard let f = store.prefs.rules.firstIndex(where: { $0.id == from }),
                  let t = store.prefs.rules.firstIndex(where: { $0.id == to }) else { return }
            store.prefs.rules.move(fromOffsets: IndexSet(integer: f), toOffset: t > f ? t + 1 : t)
        })
        .contextMenu {
            Button("Edit…") { isNew = false; editing = r }
            Button("Move Up") { move(r, -1) }.disabled(i == 0)
            Button("Move Down") { move(r, 1) }.disabled(i == store.prefs.rules.count - 1)
            Divider()
            Button("Delete") { store.prefs.rules.removeAll { $0.id == r.id } }
        }
        .help("Double-click to edit. Right-click to move or delete. Drag to reorder.")
    }

    private func move(_ r: Rule, _ d: Int) {
        guard let i = store.prefs.rules.firstIndex(where: { $0.id == r.id }) else { return }
        let j = i + d
        guard store.prefs.rules.indices.contains(j) else { return }
        store.prefs.rules.swapAt(i, j)
    }

    @ViewBuilder private func targetCell(_ r: Rule) -> some View {
        HStack(spacing: 8) {
            switch r.kind {
            case .browser:
                if let b = store.browser(id: r.targetID) {
                    BadgedIcon(icon: b.icon, badge: store.badge(for: b), badgeColor: store.badgeColor(for: b), size: 18)
                }
            case .app:
                if let a = store.app(id: r.targetID) { AppLogo(app: a, size: 18) }
            case .ask:
                Text("?").font(.system(size: 10, weight: .bold)).foregroundStyle(T.tabText)
                    .frame(width: 18, height: 18)
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(T.grip, lineWidth: 1.5))
            }
            Text(store.targetName(for: r)).lineLimit(1)
        }
    }

    private func footer(_ w: [CGFloat]) -> some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: w[0])
            Text("Anything else").fontWeight(.semibold).padding(.horizontal, 12).frame(width: w[1], alignment: .leading)
            Text("Any app").foregroundStyle(T.label).padding(.horizontal, 12).frame(width: w[2], alignment: .leading)
            Text("Show the picker").fontWeight(.semibold).padding(.horizontal, 12).frame(width: w[3], alignment: .leading)
            Color.clear.frame(width: w[4])
        }
        .frame(height: 40)
        .background(T.headerBg)
    }

    @ViewBuilder private var testResult: some View {
        let raw = test.trimmingCharacters(in: .whitespaces)
        if raw.isEmpty {
            Text("Shows which rule decides").foregroundStyle(T.secondary)
        } else if let url = URL(string: raw.contains("://") ? raw : "https://" + raw), url.host != nil {
            // The same decision a clicked link gets, from no particular app.
            let r = Router.shared.explain(url)
            (Text(r.lead) + Text(r.result).fontWeight(.semibold)).lineLimit(1)
        } else {
            Text("That isn’t a link").foregroundStyle(T.secondary)
        }
    }
}

/// The sheet for adding or changing a rule.
struct RuleEditor: View {
    @State var rule: Rule
    let isNew: Bool
    let onSave: (Rule) -> Void
    let onCancel: () -> Void
    @ObservedObject private var store = Store.shared

    private struct SourceChoice: Hashable { let id: String; let name: String }

    private var sources: [SourceChoice] {
        var seen = Set<String>()
        var list: [SourceChoice] = []
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            guard let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier, !seen.contains(id) else { continue }
            seen.insert(id)
            list.append(SourceChoice(id: id, name: app.localizedName ?? id))
        }
        if let id = rule.sourceBundleID, !seen.contains(id) { list.append(SourceChoice(id: id, name: rule.sourceName ?? id)) }
        return list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// "browser:<id>", "app:<id>" or "ask".
    private var targetKey: Binding<String> {
        Binding(get: {
            switch rule.kind {
            case .browser: return "browser:\(rule.targetID)"
            case .app: return AppEntry.optionPrefix + rule.targetID
            case .ask: return "ask"
            }
        }, set: { v in
            if v == "ask" { rule.kind = .ask; rule.targetID = "" }
            else if v.hasPrefix(AppEntry.optionPrefix) { rule.kind = .app; rule.targetID = String(v.dropFirst(AppEntry.optionPrefix.count)) }
            else { rule.kind = .browser; rule.targetID = String(v.dropFirst(8)) }
        })
    }

    private var valid: Bool {
        (rule.match == .any || !Rule.bare(rule.pattern).isEmpty) && (rule.kind == .ask || !rule.targetID.isEmpty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isNew ? "Add a rule" : "Edit rule").font(.system(size: 15, weight: .bold))
            Form {
                Picker("If the link", selection: $rule.match) {
                    ForEach(Rule.Match.allCases) { Text($0.label).tag($0) }
                }
                if rule.match != .any {
                    TextField(rule.match == .startsWith ? "Link" : "Site", text: $rule.pattern,
                              prompt: Text(rule.match == .startsWith ? "github.com/acme/" : "github.com"))
                }
                Text(rule.match.example(Rule.bare(rule.pattern)))
                    .font(.system(size: 11)).foregroundStyle(.secondary)
                Picker("Clicked in", selection: Binding(get: { rule.sourceBundleID ?? "" }, set: { v in
                    rule.sourceBundleID = v.isEmpty ? nil : v
                    rule.sourceName = v.isEmpty ? nil : sources.first { $0.id == v }?.name
                })) {
                    Text("Any app").tag("")
                    Divider()
                    ForEach(sources, id: \.self) { Text($0.name).tag($0.id) }
                }
                Picker("Open in", selection: targetKey) {
                    ForEach(store.browsers) { Text(store.name(for: $0)).tag("browser:\($0.id)") }
                    Divider()
                    ForEach(store.allApps.filter { store.appURL(for: $0) != nil }) { Text("\($0.name) app").tag($0.optionID) }
                    Divider()
                    Text("Show the picker").tag("ask")
                }
                if rule.kind == .ask {
                    Picker("Select first", selection: $rule.targetID) {
                        Text("As usual").tag("")
                        ForEach(store.browsers) { Text(store.name(for: $0)).tag($0.id) }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .frame(height: (rule.kind == .ask ? 230 : 196) + 30)
            HStack {
                if !isNew {
                    Button("Delete Rule", role: .destructive) {
                        store.prefs.rules.removeAll { $0.id == rule.id }
                        onCancel()
                    }
                    .pointerCursor()
                }
                Spacer()
                Button("Cancel", action: onCancel).keyboardShortcut(.cancelAction).pointerCursor()
                Button(isNew ? "Add Rule" : "Save") {
                    rule.pattern = Rule.bare(rule.pattern)
                    onSave(rule)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!valid)
                .pointerCursor()
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}
