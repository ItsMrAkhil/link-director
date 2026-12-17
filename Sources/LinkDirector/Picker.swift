import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI

struct PickerOption: Identifiable {
    let id: String
    let target: Target
    let title: String
    let subtitle: String
    let icon: NSImage
    let badge: String?
    var badgeColor: Color = .gray
    let isApp: Bool
    let canBePrivate: Bool
}

final class PickerModel: ObservableObject {
    struct Row: Identifiable {
        let option: PickerOption
        let key: String?
        let index: Int
        var id: String { option.id }
    }

    let url: URL
    let source: LinkSource?
    let showSource: Bool
    let options: [PickerOption]
    @Published var query = "" { didSet { selection = 0 } }
    @Published var selection = 0
    @Published var remember = false
    /// ⌥ is held: rows that can open a private window say so.
    @Published var optionHeld = false
    /// 0…1 while the selected row counts down to opening itself.
    @Published var countdown: Double?
    var stopCountdown: () -> Void = {}
    var onChoose: (PickerOption, Bool) -> Void = { _, _ in }
    var onCancel: () -> Void = {}

    init(url: URL, source: LinkSource?, showSource: Bool, options: [PickerOption]) {
        self.url = url
        self.source = source
        self.showSource = showSource
        self.options = options
    }

    /// Filtered rows. The app keeps key 0; browsers are numbered 1 to 9 in the order shown.
    var rows: [Row] {
        let list = query.isEmpty ? options : options.filter {
            $0.title.localizedCaseInsensitiveContains(query) || $0.subtitle.localizedCaseInsensitiveContains(query)
        }
        var n = 0
        return list.enumerated().map { i, o in
            if o.isApp { return Row(option: o, key: "0", index: i) }
            n += 1
            return Row(option: o, key: n <= 9 ? String(n) : nil, index: i)
        }
    }

    var site: String { url.siteName }

    enum Deletion { case character, word, all }

    /// ⌫, ⌥⌫ and ⌘⌫, as in text fields.
    func deleteBackward(_ amount: Deletion) {
        switch amount {
        case .all:
            query = ""
        case .word:
            var q = query
            while q.last == " " { q.removeLast() }
            while let c = q.last, c != " " { q.removeLast() }
            query = q
        case .character:
            if !query.isEmpty { query.removeLast() }
        }
    }

    var keyRange: String {
        let keys = rows.compactMap(\.key)
        guard let first = keys.first, let last = keys.last else { return "" }
        return first == last ? first : "\(first)-\(last)"
    }

    var anyPrivate: Bool { options.contains { $0.canBePrivate } }

    func choose(index: Int, privately: Bool) {
        let r = rows
        guard r.indices.contains(index) else { return }
        onChoose(r[index].option, privately)
    }

    func choose(key: String, privately: Bool) {
        if let r = rows.first(where: { $0.key == key }) { onChoose(r.option, privately) }
    }

    /// The row the picker opens on: a rule's choice, else the option last used for the site, else
    /// the first row, which is the installed app when one is offered.
    func selectStart(preselect: String?, remembered: String?) {
        let wanted = [preselect, remembered].compactMap { $0 }
        selection = wanted.lazy.compactMap { id in self.rows.firstIndex { $0.option.id == id } }.first ?? 0
    }

    func move(_ delta: Int) {
        let c = rows.count
        guard c > 1 else { return }
        selection = (selection + delta + c) % c
        Sounds.play(.tick)
    }
}

/// Lets buttons in a panel react to the first click without focusing it first.
final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class PickerWindow: NSObject {
    static let shared = PickerWindow()

    private var panel: KeyPanel?
    private var host: FirstClickHostingView<PickerView>?
    private var model: PickerModel?
    private let monitors = MonitorBag()
    private var bag = Set<AnyCancellable>()
    private var countdownTimer: Timer?
    private var previousApp: NSRunningApplication?

    var isShowing: Bool { panel != nil }

    static func options(for url: URL, includeApp: Bool) -> [PickerOption] {
        let store = Store.shared
        var options: [PickerOption] = []
        if includeApp, let m = store.appTarget(for: url), store.mode(for: m.entry) != .never {
            options.append(PickerOption(id: m.target.optionID, target: m.target, title: "\(m.entry.name) app",
                                        subtitle: "Installed · opens straight in the app", icon: m.target.icon,
                                        badge: nil, isApp: true, canBePrivate: false))
        }
        for b in store.visibleBrowsers {
            let sub: String
            switch b.engine {
            case .arc: sub = "Current space"
            default: sub = b.profileName != nil || b.detail.contains("@") ? b.detail : BrowserProfile.noProfile
            }
            options.append(PickerOption(id: b.id, target: .browser(b), title: store.name(for: b), subtitle: sub,
                                        icon: b.icon, badge: store.badge(for: b), badgeColor: store.badgeColor(for: b),
                                        isApp: false, canBePrivate: store.optionOpensPrivate(b)))
        }
        return options
    }

    /// ⌥⌘L and the menu bar menu: the last link again, to open it somewhere else.
    func reopenLast() {
        guard let url = Store.shared.recent.first?.url else { return }
        DispatchQueue.main.async { self.show(url: url, source: nil, includeApp: true) }
    }

    func show(url: URL, source: LinkSource?, includeApp: Bool, preselect: String? = nil) {
        close()
        let store = Store.shared
        let options = Self.options(for: url, includeApp: includeApp)
        guard !options.isEmpty else {
            // No browser is shown in the picker. Never hand the link back to macOS: that would loop to us.
            if let fb = store.browsers.first { Router.shared.open(url, .browser(fb)) }
            return
        }
        Sounds.prepare()

        let model = PickerModel(url: url, source: source, showSource: store.prefs.showSource, options: options)
        model.onChoose = { [weak self] option, privately in self?.choose(option, privately: privately) }
        model.onCancel = { [weak self] in self?.cancel() }
        model.stopCountdown = { [weak self] in self?.stopCountdown() }
        // A browser remembered by its plain ID, from before its profiles were listed, means its profile now.
        let remembered = store.prefs.selectFirst == .lastUsed ? store.prefs.lastUsed[url.siteKey] : nil
        model.selectStart(preselect: preselect, remembered: remembered.map { store.browser(id: $0)?.id ?? $0 })
        self.model = model

        let host = FirstClickHostingView(rootView: PickerView(model: model))
        let panel = KeyPanel(floating: host, level: .popUpMenu)
        panel.isFloatingPanel = true
        let size = panel.frame.size
        panel.setFrame(store.prefs.pickerPosition == .center ? Self.frameCentered(size) : Self.frameNearPointer(size), display: false)
        panel.onKey = { [weak self] e in self?.handleKey(e) == nil }
        self.host = host
        self.panel = panel

        // Keep the top edge still when filtering changes the height.
        model.$query.dropFirst().receive(on: DispatchQueue.main).sink { [weak self] _ in self?.fitHeight() }.store(in: &bag)

        previousApp = NSWorkspace.shared.frontmostApplication
        if previousApp?.bundleIdentifier == Bundle.main.bundleIdentifier { previousApp = nil }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        model.optionHeld = NSEvent.modifierFlags.contains(.option)
        watchEvents()
        startCountdown(seconds: store.prefs.autoOpenDelay)
    }

    private func watchEvents() {
        monitors.local(.flagsChanged) { [weak self] event in
            let held = event.modifierFlags.contains(.option)
            if self?.model?.optionHeld != held { self?.model?.optionHeld = held }
            return event
        }
        // While the picker is up, every key is for it, whichever window macOS made key.
        // handleKey returns nil for a key it used; that key must stop here, or macOS beeps.
        monitors.local(.keyDown) { [weak self] event in
            guard let self else { return event }
            return self.handleKey(event)
        }
        // Coming forward can hand the keyboard back to an open Settings window; take it back.
        monitors.observe(NSApplication.didBecomeActiveNotification) { [weak self] in self?.panel?.makeKeyAndOrderFront(nil) }
        // Switching to another app closes the picker. That only happens if Link Director became
        // active, which macOS may refuse (for example when the picker opens from the notice), so
        // clicks that go to other apps close it too.
        monitors.observe(NSApplication.didResignActiveNotification) { [weak self] in self?.cancel() }
        monitors.global([.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in self?.cancel() }
    }

    private func startCountdown(seconds: Int) {
        guard seconds > 0, let model else { return }
        let start = Date()
        model.countdown = 0
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self, weak model] _ in
            guard let self, let model else { return }
            let p = Date().timeIntervalSince(start) / Double(seconds)
            if p >= 1 {
                self.stopCountdown()
                model.choose(index: model.selection, privately: false)
            } else {
                model.countdown = p
            }
        }
    }

    private func stopCountdown() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        model?.countdown = nil
    }

    private static func frameCentered(_ size: NSSize) -> NSRect {
        let area = NSScreen.pointerArea
        return NSRect(x: area.midX - size.width / 2, y: area.midY - size.height / 2 + area.height * 0.08,
                      width: size.width, height: size.height)
    }

    /// Below and to the right of the pointer, flipped to stay on screen.
    private static func frameNearPointer(_ size: NSSize) -> NSRect {
        let mouse = NSEvent.mouseLocation
        let area = NSScreen.pointerArea
        var origin = NSPoint(x: mouse.x + 12, y: mouse.y - size.height - 12)
        if origin.x + size.width > area.maxX - 8 { origin.x = mouse.x - size.width - 12 }
        origin.x = min(max(origin.x, area.minX + 8), area.maxX - size.width - 8)
        if origin.y < area.minY + 8 { origin.y = min(mouse.y + 12, area.maxY - size.height - 8) }
        origin.y = max(origin.y, area.minY + 8)
        return NSRect(origin: origin, size: size)
    }

    private func fitHeight() {
        guard let panel, let host else { return }
        host.layoutSubtreeIfNeeded()
        let size = host.fittingSize
        var f = panel.frame
        let top = f.maxY
        f.size = size
        f.origin.y = top - size.height
        panel.setFrame(f, display: true)
    }

    /// Returns nil for a key the picker used.
    private func handleKey(_ e: NSEvent) -> NSEvent? {
        guard let model, panel != nil else { return e }
        stopCountdown()
        let flags = e.modifierFlags
        let privately = flags.contains(.option)
        switch Int(e.keyCode) {
        case kVK_Escape:
            cancel(); return nil
        case kVK_Return, kVK_ANSI_KeypadEnter:
            model.choose(index: model.selection, privately: privately); return nil
        case kVK_DownArrow, kVK_Tab:
            model.move(1); return nil
        case kVK_UpArrow:
            model.move(-1); return nil
        case kVK_Delete:
            model.deleteBackward(flags.contains(.command) ? .all : (flags.contains(.option) ? .word : .character))
            return nil
        default:
            break
        }
        if flags.contains(.command) {
            guard e.charactersIgnoringModifiers == "c" else { return e }
            // ⌘C copies the link and closes the picker.
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(model.url.absoluteString, forType: .string)
            cancel()
            return nil
        }
        guard let chars = e.charactersIgnoringModifiers, let c = chars.first, chars.count == 1 else { return nil }
        if c.isNumber {
            model.choose(key: chars, privately: privately)
        } else if c.isLetter || (c == " " && !model.query.isEmpty) || c == "-" || c == "." {
            model.query.append(c)
        }
        return nil
    }

    private func choose(_ option: PickerOption, privately: Bool) {
        guard let model else { return }
        let url = model.url
        let remember = model.remember && !privately
        Sounds.play(.choose)
        if !url.siteKey.isEmpty { Store.shared.prefs.lastUsed[url.siteKey] = option.id }
        close()
        Router.shared.open(url, option.target, privately: privately && option.canBePrivate, source: model.source)
        if remember { Router.shared.remember(url, option.target) }
    }

    func cancel() {
        guard panel != nil else { return }
        let back = previousApp
        close()
        back?.activate()
    }

    func close() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        monitors.removeAll()
        bag.removeAll()
        panel?.orderOut(nil)
        panel = nil
        host = nil
        model = nil
    }
}

// MARK: - View

/// Sizes for the picker's two looks. Compact keeps every part, smaller and narrower.
struct PickerMetrics {
    var width: CGFloat = 404
    var corner: CGFloat = 14
    var inset: CGFloat = 16          // header and footer, left and right
    var sourceIcon: CGFloat = 18
    var sourceFont: CGFloat = 12
    var siteFont: CGFloat = 15
    var pathFont: CGFloat = 12
    var headerPad: CGFloat = 12      // header, top and bottom
    var filterHeight: CGFloat = 30
    var filterFont: CGFloat = 13
    var listInset: CGFloat = 8
    var rowHeight: CGFloat = 42
    var rowLead: CGFloat = 8
    var rowTrail: CGFloat = 10
    var rowSpacing: CGFloat = 10
    var keySize: CGFloat = 20
    var iconSize: CGFloat = 28
    var badgeSize: CGFloat = 15
    var titleFont: CGFloat = 13
    var subtitleFont: CGFloat = 11
    var tagFont: CGFloat = 10
    var sectionFont: CGFloat = 11
    var footerFont: CGFloat = 12
    var hintFont: CGFloat = 11
    var footerPad: CGFloat = 10      // footer top; bottom is 2 more
    /// Above this many rows the list scrolls.
    var maxRows = 11
    var listHeight: CGFloat = 470

    static let normal = PickerMetrics()
    static let compact = PickerMetrics(
        width: 300, corner: 12, inset: 12, sourceIcon: 14, sourceFont: 11, siteFont: 13, pathFont: 11, headerPad: 9,
        filterHeight: 26, filterFont: 12, listInset: 6, rowHeight: 34, rowLead: 8, rowTrail: 8, rowSpacing: 8, keySize: 17, iconSize: 22,
        badgeSize: 12, titleFont: 12, subtitleFont: 10, tagFont: 9, sectionFont: 10, footerFont: 11, hintFont: 10,
        footerPad: 8, listHeight: 392)

    static func of(_ size: PickerSize) -> PickerMetrics { size == .compact ? compact : normal }
}

struct PickerView: View {
    @ObservedObject var model: PickerModel
    var metrics = PickerMetrics.of(Store.shared.prefs.pickerSize)
    private var m: PickerMetrics { metrics }

    var body: some View {
        let rows = model.rows
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            FilterField(query: model.query, height: m.filterHeight, fontSize: m.filterFont, onClear: { model.query = "" })
                .padding(.horizontal, m.listInset + 4).padding(.top, m.headerPad - 2).padding(.bottom, 6)
            if rows.isEmpty {
                Text("No browser or app matches “\(model.query)”")
                    .font(.system(size: m.titleFont)).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).padding(.horizontal, m.inset).padding(.top, 14).padding(.bottom, 22)
            } else {
                if rows.count > m.maxRows {
                    ScrollViewReader { proxy in
                        ScrollView { list(rows) }
                            .frame(height: m.listHeight)
                            .onChange(of: model.selection) { i in
                                if rows.indices.contains(i) { proxy.scrollTo(rows[i].id) }
                            }
                    }
                } else {
                    list(rows)
                }
            }
            Divider()
            footer
        }
        .frame(width: m.width)
        .background(VisualEffect(material: .popover))
        .clipShape(RoundedRectangle(cornerRadius: m.corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: m.corner, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5))
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: m.headerPad / 2) {
                if model.showSource, let src = model.source {
                    HStack(spacing: m.sourceIcon / 2.25) {
                        if let icon = src.icon {
                            Image(nsImage: icon).resizable().frame(width: m.sourceIcon, height: m.sourceIcon)
                        }
                        (Text("From ") + Text(src.name).fontWeight(.semibold).foregroundColor(.primary))
                            .font(.system(size: m.sourceFont)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(model.site).font(.system(size: m.siteFont, weight: .semibold)).lineLimit(1)
                    Text(model.url.path.isEmpty ? model.url.absoluteString : model.url.path + (model.url.query.map { "?" + $0 } ?? ""))
                        .font(.system(size: m.pathFont)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // esc next to the close button: pressing it does the same.
            Button(action: model.onCancel) {
                HStack(spacing: 6) {
                    KeyChip(text: "esc", fontSize: 10, muted: true)
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                }
                .padding(.horizontal, 4)
                .frame(height: 22)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointerCursor()
            .help("Close (esc)")
        }
        .padding(.leading, m.inset).padding(.trailing, m.inset - 6).padding(.vertical, m.headerPad)
    }

    private func list(_ rows: [PickerModel.Row]) -> some View {
        VStack(spacing: 2) {
            ForEach(rows) { row in
                if row.index > 0, rows[row.index - 1].option.isApp {
                    HStack(spacing: 8) {
                        Text("Browsers").font(.system(size: m.sectionFont, weight: .semibold)).foregroundStyle(.secondary)
                        Rectangle().fill(Color.primary.opacity(0.1)).frame(height: 1)
                    }
                    .padding(.horizontal, m.inset - m.listInset).padding(.top, m.headerPad / 2).padding(.bottom, m.headerPad / 3)
                }
                PickerRow(row: row, metrics: m, selected: row.index == model.selection,
                          countdown: row.index == model.selection ? model.countdown : nil,
                          privately: model.optionHeld && row.option.canBePrivate)
                    .id(row.id)
                    .contentShape(Rectangle())
                    .onTapGesture { model.choose(index: row.index, privately: NSEvent.modifierFlags.contains(.option)) }
                    .pointerCursor()
                    .onHover { inside in
                        if inside && model.selection != row.index { model.stopCountdown(); model.selection = row.index }
                    }
            }
        }
        .padding(.horizontal, m.listInset).padding(.bottom, m.listInset).padding(.top, 2)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: m.footerPad) {
            HStack(spacing: 10) {
                (Text("Always open ") + Text(model.site).fontWeight(.semibold) + Text(" with my choice")).font(.system(size: m.footerFont))
                    .lineLimit(1).truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)
                LDSwitch(isOn: $model.remember, small: true)
            }
            .contentShape(Rectangle())
            .onTapGesture { model.remember.toggle() }
            .pointerCursor()
            HStack(spacing: m.footerPad + 2) {
                KeyHint(key: model.keyRange, label: "open", fontSize: m.hintFont)
                KeyHint(key: "↩", label: "open selected", fontSize: m.hintFont)
                if model.anyPrivate { KeyHint(key: "⌥", label: "private", active: model.optionHeld, fontSize: m.hintFont) }
            }
        }
        .padding(.horizontal, m.inset).padding(.top, m.footerPad).padding(.bottom, m.footerPad + 2)
    }
}

struct PickerRow: View {
    let row: PickerModel.Row
    var metrics = PickerMetrics.normal
    let selected: Bool
    var countdown: Double? = nil
    /// ⌥ is held and this row opens a private window.
    var privately = false

    var body: some View {
        let m = metrics
        HStack(spacing: m.rowSpacing) {
            KeyCap(key: row.key, inverted: selected, size: m.keySize)
                .overlay {
                    if let countdown { CountdownOutline(progress: countdown, keyCorner: KeyCap.cornerRadius(for: m.keySize)) }
                }
            BadgedIcon(icon: row.option.icon, badge: row.option.badge, badgeColor: row.option.badgeColor, size: m.iconSize,
                       ring: Color(nsColor: .windowBackgroundColor), badgeSize: m.badgeSize)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.option.title).font(.system(size: m.titleFont, weight: .semibold)).lineLimit(1)
                Text(privately ? "Opens a private window" : row.option.subtitle).font(.system(size: m.subtitleFont)).lineLimit(1)
                    .foregroundStyle(selected ? Color.white.opacity(0.88) : Color.secondary)
            }
            Spacer(minLength: 0)
            if privately {
                HStack(spacing: 4) {
                    Image(systemName: "eye.slash.fill").font(.system(size: 9, weight: .semibold))
                    Text("Private").font(.system(size: m.tagFont, weight: .semibold))
                }
                .foregroundStyle(selected ? T.privateMode : Color.white)
                .padding(.horizontal, 7).padding(.vertical, 3)
                .background(Capsule().fill(selected ? Color.white : T.privateMode))
                .transition(.opacity)
            }
            if row.option.isApp {
                Text("App").font(.system(size: m.tagFont, weight: .semibold))
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 4).fill(selected ? Color.white.opacity(0.22) : Color.primary.opacity(0.07)))
            }
        }
        .foregroundStyle(selected ? Color.white : Color.primary)
        .padding(.leading, m.rowLead).padding(.trailing, m.rowTrail)
        .frame(height: m.rowHeight)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(selected ? Color.accentColor : Color.clear))
    }
}

/// The auto-open countdown: a rounded square around the key cap, the same shape with an even
/// gap all round, filling in clockwise from the top.
struct CountdownOutline: View {
    let progress: Double
    /// The key cap's corner radius, so the outline keeps the same shape.
    var keyCorner = KeyCap.cornerRadius(for: 20)

    private static let gap: CGFloat = 2
    private static let line: CGFloat = 2
    /// How far the line's centre sits outside the key cap.
    private static let offset = gap + line / 2

    var body: some View {
        let shape = Outline(cornerRadius: keyCorner + Self.offset)
        ZStack {
            shape.stroke(Color.white.opacity(0.3), lineWidth: Self.line)
            shape.trim(from: 0, to: progress)
                .stroke(Color.white, style: StrokeStyle(lineWidth: Self.line, lineCap: .round, lineJoin: .round))
        }
        .padding(-Self.offset)
    }

    /// A rounded rectangle whose outline starts at the top centre and runs clockwise, so a trim
    /// fills it like a clock hand.
    struct Outline: Shape {
        let cornerRadius: CGFloat

        func path(in r: CGRect) -> Path {
            let c = min(cornerRadius, r.width / 2, r.height / 2)
            var p = Path()
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.maxY), radius: c)
            p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: c)
            p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: c)
            p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY), radius: c)
            p.closeSubpath()
            return p
        }
    }
}

/// Where typed letters show up. The picker takes the keys itself, so this only draws them.
struct FilterField: View {
    let query: String
    var height: CGFloat = 30
    var fontSize: CGFloat = 13
    let onClear: () -> Void
    @State private var blink = false

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass").font(.system(size: fontSize - 1, weight: .medium)).foregroundStyle(.secondary)
            HStack(spacing: 1) {
                if !query.isEmpty { Text(query).font(.system(size: fontSize)).foregroundStyle(.primary).lineLimit(1) }
                Rectangle().fill(T.accent).frame(width: 1.5, height: fontSize + 2).opacity(blink ? 0 : 1)
                if query.isEmpty {
                    Text("Type to filter").font(.system(size: fontSize)).foregroundStyle(.tertiary).padding(.leading, 2)
                }
            }
            Spacer(minLength: 4)
            if !query.isEmpty {
                Image(systemName: "xmark.circle.fill").font(.system(size: fontSize - 1)).foregroundStyle(.tertiary)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onClear)
                    .pointerCursor()
                    .help("Clear (⌘⌫)")
            }
        }
        .padding(.horizontal, height * 0.3)
        .frame(height: height)
        .contentShape(Rectangle())
        .textCursor()
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Color.primary.opacity(0.06)))
        .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous)
            .strokeBorder(query.isEmpty ? Color.primary.opacity(0.08) : T.accent.opacity(0.7), lineWidth: query.isEmpty ? 0.5 : 1))
        .onAppear {
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true).delay(0.3)) { blink = true }
        }
    }
}
