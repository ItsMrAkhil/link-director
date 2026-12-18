import AppKit
import ServiceManagement
import SwiftUI

final class Store: ObservableObject {
    static let shared = Store()

    @Published var prefs: Prefs {
        didSet {
            save()
            if prefs.appearance != oldValue.appearance { applyAppearance() }
            if prefs.order != oldValue.order { sortBrowsers() }
        }
    }
    @Published private(set) var browsers: [BrowserProfile] = []
    var recent: [RecentLink] { prefs.recent }
    @Published private(set) var isDefaultBrowser = false

    let catalog = AppCatalog.all
    private let fileURL: URL

    init() {
        // The app's own Application Support folder: inside its container in the App Store build.
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Link Director", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // LINKDIRECTOR_SETTINGS points at another settings file, for testing.
        fileURL = ProcessInfo.processInfo.environment["LINKDIRECTOR_SETTINGS"].map { URL(fileURLWithPath: $0) }
            ?? dir.appendingPathComponent("settings.json")
        if let data = try? Data(contentsOf: fileURL), let p = try? JSONDecoder().decode(Prefs.self, from: data) {
            prefs = p
        } else {
            prefs = Prefs()
        }
        refreshBrowsers()
        refreshDefault()
    }

    private func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try enc.encode(prefs).write(to: fileURL, options: .atomic)
        } catch {
            NSLog("Link Director: couldn’t save settings: \(error.localizedDescription)")
        }
    }

    // MARK: Browsers

    func refreshBrowsers() {
        AppIcon.reset()
        var found = BrowserFinder.find(extra: prefs.extraApps)
        if ProcessInfo.processInfo.environment["LINKDIRECTOR_DEMO"] != nil { found = Self.demo(found) }
        // Keep the number keys people know: once there is a list, newcomers go to the end.
        if prefs.order.isEmpty, !browsers.isEmpty, Set(found.map(\.id)) != Set(browsers.map(\.id)) {
            prefs.order = browsers.map(\.id)
        }
        var carried = prefs
        if carried.carryOverToProfiles(of: found) { prefs = carried }
        let list = sorted(found)
        // Publishing redraws every open window; skip it when nothing changed.
        if list != browsers { browsers = list }
    }

    private var rescanTimer: Timer?

    /// Finds browsers installed or removed, and profiles added, while Link Director runs.
    func startWatchingBrowsers() {
        rescanTimer?.invalidate()
        rescanTimer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            guard !PickerWindow.shared.isShowing else { return }
            self?.refreshBrowsers()
        }
        rescanTimer?.tolerance = 15
    }

    func addBrowser(at url: URL) {
        guard !prefs.extraApps.contains(url.path) else { return }
        prefs.extraApps.append(url.path)
        refreshBrowsers()
    }

    func removeBrowser(_ b: BrowserProfile) {
        prefs.extraApps.removeAll { $0 == b.appURL.path }
        refreshBrowsers()
    }

    /// The name shown in the picker. For a profile, the label replaces the profile's name. A browser
    /// itself always shows its app's name: there's no field to rename it, so an old label is ignored.
    func label(for b: BrowserProfile) -> String {
        guard let profile = b.profileName else { return b.shortName }
        return prefs.labels[b.id] ?? profile
    }

    func setLabel(_ text: String, for b: BrowserProfile) {
        let t = text.trimmingCharacters(in: .whitespaces)
        let new: String? = (t.isEmpty || t == (b.profileName ?? b.shortName)) ? nil : t
        if prefs.labels[b.id] != new { prefs.labels[b.id] = new }
    }

    func name(for b: BrowserProfile) -> String {
        b.profileName == nil ? label(for: b) : "\(b.shortName) · \(label(for: b))"
    }

    /// The badge letter on the browser icon, which tells profiles of one browser apart. A browser
    /// with a single profile has nothing to tell apart, so it shows none.
    func badge(for b: BrowserProfile) -> String? {
        guard b.profileName != nil, Self.hasOtherProfiles(b, in: browsers) else { return nil }
        return label(for: b).first.map { String($0).uppercased() }
    }

    /// Whether the list has another row of the same browser.
    static func hasOtherProfiles(_ b: BrowserProfile, in list: [BrowserProfile]) -> Bool {
        list.contains { $0.bundleID == b.bundleID && $0.id != b.id }
    }

    func badgeIndex(for b: BrowserProfile) -> Int { prefs.badgeColors[b.id] ?? BadgeColor.index(for: b.id) }
    func badgeColor(for b: BrowserProfile) -> Color { BadgeColor.palette[badgeIndex(for: b)] }

    func opensNewWindow(_ b: BrowserProfile) -> Bool { b.supportsNewWindow && prefs.newWindow.contains(b.id) }
    func setOpensNewWindow(_ on: Bool, for b: BrowserProfile) { set(b.id, in: \.newWindow, present: on) }

    func optionOpensPrivate(_ b: BrowserProfile) -> Bool { b.supportsPrivate && !prefs.noPrivate.contains(b.id) }
    func setOptionOpensPrivate(_ on: Bool, for b: BrowserProfile) { set(b.id, in: \.noPrivate, present: !on) }

    /// Adds or removes an ID in one of the per-browser lists, saving once.
    private func set(_ id: String, in list: WritableKeyPath<Prefs, [String]>, present: Bool) {
        var ids = prefs[keyPath: list].filter { $0 != id }
        if present { ids.append(id) }
        if ids != prefs[keyPath: list] { prefs[keyPath: list] = ids }
    }

    /// `LINKDIRECTOR_DEMO=1`, for screenshots: sample account emails, Chrome as two sample profiles,
    /// and no Chrome for Testing.
    private static func demo(_ list: [BrowserProfile]) -> [BrowserProfile] {
        var out: [BrowserProfile] = []
        for b in list where !b.bundleID.lowercased().contains("chrome.for.testing") {
            // Chrome shows as two sample profiles, Work and Personal, to show what profiles look like.
            if b.bundleID == "com.google.Chrome" {
                guard !out.contains(where: { $0.bundleID == b.bundleID }) else { continue }
                for (dir, name, mail) in [("Profile 1", "Work", "you@acme.example"), ("Profile 2", "Personal", "you@example.com")] {
                    out.append(BrowserProfile(id: "\(b.bundleID)#\(dir)", bundleID: b.bundleID, appURL: b.appURL, appName: b.appName,
                                              profileName: name, profileDir: dir, detail: mail, engine: b.engine))
                }
                continue
            }
            // Other browsers keep their rows, but never a real person's profile name or account.
            guard b.profileName != nil || b.detail.contains("@") else { out.append(b); continue }
            out.append(BrowserProfile(id: b.id, bundleID: b.bundleID, appURL: b.appURL, appName: b.appName,
                                      profileName: b.profileName == nil ? nil : "Personal", profileDir: b.profileDir,
                                      detail: b.detail.contains("@") ? "you@example.com" : b.detail, engine: b.engine,
                                      addedByUser: b.addedByUser, offByDefault: b.offByDefault))
        }
        return out
    }

    /// Number key in the picker, or nil when hidden or past 9.
    func numberKey(for b: BrowserProfile) -> String? {
        guard let i = visibleBrowsers.firstIndex(where: { $0.id == b.id }), i < 9 else { return nil }
        return String(i + 1)
    }

    private func sortBrowsers() {
        let list = sorted(browsers)
        if list != browsers { browsers = list }
    }

    /// In the order set in Settings; browsers not placed yet keep the order they were found in, after the rest.
    /// Two kinds of newcomer go next to their own browser instead, so no one's number keys move:
    /// a hidden one (it has no key) just above its browser's rows, and profiles that replace the
    /// browser's own row (saved before its profiles were listed) in that row's place.
    private func sorted(_ list: [BrowserProfile]) -> [BrowserProfile] {
        guard !prefs.order.isEmpty else { return list }
        let saved = Dictionary(prefs.order.enumerated().map { ($1, Double($0)) }, uniquingKeysWith: { a, _ in a })
        var pos = saved
        for b in list where saved[b.id] == nil {
            let siblings = list.filter { $0.bundleID == b.bundleID && saved[$0.id] != nil }
            if !isVisible(b) {
                if let first = siblings.compactMap({ saved[$0.id] }).min() { pos[b.id] = first - 0.5 }
            } else if !list.contains(where: { $0.id == b.bundleID }), let at = saved[b.bundleID] {
                pos[b.id] = at + 0.5
            }
        }
        return list.enumerated().sorted { a, b in
            switch (pos[a.element.id], pos[b.element.id]) {
            case let (x?, y?): return x != y ? x < y : a.offset < b.offset
            case (_?, nil): return true
            case (nil, _?): return false
            default: return a.offset < b.offset
            }
        }.map(\.element)
    }

    func moveBrowsers(from: IndexSet, to: Int) {
        var list = browsers
        list.move(fromOffsets: from, toOffset: to)
        browsers = list
        prefs.order = list.map(\.id)
    }

    var visibleBrowsers: [BrowserProfile] { browsers.filter(isVisible) }

    func isVisible(_ b: BrowserProfile) -> Bool {
        !prefs.hidden.contains(b.id) && (!b.offByDefault || prefs.shown.contains(b.id))
    }

    /// True for the only browser still in the picker, which can't be hidden.
    func isLastVisible(_ b: BrowserProfile) -> Bool {
        isVisible(b) && visibleBrowsers.count == 1
    }

    func setVisible(_ b: BrowserProfile, _ on: Bool) {
        // Keep at least one browser in the picker, or every link would open an empty one.
        if !on && isLastVisible(b) { return }
        set(b.id, in: \.hidden, present: !on)
        if b.offByDefault { set(b.id, in: \.shown, present: on) }
    }

    /// A browser by ID. A plain bundle ID, saved before Link Director listed that browser's profiles,
    /// finds its first shown profile, so older rules and choices keep working.
    func browser(id: String) -> BrowserProfile? {
        if let b = browsers.first(where: { $0.id == id }) { return b }
        guard !id.contains("#") else { return nil }
        return visibleBrowsers.first { $0.bundleID == id } ?? browsers.first { $0.bundleID == id }
    }

    /// Where links go when the picker is off or paused: browser 1.
    var fallback: BrowserProfile? { prefs.fallbackID.flatMap(browser(id:)) ?? visibleBrowsers.first ?? browsers.first }

    /// The icon for whatever a recent link opened in.
    func icon(forOptionID id: String) -> NSImage? {
        if let app = allApps.first(where: { $0.optionID == id }) { return appIcon(for: app) }
        return browser(id: id)?.icon
    }

    // MARK: Picker on/off

    var isPaused: Bool { (prefs.pausedUntil ?? .distantPast) > Date() }
    var pickerActive: Bool { prefs.askEnabled && !isPaused }

    func pause(for seconds: TimeInterval) { prefs.pausedUntil = Date().addingTimeInterval(seconds) }

    /// "Until tomorrow" means tomorrow at 9:00 in the morning.
    func pauseUntilTomorrow() {
        let cal = Calendar.current
        let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date()))!
        prefs.pausedUntil = cal.date(bySettingHour: 9, minute: 0, second: 0, of: tomorrow)
    }

    /// "3:45 PM", "tomorrow 9:00 AM" or "Fri 9:00 AM".
    var pausedUntilText: String {
        guard let until = prefs.pausedUntil else { return "" }
        let time = until.formatted(date: .omitted, time: .shortened)
        let cal = Calendar.current
        if cal.isDateInToday(until) { return time }
        if cal.isDateInTomorrow(until) { return "tomorrow \(time)" }
        return until.formatted(.dateTime.weekday(.abbreviated)) + " " + time
    }
    func resume() { prefs.pausedUntil = nil; prefs.askEnabled = true }

    /// The menu bar switch: on resumes the picker, off turns it off until switched back on.
    func setPickerActive(_ on: Bool) {
        if on { resume(); return }
        prefs.askEnabled = false
        prefs.pausedUntil = nil
    }

    // MARK: Apps

    var allApps: [AppEntry] { catalog + prefs.customApps.map(AppEntry.custom) }
    func app(id: String) -> AppEntry? { allApps.first { $0.id == id } }

    /// An app's own setting, or nil when it follows the default.
    func ownMode(for app: AppEntry) -> AppMode? { prefs.appModes[app.id] ?? (app.defaultMode == .auto ? .auto : nil) }
    func mode(for app: AppEntry) -> AppMode { ownMode(for: app) ?? prefs.defaultAppMode }
    func setMode(_ m: AppMode?, for app: AppEntry) { prefs.appModes[app.id] = m }

    func removeCustomApp(_ app: AppEntry) {
        prefs.customApps.removeAll { "custom:\($0.id)" == app.id }
        prefs.appModes[app.id] = nil
    }

    func appURL(for app: AppEntry) -> URL? {
        app.bundleIDs.lazy.compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }.first
    }

    /// The installed app's own icon, or nil when it isn't installed.
    func appIcon(for app: AppEntry) -> NSImage? { appURL(for: app).map(AppIcon.of) }

    /// The installed app that can open this link, if any.
    func appTarget(for url: URL) -> (entry: AppEntry, target: Target)? {
        for app in allApps {
            guard let openURL = app.transform(url), let appURL = appURL(for: app) else { continue }
            return (app, .app(app, appURL: appURL, openURL: openURL))
        }
        return nil
    }

    func target(for rule: Rule, url: URL) -> Target? {
        switch rule.kind {
        case .browser:
            return browser(id: rule.targetID).map(Target.browser)
        case .app:
            guard let app = app(id: rule.targetID), let appURL = appURL(for: app) else { return nil }
            return .app(app, appURL: appURL, openURL: app.transform(url) ?? url)
        case .ask:
            return nil
        }
    }

    func targetName(for rule: Rule) -> String {
        switch rule.kind {
        case .ask: return browser(id: rule.targetID).map { "Ask, with \(name(for: $0)) selected" } ?? "Show the picker"
        case .browser: return browser(id: rule.targetID).map(name(for:)) ?? "Missing browser"
        case .app: return app(id: rule.targetID).map { "\($0.name) app" } ?? "Missing app"
        }
    }

    // MARK: Recent links, default browser, appearance, login

    func addRecent(_ url: URL, openedIn: String, targetID: String, source: String?) {
        var list = prefs.recent.filter { $0.url != url }
        list.insert(RecentLink(url: url, openedIn: openedIn, targetID: targetID, source: source, date: Date()), at: 0)
        prefs.recent = Array(list.prefix(5))
    }

    func refreshDefault() {
        let now = DefaultBrowser.isDefault
        if now != isDefaultBrowser { isDefaultBrowser = now }
    }

    func applyAppearance() {
        switch prefs.appearance {
        case .light: NSApp?.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp?.appearance = NSAppearance(named: .darkAqua)
        case .system: NSApp?.appearance = nil
        }
    }

    /// On when the app is a login item, including while macOS waits for it to be allowed.
    var opensAtLogin: Bool {
        get { [.enabled, .requiresApproval].contains(SMAppService.mainApp.status) }
        set {
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                loginItemError = nil
            } catch {
                loginItemError = "macOS didn’t allow it: \(error.localizedDescription)"
                NSLog("Link Director: open at login failed: \(error.localizedDescription)")
            }
            objectWillChange.send()
        }
    }

    /// The last Open at login change that failed, shown under the switch.
    var loginItemError: String?

    /// Turned off in System Settings → General → Login Items: it won't open until allowed there.
    var loginItemNeedsApproval: Bool { SMAppService.mainApp.status == .requiresApproval }

    func openLoginItemsSettings() { SMAppService.openSystemSettingsLoginItems() }
}

enum LoginItem {
    static func describe(_ s: SMAppService.Status) -> String {
        switch s {
        case .enabled: return "on"
        case .notRegistered: return "off"
        case .requiresApproval: return "waiting for approval in System Settings → General → Login Items"
        case .notFound: return "not found (the app isn't where macOS expects it)"
        @unknown default: return "unknown"
        }
    }
}
