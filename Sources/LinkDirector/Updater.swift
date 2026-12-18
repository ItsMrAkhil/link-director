import AppKit
import Combine
#if canImport(Sparkle)
import Sparkle
#endif

/// A published release on GitHub, as far as the update check needs it.
struct Release: Codable, Equatable {
    let version: String
    let url: URL
}

/// Keeps the GitHub download up to date with Sparkle: it checks about once a day, and when you
/// choose Install it downloads the update, checks its signature, replaces the app and relaunches it.
/// Sparkle's window only opens when you ask; a check that finds something just says so.
final class Updater: NSObject {
    static let shared = Updater()
    static let repo = "ItsMrAkhil/link-director"
    static let releasesPage = URL(string: "https://github.com/\(repo)/releases/latest")!

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    #if canImport(Sparkle)
    private var controller: SPUStandardUpdaterController?
    private var watch: AnyCancellable?
    #endif

    func start() {
        // The App Store updates its own copies.
        guard !Distribution.isAppStore else { return }
        #if canImport(Sparkle)
        let c = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: self, userDriverDelegate: self)
        c.updater.automaticallyChecksForUpdates = Store.shared.prefs.checkForUpdates
        c.startUpdater()
        controller = c
        // The "Check for updates" switch in Settings.
        watch = Store.shared.$prefs.map(\.checkForUpdates).removeDuplicates().dropFirst()
            .sink { c.updater.automaticallyChecksForUpdates = $0 }
        #endif
    }

    /// Check for Updates, or Install for an update already found: Sparkle's window takes it from there.
    /// With a check or install already under way, it brings that window forward.
    func check() {
        #if canImport(Sparkle)
        NSApp.activate(ignoringOtherApps: true)
        controller?.checkForUpdates(nil)
        #endif
    }

    /// Remembers what a check found, for the menu and Settings.
    private func found(_ version: String) {
        let store = Store.shared
        store.prefs.lastUpdateCheck = Date()
        let release = Release(version: version, url: Self.releasesPage)
        if store.prefs.latestRelease != release { store.prefs.latestRelease = release }
    }

    /// A check on its own found an update: say so once per version; the menu keeps showing it.
    private func remind(_ version: String) {
        let store = Store.shared
        guard store.prefs.notifiedVersion != version else { return }
        store.prefs.notifiedVersion = version
        Notice.shared.show(title: "Link Director \(version) is available", subtitle: "You have \(Self.currentVersion)",
                           icon: NSApp.applicationIconImage, action: "Install") { [weak self] in self?.check() }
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

#if canImport(Sparkle)
extension Updater: SPUUpdaterDelegate {
    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        DispatchQueue.main.async { self.found(item.displayVersionString) }
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater) {
        DispatchQueue.main.async { self.found(Self.currentVersion) }
    }
}

extension Updater: SPUStandardUserDriverDelegate {
    /// A menu bar app: Sparkle leaves checks it started on its own to us, instead of opening a window.
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        false
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        guard !handleShowingUpdate, !state.userInitiated else { return }
        let version = update.displayVersionString
        DispatchQueue.main.async { self.remind(version) }
    }
}
#endif
