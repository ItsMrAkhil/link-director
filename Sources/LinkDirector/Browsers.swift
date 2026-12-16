import AppKit
import UniformTypeIdentifiers

enum BrowserFinder {
    /// Chromium browsers and their folder under ~/Library/Application Support.
    static let chromiumData: [String: String] = [
        "com.google.Chrome": "Google/Chrome",
        "com.google.Chrome.beta": "Google/Chrome Beta",
        "com.google.Chrome.dev": "Google/Chrome Dev",
        "com.google.Chrome.canary": "Google/Chrome Canary",
        "com.brave.Browser": "BraveSoftware/Brave-Browser",
        "com.brave.Browser.beta": "BraveSoftware/Brave-Browser-Beta",
        "com.brave.Browser.nightly": "BraveSoftware/Brave-Browser-Nightly",
        "com.microsoft.edgemac": "Microsoft Edge",
        "com.microsoft.edgemac.Beta": "Microsoft Edge Beta",
        "com.microsoft.edgemac.Dev": "Microsoft Edge Dev",
        "com.vivaldi.Vivaldi": "Vivaldi",
        "org.chromium.Chromium": "Chromium",
    ]
    static let firefoxIDs: Set<String> = ["org.mozilla.firefox", "org.mozilla.firefoxdeveloperedition", "org.mozilla.nightly"]
    static let preferredOrder = [
        "com.google.Chrome", "com.apple.Safari", "org.mozilla.firefox", "company.thebrowser.Browser",
        "com.microsoft.edgemac", "com.brave.Browser", "com.vivaldi.Vivaldi",
    ]

    /// Apps that register for web links but aren't browsers: other link pickers (which would
    /// send links round in a loop), terminals and editors.
    static let notBrowsers: Set<String> = [
        "app.loshadki.OpenIn", "app.loshadki.OpenIn4", "com.sindresorhus.Velja", "net.kassett.finicky",
        "com.browserosaurus", "com.choosyosx.Choosy", "com.dbuchanan.Bumpr", "com.johnste.finicky",
        "com.googlecode.iterm2", "com.apple.Terminal", "com.apple.dt.Xcode", "com.microsoft.VSCode",
        "com.apple.TextEdit", "com.barebones.bbedit",
    ]

    static var supportDir: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    static func engine(for id: String) -> BrowserEngine {
        if chromiumData[id] != nil { return .chromium }
        if firefoxIDs.contains(id) { return .firefox }
        switch id {
        case "com.apple.Safari": return .safari
        case "company.thebrowser.Browser": return .arc
        default: return .other
        }
    }

    /// Every installed browser, with one entry per profile where there is more than one.
    static func find(extra: [String] = []) -> [BrowserProfile] {
        let ws = NSWorkspace.shared
        let web = Set(ws.urlsForApplications(toOpen: DefaultBrowser.probeURL))
        let html = Set(ws.urlsForApplications(toOpen: UTType.html))
        // Also the installed copy's ID, for when this runs from `swift run` without a bundle ID.
        let own: Set<String?> = [Bundle.main.bundleIdentifier, "app.linkdirector.LinkDirector"]

        // Keep one copy of each app, preferring /Applications.
        var byID: [String: URL] = [:]
        for url in web where html.contains(url) {
            guard let id = Bundle(url: url)?.bundleIdentifier, !own.contains(id), !notBrowsers.contains(id) else { continue }
            if let existing = byID[id], existing.path.hasPrefix("/Applications/") { continue }
            byID[id] = url
        }

        var added: Set<String> = []
        for path in extra {
            let url = URL(fileURLWithPath: path)
            guard let id = Bundle(url: url)?.bundleIdentifier, !own.contains(id), byID[id] == nil else { continue }
            byID[id] = url
            added.insert(id)
        }

        var result: [BrowserProfile] = []
        for (id, url) in byID {
            let name = url.appDisplayName
            let engine = engine(for: id)
            let profiles: [FoundProfile]
            switch engine {
            case .chromium: profiles = chromiumProfiles(folder: chromiumData[id] ?? "")
            case .firefox: profiles = firefoxProfiles()
            default: profiles = []
            }
            if profiles.count > 1 {
                result += profiles.map { p in
                    BrowserProfile(id: "\(id)#\(p.dir)", bundleID: id, appURL: url, appName: name, profileName: p.name,
                                   profileDir: p.dir, detail: p.detail, engine: engine, addedByUser: added.contains(id))
                }
            } else {
                // One profile: the app itself. Chromium's single profile still names its account.
                let detail = engine == .chromium ? profiles.first?.detail ?? "" : ""
                result.append(BrowserProfile(id: id, bundleID: id, appURL: url, appName: name, profileName: nil,
                                             profileDir: nil, detail: detail, engine: engine, addedByUser: added.contains(id)))
            }
        }

        func rank(_ b: BrowserProfile) -> Int { preferredOrder.firstIndex(of: b.bundleID) ?? preferredOrder.count }
        // Profiles keep the order the browser lists them in.
        return result.enumerated().sorted { a, b in
            if rank(a.element) != rank(b.element) { return rank(a.element) < rank(b.element) }
            if a.element.appName != b.element.appName { return a.element.appName < b.element.appName }
            return a.offset < b.offset
        }.map(\.element)
    }

    /// A browser profile as read from the browser's own files.
    struct FoundProfile {
        /// Chromium's profile folder ("Profile 1"), or the Firefox profile name.
        let dir: String
        let name: String
        /// The account email, or the profile folder.
        let detail: String
    }

    static func chromiumProfiles(folder: String) -> [FoundProfile] {
        let file = supportDir.appendingPathComponent(folder).appendingPathComponent("Local State")
        guard let data = try? Data(contentsOf: file),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let profile = json["profile"] as? [String: Any],
              let cache = profile["info_cache"] as? [String: [String: Any]] else { return [] }
        var dirs = (profile["profiles_order"] as? [String])?.filter { cache[$0] != nil } ?? []
        let rest = cache.keys.filter { !dirs.contains($0) }.sorted { a, b in
            if a == "Default" { return true }
            if b == "Default" { return false }
            return a.localizedStandardCompare(b) == .orderedAscending
        }
        dirs += rest
        return dirs.compactMap { dir in
            guard let info = cache[dir] else { return nil }
            if (info["is_ephemeral"] as? Bool) == true { return nil }
            let name = (info["name"] as? String) ?? dir
            let detail = (info["user_name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? dir
            return FoundProfile(dir: dir, name: name, detail: detail)
        }
    }

    static func firefoxProfiles() -> [FoundProfile] {
        let file = supportDir.appendingPathComponent("Firefox/profiles.ini")
        guard let text = try? String(contentsOf: file, encoding: .utf8) else { return [] }
        var result: [FoundProfile] = []
        var inProfile = false
        var name: String?
        var path: String?
        func flush() {
            if inProfile, let n = name { result.append(FoundProfile(dir: n, name: n, detail: path ?? "")) }
            name = nil; path = nil
        }
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("[") {
                flush()
                inProfile = line.hasPrefix("[Profile")
            } else if inProfile, let eq = line.firstIndex(of: "=") {
                let key = String(line[..<eq]), value = String(line[line.index(after: eq)...])
                if key == "Name" { name = value }
                if key == "Path" { path = (value as NSString).lastPathComponent }
            }
        }
        flush()
        return result
    }
}

enum Opener {
    static func open(_ url: URL, in browser: BrowserProfile, privately: Bool = false, newWindow: Bool = false) {
        if privately && browser.engine == .arc {
            openArcIncognito(url, browser: browser)
            return
        }
        var args: [String] = []
        switch browser.engine {
        case .chromium:
            if let dir = browser.profileDir { args.append("--profile-directory=\(dir)") }
            if privately { args.append("--incognito") } else if newWindow { args.append("--new-window") }
        case .firefox:
            if let p = browser.profileDir { args += ["-P", p] }
            args.append(privately ? "-private-window" : (newWindow ? "-new-window" : "-new-tab"))
        case .safari, .arc, .other:
            break
        }

        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        if args.isEmpty {
            NSWorkspace.shared.open([url], withApplicationAt: browser.appURL, configuration: config)
        } else {
            // Like `open -n --args`: the new process passes the link and profile to the running browser.
            config.createsNewApplicationInstance = true
            config.arguments = args + [url.absoluteString]
            NSWorkspace.shared.openApplication(at: browser.appURL, configuration: config)
        }
    }

    private static let scriptQueue = DispatchQueue(label: "app.linkdirector.applescript")

    /// Arc: a new incognito window with the link. The first time, macOS asks to let Link Director control Arc.
    private static func openArcIncognito(_ url: URL, browser: BrowserProfile) {
        let link = url.absoluteString.replacingOccurrences(of: "\\", with: "%5C").replacingOccurrences(of: "\"", with: "%22")
        let source = """
        tell application id "\(browser.bundleID)"
            make new window with properties {incognito:true}
            tell front window to make new tab with properties {URL:"\(link)"}
            activate
        end tell
        """
        scriptQueue.async {
            var error: NSDictionary?
            NSAppleScript(source: source)?.executeAndReturnError(&error)
            guard let error else { return }
            let code = error[NSAppleScript.errorNumber] as? Int ?? 0
            DispatchQueue.main.async {
                // Still open the link, just not privately.
                open(url, in: browser)
                let denied = code == -1743
                Notice.shared.show(title: denied ? "Arc opened it in a normal window" : "Couldn’t open an Arc incognito window",
                                   subtitle: denied ? "Allow Link Director to control Arc in Privacy & Security → Automation"
                                                    : (error[NSAppleScript.errorMessage] as? String ?? "Arc didn’t respond"),
                                   icon: browser.icon, action: denied ? "Open Settings" : nil) {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")!)
                }
            }
        }
    }

    static func open(_ url: URL, withAppAt appURL: URL) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: config)
    }
}

enum DefaultBrowser {
    /// Any web link: asking macOS which apps open it finds the browsers.
    static let probeURL = URL(string: "https://example.com")!

    private static var defaultID: String? {
        NSWorkspace.shared.urlForApplication(toOpen: probeURL).flatMap { Bundle(url: $0)?.bundleIdentifier }
    }

    static var isDefault: Bool { defaultID != nil && defaultID == Bundle.main.bundleIdentifier }

    /// The current default browser's bundle ID, unless it is Link Director.
    static var current: String? {
        guard let id = defaultID, id != Bundle.main.bundleIdentifier else { return nil }
        return id
    }

    /// macOS shows its own prompt asking the user to confirm.
    static func make(_ done: @escaping () -> Void) {
        if let prev = current { Store.shared.prefs.previousDefault = prev }
        set(Bundle.main.bundleURL, done)
    }

    /// The browser that was default before Link Director, or Safari.
    static var previous: (name: String, url: URL)? {
        for id in [Store.shared.prefs.previousDefault, "com.apple.Safari"].compactMap({ $0 }) {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
                return (url.appDisplayName, url)
            }
        }
        return nil
    }

    static func giveBack(_ done: @escaping () -> Void) {
        guard let prev = previous else { return }
        set(prev.url, done)
    }

    private static func set(_ app: URL, _ done: @escaping () -> Void) {
        NSWorkspace.shared.setDefaultApplication(at: app, toOpenURLsWithScheme: "http") { _ in
            NSWorkspace.shared.setDefaultApplication(at: app, toOpenURLsWithScheme: "https") { _ in
                DispatchQueue.main.async { done() }
            }
        }
    }
}
