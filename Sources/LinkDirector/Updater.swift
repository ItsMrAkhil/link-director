import AppKit

/// A published release on GitHub, as far as the update check needs it.
struct Release: Codable, Equatable {
    let version: String
    let url: URL
}

/// Asks GitHub for the latest published release: a little after launch, then about once a day,
/// and whenever you choose Check for Updates. Drafts aren't visible to it.
final class Updater {
    static let shared = Updater()
    static let repo = "ItsMrAkhil/link-director"
    static let releasesPage = URL(string: "https://github.com/\(repo)/releases/latest")!

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    private(set) var isChecking = false
    private var timer: Timer?

    func start() {
        // The App Store updates its own copies.
        guard !Distribution.isAppStore else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in self?.checkIfDue() }
        timer = Timer.scheduledTimer(withTimeInterval: 3 * 3600, repeats: true) { [weak self] _ in self?.checkIfDue() }
        timer?.tolerance = 600
    }

    private func checkIfDue() {
        let prefs = Store.shared.prefs
        guard prefs.checkForUpdates else { return }
        if let last = prefs.lastUpdateCheck, Date().timeIntervalSince(last) < 20 * 3600 { return }
        check(manual: false)
    }

    /// `manual`: from the menu or Settings, so it always says what it found.
    func check(manual: Bool) {
        guard !isChecking else { return }
        isChecking = true
        Store.shared.objectWillChange.send()
        Self.fetchLatest { [weak self] release in
            guard let self else { return }
            self.isChecking = false
            let store = Store.shared
            if let release {
                store.prefs.lastUpdateCheck = Date()
                if store.prefs.latestRelease != release { store.prefs.latestRelease = release }
            } else {
                store.objectWillChange.send()
            }
            self.announce(release, manual: manual)
        }
    }

    private func announce(_ release: Release?, manual: Bool) {
        let store = Store.shared
        let icon = NSApp.applicationIconImage
        guard let release else {
            if manual {
                Notice.shared.show(title: "Couldn’t check for updates", subtitle: "Check your connection and try again",
                                   icon: icon, action: nil, handler: nil)
            }
            return
        }
        guard Self.isNewer(release.version, than: Self.currentVersion) else {
            if manual {
                Notice.shared.show(title: "Link Director is up to date", subtitle: "Version \(Self.currentVersion)",
                                   icon: icon, action: nil, handler: nil)
            }
            return
        }
        // Without being asked, say so once per version; the menu keeps showing it after that.
        guard manual || store.prefs.notifiedVersion != release.version else { return }
        store.prefs.notifiedVersion = release.version
        Notice.shared.show(title: "Link Director \(release.version) is available", subtitle: "You have \(Self.currentVersion)",
                           icon: icon, action: "Download") { NSWorkspace.shared.open(release.url) }
    }

    // MARK: GitHub

    static func fetchLatest(_ done: @escaping (Release?) -> Void) {
        var request = URLRequest(url: URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!,
                                 cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("LinkDirector/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: request) { data, response, _ in
            let ok = (response as? HTTPURLResponse)?.statusCode == 200
            let release = ok ? data.flatMap(parse) : nil
            DispatchQueue.main.async { done(release) }
        }.resume()
    }

    /// The version and page of GitHub's "latest release" answer.
    static func parse(_ data: Data) -> Release? {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String,
              (json["draft"] as? Bool) != true, (json["prerelease"] as? Bool) != true else { return nil }
        let url = (json["html_url"] as? String).flatMap(URL.init(string:)) ?? releasesPage
        return Release(version: version(fromTag: tag), url: url)
    }

    static func version(fromTag tag: String) -> String {
        tag.hasPrefix("v") || tag.hasPrefix("V") ? String(tag.dropFirst()) : tag
    }

    /// Compares dotted version numbers: 0.10.0 is newer than 0.9.1.
    static func isNewer(_ a: String, than b: String) -> Bool {
        func parts(_ s: String) -> [Int] { version(fromTag: s).split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 } }
        let x = parts(a), y = parts(b)
        for i in 0..<max(x.count, y.count) {
            let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
            if p != q { return p > q }
        }
        return false
    }
}

extension Store {
    /// A newer release than this copy, from the last check.
    var availableUpdate: Release? {
        guard !Distribution.isAppStore, let r = prefs.latestRelease, Updater.isNewer(r.version, than: Updater.currentVersion) else { return nil }
        return r
    }
}
