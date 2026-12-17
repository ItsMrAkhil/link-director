import AppKit

enum BrowserEngine: String {
    case chromium, firefox, safari, arc, other
}

/// One row in the picker's browser list: a browser, or one profile of a browser.
struct BrowserProfile: Identifiable, Hashable {
    let id: String              // bundle ID, or "bundleID#profileDir" for a profile
    let bundleID: String
    let appURL: URL
    let appName: String
    let profileName: String?
    let profileDir: String?     // Chromium profile folder, or Firefox profile name
    let detail: String          // e.g. the profile's account email
    let engine: BrowserEngine
    var addedByUser = false
    /// Nightly and testing builds, and a spare default profile: left out of the picker until turned on.
    var offByDefault = false

    /// "Chrome" rather than "Google Chrome", as the picker shows it.
    var shortName: String {
        appName.replacingOccurrences(of: "Google ", with: "").replacingOccurrences(of: "Microsoft ", with: "")
            .replacingOccurrences(of: " Browser", with: "")
    }
    /// Shown under a browser that opens without a profile: Safari, a browser with one profile, and so on.
    static let noProfile = "Default, no profile"
    var displayName: String { profileName.map { "\(shortName) · \($0)" } ?? shortName }
    /// Arc has no launch option for this, but opens incognito windows through AppleScript.
    var supportsPrivate: Bool { engine == .chromium || engine == .firefox || engine == .arc }
    var supportsNewWindow: Bool { engine == .chromium || engine == .firefox }
    var icon: NSImage { AppIcon.of(appURL) }
}

/// Where a link opened from, taken from the Apple event's sender.
struct LinkSource {
    let name: String
    let bundleID: String?
    let icon: NSImage?
}

/// A place a link can open.
enum Target {
    case browser(BrowserProfile)
    case app(AppEntry, appURL: URL, openURL: URL)

    var optionID: String {
        switch self {
        case .browser(let b): return b.id
        case .app(let a, _, _): return a.optionID
        }
    }

    var title: String {
        switch self {
        case .browser(let b): return Store.shared.name(for: b)
        case .app(let a, _, _): return a.name
        }
    }

    var icon: NSImage {
        switch self {
        case .browser(let b): return b.icon
        case .app(_, let appURL, _): return AppIcon.of(appURL)
        }
    }
}

enum AppMode: String, Codable, CaseIterable, Identifiable {
    case ask, auto, never
    var id: String { rawValue }
    var label: String {
        switch self {
        case .ask: return "Show as option 0"
        case .auto: return "Open automatically"
        case .never: return "Never, use a browser"
        }
    }
}

enum Appearance: String, Codable, CaseIterable, Identifiable {
    case light, dark, system
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

enum PickerPosition: String, Codable { case pointer, center }
enum PickerSize: String, Codable { case normal, compact }
enum SelectFirst: String, Codable { case lastUsed, first }

struct Rule: Codable, Identifiable, Hashable {
    enum Kind: String, Codable { case browser, app, ask }
    enum Match: String, Codable, CaseIterable, Identifiable {
        case domainEndsWith, domainIs, startsWith, any
        var id: String { rawValue }
        /// In the rule editor's menu.
        var label: String {
            switch self {
            case .domainEndsWith: return "Is on a site, or its subdomains"
            case .domainIs: return "Is on exactly this site"
            case .startsWith: return "Starts with"
            case .any: return "Is any link"
            }
        }
        /// In the rules list, around the pattern: "Exactly github.com", "github.com and its subdomains".
        var before: String? {
            switch self {
            case .domainEndsWith: return nil
            case .domainIs: return "Exactly"
            case .startsWith: return "Links starting with"
            case .any: return "Any link"
            }
        }
        var after: String? { self == .domainEndsWith ? "and its subdomains" : nil }

        /// What the rule catches, spelled out for a pattern.
        func example(_ pattern: String) -> String {
            let p = pattern.isEmpty ? (self == .startsWith ? "github.com/acme/" : "github.com") : pattern
            switch self {
            case .domainEndsWith: return "Matches \(p), www.\(p) and gist.\(p)"
            case .domainIs: return "Matches \(p) and www.\(p), but not gist.\(p)"
            case .startsWith: return "Matches \(p) and every link under it"
            case .any: return "Matches every link"
            }
        }
    }

    var id = UUID()
    var match: Match = .domainEndsWith
    var pattern: String
    var sourceBundleID: String?
    var sourceName: String?
    var kind: Kind
    /// The browser or app to open. For `ask`, the option to select first (may be empty).
    var targetID: String
    var enabled = true

    init(match: Match = .domainEndsWith, pattern: String, sourceBundleID: String? = nil, sourceName: String? = nil,
         kind: Kind, targetID: String, enabled: Bool = true) {
        self.match = match
        self.pattern = pattern
        self.sourceBundleID = sourceBundleID
        self.sourceName = sourceName
        self.kind = kind
        self.targetID = targetID
        self.enabled = enabled
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(UUID.self, forKey: .id)) ?? UUID()
        pattern = (try? c.decode(String.self, forKey: .pattern)) ?? ""
        sourceBundleID = try? c.decodeIfPresent(String.self, forKey: .sourceBundleID)
        sourceName = try? c.decodeIfPresent(String.self, forKey: .sourceName)
        kind = (try? c.decode(Kind.self, forKey: .kind)) ?? .ask
        targetID = (try? c.decode(String.self, forKey: .targetID)) ?? ""
        enabled = (try? c.decode(Bool.self, forKey: .enabled)) ?? true
        // Rules saved before match types existed matched the site and its subdomains.
        match = (try? c.decode(Match.self, forKey: .match)) ?? (pattern.contains("/") ? .startsWith : .domainEndsWith)
    }

    static func bare(_ s: String) -> String {
        var p = s.lowercased().trimmingCharacters(in: .whitespaces)
        for prefix in ["https://", "http://", "www."] where p.hasPrefix(prefix) { p.removeFirst(prefix.count) }
        if p.hasPrefix("*.") { p.removeFirst(2) }
        return p
    }

    func matches(_ url: URL, sourceBundleID source: String?) -> Bool {
        guard enabled else { return false }
        if let need = sourceBundleID, need != source { return false }
        let host = url.siteKey
        let p = Rule.bare(pattern)
        switch match {
        case .any:
            return true
        case .domainIs:
            return !p.isEmpty && host == p
        case .domainEndsWith:
            return !p.isEmpty && (host == p || host.hasSuffix("." + p))
        case .startsWith:
            guard !p.isEmpty else { return false }
            let full = host + url.path.lowercased() + (url.query.map { "?" + $0.lowercased() } ?? "")
            return full.hasPrefix(p) || (full + "/").hasPrefix(p)
        }
    }
}

struct CustomApp: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var name: String
    var bundleID: String
    var domains: [String]
}

struct RecentLink: Identifiable, Codable {
    var id = UUID()
    let url: URL
    let openedIn: String
    var targetID: String = ""
    var source: String?
    let date: Date
}

struct Prefs: Codable {
    var askEnabled = true
    var pausedUntil: Date?
    var showSource = true
    var sounds = true
    var stripTracking = true
    var expandShortLinks = false
    var appearance: Appearance = .system
    var pickerPosition: PickerPosition = .pointer
    var pickerSize: PickerSize = .normal
    var selectFirst: SelectFirst = .lastUsed
    var autoOpenDelay = 0
    var hidden: [String] = []
    /// Browsers that are off by default but turned on in Settings.
    var shown: [String] = []
    var order: [String] = []
    var labels: [String: String] = [:]
    var newWindow: [String] = []
    var noPrivate: [String] = []
    var badgeColors: [String: Int] = [:]
    var extraApps: [String] = []
    var fallbackID: String?
    var defaultAppMode: AppMode = .ask
    var appModes: [String: AppMode] = [:]
    var customApps: [CustomApp] = []
    var rules: [Rule] = []
    var recent: [RecentLink] = []
    var lastUsed: [String: String] = [:]
    var previousDefault: String?
    var onboarded = false
    var checkForUpdates = true
    var lastUpdateCheck: Date?
    var latestRelease: Release?
    /// The newest version a notice has already announced.
    var notifiedVersion: String?
    /// Until then the Buy Me a Coffee banner is hidden, after someone said they bought one.
    var supportHiddenUntil: Date?

    /// How long the banner stays away after "Yes, I did".
    static let supportBreak: TimeInterval = 30 * 24 * 60 * 60

    /// A browser saved as one row, before Link Director listed its profiles, keeps being hidden, and keeps
    /// its new-window and private-window choices, once its profiles take over from that row. Only for
    /// profiles not seen before, so it happens once. Returns whether anything changed.
    mutating func carryOverToProfiles(of list: [BrowserProfile]) -> Bool {
        let known = Set(order)
        let ids = Set(list.map(\.id))
        var changed = false
        for (bundle, rows) in Dictionary(grouping: list.filter { $0.profileDir != nil }, by: \.bundleID) {
            guard known.contains(bundle), !ids.contains(bundle), !rows.contains(where: { known.contains($0.id) }) else { continue }
            for path in [\Prefs.hidden, \Prefs.newWindow, \Prefs.noPrivate] where self[keyPath: path].contains(bundle) {
                for r in rows where !self[keyPath: path].contains(r.id) {
                    self[keyPath: path].append(r.id)
                    changed = true
                }
            }
        }
        return changed
    }

    /// The banner is taking its break.
    func supportOnBreak(at now: Date = Date()) -> Bool { supportHiddenUntil.map { now < $0 } ?? false }

    init() {}

    // Read each key on its own, so adding a setting never wipes an older settings file.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T { o(key) ?? fallback }
        func o<T: Decodable>(_ key: CodingKeys) -> T? { (try? c.decodeIfPresent(T.self, forKey: key)) ?? nil }
        askEnabled = v(.askEnabled, true)
        pausedUntil = o(.pausedUntil)
        showSource = v(.showSource, true)
        sounds = v(.sounds, true)
        stripTracking = v(.stripTracking, true)
        expandShortLinks = v(.expandShortLinks, false)
        appearance = v(.appearance, Appearance.system)
        pickerPosition = v(.pickerPosition, PickerPosition.pointer)
        pickerSize = v(.pickerSize, PickerSize.normal)
        selectFirst = v(.selectFirst, SelectFirst.lastUsed)
        autoOpenDelay = v(.autoOpenDelay, 0)
        hidden = v(.hidden, [])
        shown = v(.shown, [])
        order = v(.order, [])
        labels = v(.labels, [:])
        newWindow = v(.newWindow, [])
        noPrivate = v(.noPrivate, [])
        badgeColors = v(.badgeColors, [:])
        extraApps = v(.extraApps, [])
        fallbackID = o(.fallbackID)
        defaultAppMode = v(.defaultAppMode, AppMode.ask)
        appModes = v(.appModes, [:])
        customApps = v(.customApps, [])
        rules = v(.rules, [])
        recent = v(.recent, [])
        lastUsed = v(.lastUsed, [:])
        previousDefault = o(.previousDefault)
        onboarded = v(.onboarded, false)
        checkForUpdates = v(.checkForUpdates, true)
        lastUpdateCheck = o(.lastUpdateCheck)
        latestRelease = o(.latestRelease)
        notifiedVersion = o(.notifiedVersion)
        supportHiddenUntil = o(.supportHiddenUntil)
    }
}
