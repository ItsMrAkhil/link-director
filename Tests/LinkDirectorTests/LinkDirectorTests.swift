import AppKit
import XCTest
@testable import LinkDirector

// Logic that needs no settings file and no installed apps. Store-backed routing is checked
// against the real app with `LinkDirector --route <url>`.

final class RuleTests: XCTestCase {
    private func url(_ s: String) -> URL { URL(string: s)! }

    func testSiteAndSubdomains() {
        let r = Rule(match: .domainEndsWith, pattern: "github.com", kind: .browser, targetID: "x")
        XCTAssertTrue(r.matches(url("https://github.com/a"), sourceBundleID: nil))
        XCTAssertTrue(r.matches(url("https://gist.github.com/a"), sourceBundleID: nil))
        XCTAssertFalse(r.matches(url("https://notgithub.com"), sourceBundleID: nil))
    }

    func testExactSite() {
        let r = Rule(match: .domainIs, pattern: "www.github.com", kind: .browser, targetID: "x")
        XCTAssertTrue(r.matches(url("https://github.com"), sourceBundleID: nil))
        XCTAssertTrue(r.matches(url("https://www.github.com"), sourceBundleID: nil))
        XCTAssertFalse(r.matches(url("https://gist.github.com"), sourceBundleID: nil))
    }

    func testStartsWith() {
        let r = Rule(match: .startsWith, pattern: "https://github.com/acme/", kind: .browser, targetID: "x")
        XCTAssertTrue(r.matches(url("https://github.com/acme/repo"), sourceBundleID: nil))
        XCTAssertTrue(r.matches(url("https://github.com/acme"), sourceBundleID: nil))
        XCTAssertFalse(r.matches(url("https://github.com/other"), sourceBundleID: nil))
    }

    func testSourceAppAndDisabled() {
        var r = Rule(match: .any, pattern: "", sourceBundleID: "com.tinyspeck.slackmacgap", kind: .ask, targetID: "")
        XCTAssertTrue(r.matches(url("https://a.com"), sourceBundleID: "com.tinyspeck.slackmacgap"))
        XCTAssertFalse(r.matches(url("https://a.com"), sourceBundleID: "com.apple.mail"))
        XCTAssertFalse(r.matches(url("https://a.com"), sourceBundleID: nil))
        r.enabled = false
        XCTAssertFalse(r.matches(url("https://a.com"), sourceBundleID: "com.tinyspeck.slackmacgap"))
    }

    func testOldRulesDecodeWithAMatchType() throws {
        let json = #"[{"pattern":"github.com","kind":"browser","targetID":"x"},{"pattern":"github.com/acme","kind":"ask","targetID":""}]"#
        let rules = try JSONDecoder().decode([Rule].self, from: Data(json.utf8))
        XCTAssertEqual(rules.map(\.match), [.domainEndsWith, .startsWith])
        XCTAssertTrue(rules.allSatisfy(\.enabled))
    }

    func testPrefsKeepOtherSettingsWhenOneIsUnreadable() throws {
        let json = #"{"sounds": false, "appearance": "sepia", "rules": []}"#
        let p = try JSONDecoder().decode(Prefs.self, from: Data(json.utf8))
        XCTAssertFalse(p.sounds)
        XCTAssertEqual(p.appearance, .system)
        XCTAssertTrue(p.askEnabled)
    }
}

final class URLTests: XCTestCase {
    func testSiteKeyAndShortDisplay() {
        let u = URL(string: "https://WWW.GitHub.com/acme/pull/218/")!
        XCTAssertEqual(u.siteKey, "github.com")
        XCTAssertEqual(u.shortDisplay, "github.com/acme/pull/218")
        let file = URL(fileURLWithPath: "/tmp/page.html")
        XCTAssertEqual(file.siteName, "page.html")
        XCTAssertEqual(file.shortDisplay, "page.html")
    }

    func testAppDisplayNameKeepsDotsInsideTheName() {
        XCTAssertEqual(URL(fileURLWithPath: "/Applications/Some.app Studio.app").appDisplayName, "Some.app Studio")
    }

    func testTrackingParametersAreRemoved() {
        let u = URL(string: "https://a.com/p?id=7&utm_source=x&fbclid=y")!
        XCTAssertEqual(URLCleaner.clean(u).absoluteString, "https://a.com/p?id=7")
        let only = URL(string: "https://a.com/p?utm_medium=x")!
        XCTAssertEqual(URLCleaner.clean(only).absoluteString, "https://a.com/p")
        let clean = URL(string: "https://a.com/p?q=1")!
        XCTAssertEqual(URLCleaner.clean(clean), clean)
    }

    func testShortLinks() {
        XCTAssertTrue(ShortLinks.isShort(URL(string: "https://bit.ly/abc")!))
        XCTAssertFalse(ShortLinks.isShort(URL(string: "https://github.com")!))
    }

    func testPartitioned() {
        let (even, odd) = [1, 2, 3, 4, 5].partitioned { $0 % 2 == 0 }
        XCTAssertEqual(even, [2, 4])
        XCTAssertEqual(odd, [1, 3, 5])
    }
}

final class AppCatalogTests: XCTestCase {
    private func open(_ app: String, _ link: String) -> String? {
        AppCatalog.all.first { $0.id == app }!.transform(URL(string: link)!)?.absoluteString
    }

    func testConversions() {
        XCTAssertEqual(open("figma", "https://www.figma.com/design/8x2Hq/Checkout?node-id=1-2"), "figma://design/8x2Hq/Checkout?node-id=1-2")
        XCTAssertNil(open("figma", "https://www.figma.com/pricing"))
        XCTAssertEqual(open("zoom", "https://acme.zoom.us/j/84213377?pwd=abc"),
                       "zoommtg://acme.zoom.us/join?action=join&confno=84213377&pwd=abc")
        XCTAssertEqual(open("spotify", "https://open.spotify.com/intl-de/track/123"), "spotify:track:123")
        XCTAssertEqual(open("telegram", "https://t.me/s/durov/42"), "tg://resolve?domain=durov&post=42")
        XCTAssertEqual(open("telegram", "https://t.me/+AbC"), "tg://join?invite=AbC")
        XCTAssertEqual(open("whatsapp", "https://wa.me/15551234567?text=hi"), "whatsapp://send?phone=15551234567&text=hi")
        XCTAssertEqual(open("discord", "https://discord.gg/xyz"), "discord://-/invite/xyz")
        XCTAssertEqual(open("maps", "https://maps.apple.com/?q=cafe"), "maps://?q=cafe")
        XCTAssertNil(open("maps", "https://maps.apple.com/place/1"))
        XCTAssertNil(open("appstore", "https://apps.apple.com/us/story/1"))
    }

    func testCustomApp() {
        let app = AppEntry.custom(CustomApp(name: "Miro", bundleID: "com.miro", domains: ["https://www.miro.com"]))
        XCTAssertNotNil(app.transform(URL(string: "https://eu.miro.com/board/1")!))
        XCTAssertNil(app.transform(URL(string: "https://example.com")!))
        XCTAssertTrue(app.optionID.hasPrefix("app:custom:"))
    }
}

final class BadgeTests: XCTestCase {
    private func row(_ bundle: String, _ dir: String?) -> BrowserProfile {
        BrowserProfile(id: dir.map { "\(bundle)#\($0)" } ?? bundle, bundleID: bundle,
                       appURL: URL(fileURLWithPath: "/Applications/\(bundle).app"), appName: bundle,
                       profileName: dir, profileDir: dir, detail: "", engine: .chromium)
    }

    func testOnlyBrowsersWithSeveralProfilesNeedBadges() {
        let work = row("chrome", "Work"), home = row("chrome", "Home"), brave = row("brave", "Personal")
        let list = [work, home, brave, row("safari", nil)]
        XCTAssertTrue(Store.hasOtherProfiles(work, in: list))
        XCTAssertTrue(Store.hasOtherProfiles(home, in: list))
        XCTAssertFalse(Store.hasOtherProfiles(brave, in: list))
    }
}

final class PickerModelTests: XCTestCase {
    private func option(_ id: String, app: Bool = false) -> PickerOption {
        let b = BrowserProfile(id: id, bundleID: id, appURL: URL(fileURLWithPath: "/Applications/\(id).app"), appName: id,
                               profileName: nil, profileDir: nil, detail: "", engine: .other)
        return PickerOption(id: id, target: .browser(b), title: id, subtitle: "", icon: NSImage(), badge: nil,
                            isApp: app, canBePrivate: false)
    }

    private func model(_ options: [PickerOption]) -> PickerModel {
        PickerModel(url: URL(string: "https://a.com")!, source: nil, showSource: false, options: options)
    }

    func testAppIsZeroAndBrowsersCountFromOne() {
        let m = model([option("Slack", app: true), option("Chrome"), option("Safari")])
        XCTAssertEqual(m.rows.map(\.key), ["0", "1", "2"])
        XCTAssertEqual(m.keyRange, "0-2")
    }

    func testLastUsedBeatsTheApp() {
        let m = model([option("Figma", app: true), option("Chrome"), option("Safari")])
        m.selectStart(preselect: nil, remembered: "Chrome")
        XCTAssertEqual(m.selection, 1)
    }

    func testStartsOnTheAppWhenNothingWasUsed() {
        let m = model([option("Figma", app: true), option("Chrome")])
        m.selection = 1
        m.selectStart(preselect: nil, remembered: nil)
        XCTAssertEqual(m.selection, 0)
        m.selectStart(preselect: nil, remembered: "Gone")
        XCTAssertEqual(m.selection, 0)
    }

    func testRuleChoiceBeatsTheApp() {
        let m = model([option("Figma", app: true), option("Chrome"), option("Safari")])
        m.selectStart(preselect: "Safari", remembered: "Chrome")
        XCTAssertEqual(m.selection, 2)
    }

    func testWithoutAnAppStartsOnLastUsed() {
        let m = model([option("Chrome"), option("Safari")])
        m.selectStart(preselect: nil, remembered: "Safari")
        XCTAssertEqual(m.selection, 1)
        m.selectStart(preselect: nil, remembered: "Gone")
        XCTAssertEqual(m.selection, 0)
    }

    func testFilterRenumbersAndResetsSelection() {
        let m = model([option("Chrome"), option("Safari"), option("Firefox")])
        m.selection = 2
        m.query = "fire"
        XCTAssertEqual(m.rows.map(\.option.id), ["Firefox"])
        XCTAssertEqual(m.rows.first?.key, "1")
        XCTAssertEqual(m.selection, 0)
    }

    func testDeleteBackward() {
        let m = model([option("Chrome")])
        m.query = "brave beta"
        m.deleteBackward(.character)
        XCTAssertEqual(m.query, "brave bet")
        m.deleteBackward(.word)
        XCTAssertEqual(m.query, "brave ")
        m.deleteBackward(.word)
        XCTAssertEqual(m.query, "")
        m.query = "abc"
        m.deleteBackward(.all)
        XCTAssertEqual(m.query, "")
    }
}

final class BrowserListTests: XCTestCase {
    private func profile(_ dir: String, _ detail: String) -> BrowserFinder.FoundProfile {
        BrowserFinder.FoundProfile(dir: dir, name: dir, detail: detail)
    }

    func testUnusedDefaultProfileIsOffByDefault() {
        XCTAssertTrue(BrowserFinder.isSpareDefault(profile("Default", "Not signed in")))
        XCTAssertTrue(BrowserFinder.isSpareDefault(profile("default", "cp1jv0o7.default")))
    }

    func testSignedInDefaultProfileStaysOn() {
        XCTAssertFalse(BrowserFinder.isSpareDefault(profile("Default", "someone@example.com")))
        XCTAssertFalse(BrowserFinder.isSpareDefault(profile("Profile 1", "Not signed in")))
        XCTAssertFalse(BrowserFinder.isSpareDefault(profile("default-default", "vxivpsga.default-default")))
    }

    private func entries(_ id: String, _ engine: BrowserEngine, _ profiles: [BrowserFinder.FoundProfile]) -> [BrowserProfile] {
        BrowserFinder.entries(id: id, url: URL(fileURLWithPath: "/Applications/X.app"), name: "X", engine: engine,
                              profiles: profiles, addedByUser: false)
    }

    func testHiddenBrowserStaysHiddenWhenItsProfileIsListed() {
        var prefs = Prefs()
        prefs.order = ["com.google.Chrome#Profile 1", "com.brave.Browser"]
        prefs.hidden = ["com.brave.Browser"]
        prefs.newWindow = ["com.brave.Browser"]
        let list = entries("com.brave.Browser", .chromium, [profile("Default", "Not signed in")])
            + entries("com.google.Chrome", .chromium, [profile("Profile 1", "a@example.com"), profile("Profile 2", "b@example.com")])
        XCTAssertTrue(prefs.carryOverToProfiles(of: list))
        XCTAssertTrue(prefs.hidden.contains("com.brave.Browser#Default"))
        XCTAssertTrue(prefs.newWindow.contains("com.brave.Browser#Default"))
        // Chrome's profiles were already known, so nothing of Chrome's moves; and it happens once.
        XCTAssertFalse(prefs.hidden.contains { $0.hasPrefix("com.google.Chrome") })
        XCTAssertFalse(prefs.carryOverToProfiles(of: list))
    }

    func testSupportBannerBreakLastsUntilItsDate() {
        var prefs = Prefs()
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        XCTAssertFalse(prefs.supportOnBreak(at: now))
        prefs.supportHiddenUntil = now.addingTimeInterval(Prefs.supportBreak)
        XCTAssertTrue(prefs.supportOnBreak(at: now.addingTimeInterval(29 * 24 * 60 * 60)))
        XCTAssertFalse(prefs.supportOnBreak(at: now.addingTimeInterval(Prefs.supportBreak)))
        // Survives a save and load.
        let back = try! JSONDecoder().decode(Prefs.self, from: JSONEncoder().encode(prefs))
        XCTAssertEqual(back.supportHiddenUntil, prefs.supportHiddenUntil)
    }

    func testChromeListsEachProfile() {
        let list = entries("com.google.Chrome", .chromium, [profile("Profile 1", "a@example.com"), profile("Profile 2", "b@example.com")])
        XCTAssertEqual(list.map(\.id), ["com.google.Chrome#Profile 1", "com.google.Chrome#Profile 2"])
        XCTAssertFalse(list.contains { $0.offByDefault })
    }

    func testChromeWithOneProfileListsIt() {
        let list = entries("com.google.Chrome", .chromium, [profile("Default", "a@example.com")])
        XCTAssertEqual(list.map(\.id), ["com.google.Chrome#Default"])
        XCTAssertEqual(list[0].detail, "a@example.com")
        XCTAssertFalse(list[0].offByDefault)
    }

    func testOnlyProfileStaysOnEvenWhenNotSignedIn() {
        // Chromium makes a "Default" profile on first launch; when it's the only one, it's the one to use.
        let list = entries("com.brave.Browser", .chromium, [profile("Default", "Not signed in")])
        XCTAssertEqual(list.map(\.id), ["com.brave.Browser#Default"])
        XCTAssertFalse(list[0].offByDefault)
    }

    func testChromiumWithUnreadableProfilesIsTheApp() {
        let list = entries("com.google.Chrome", .chromium, [])
        XCTAssertEqual(list.map(\.id), ["com.google.Chrome"])
        XCTAssertNil(list[0].profileDir)
    }

    func testSafariIsJustTheApp() {
        let list = entries("com.apple.Safari", .safari, [])
        XCTAssertEqual(list.map(\.id), ["com.apple.Safari"])
        XCTAssertFalse(list[0].offByDefault)
    }

    func testFirefoxWithOneProfileIsTheApp() {
        let list = entries("org.mozilla.firefox", .firefox, [profile("default-release", "x.default-release")])
        XCTAssertEqual(list.map(\.id), ["org.mozilla.firefox"])
    }

    func testFirefoxWithProfilesListsOnlyTheProfiles() {
        let list = entries("org.mozilla.firefox", .firefox, [profile("default-release", "x.default-release"), profile("work", "y.work")])
        XCTAssertEqual(list.map(\.id), ["org.mozilla.firefox#default-release", "org.mozilla.firefox#work"])
    }

    func testNightlyAndTestingBuildsAreOffByDefault() {
        for id in ["org.mozilla.nightly", "com.google.chrome.for.testing", "org.chromium.Chromium"] {
            XCTAssertTrue(BrowserFinder.offByDefault.contains(id), id)
        }
        XCTAssertFalse(BrowserFinder.offByDefault.contains("com.google.Chrome"))
    }
}

/// Plays the running browser: listens where Chromium does and checks what Link Director sends.
final class ChromiumHandoffTests: XCTestCase {
    func testSendsTheLinkAndProfileAndWaitsForACK() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ld-\(UUID().uuidString.prefix(8))")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let path = dir.appendingPathComponent("SingletonSocket").path

        let server = socket(AF_UNIX, SOCK_STREAM, 0)
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: Array(path.utf8) + [0]) }
        let bound = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.bind(server, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        XCTAssertEqual(bound, 0)
        listen(server, 1)
        defer { close(server) }

        var received = Data()
        let done = expectation(description: "browser got the message")
        DispatchQueue.global().async {
            let client = accept(server, nil, nil)
            var buf = [UInt8](repeating: 0, count: 4096)
            while true {
                let n = read(client, &buf, buf.count)
                if n <= 0 { break }
                received.append(contentsOf: buf[0..<n])
            }
            _ = "ACK".withCString { write(client, $0, 3) }
            close(client)
            done.fulfill()
        }

        let argv = ["/Applications/Chrome.app/Contents/MacOS/Chrome", "--profile-directory=Profile 1", "https://a.com/x"]
        XCTAssertTrue(ChromiumHandoff.send(argv, dataDir: dir))
        wait(for: [done], timeout: 5)
        let parts = received.split(separator: 0, omittingEmptySubsequences: false).map { String(decoding: $0, as: UTF8.self) }
        XCTAssertEqual(parts.first, "START")
        XCTAssertEqual(Array(parts.dropFirst(2)), argv)
    }

    func testFailsWhenNoBrowserIsListening() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("ld-none-\(UUID().uuidString.prefix(8))")
        XCTAssertFalse(ChromiumHandoff.send(["x", "https://a.com"], dataDir: dir))
    }
}

final class UpdaterTests: XCTestCase {
    func testComparesVersionsByNumber() {
        XCTAssertTrue(Updater.isNewer("0.2.0", than: "0.1.0"))
        XCTAssertTrue(Updater.isNewer("v0.10.0", than: "0.9.1"))
        XCTAssertTrue(Updater.isNewer("1.0", than: "0.9.9"))
        XCTAssertFalse(Updater.isNewer("0.1.0", than: "0.1.0"))
        XCTAssertFalse(Updater.isNewer("0.1", than: "0.1.0"))
        XCTAssertFalse(Updater.isNewer("0.1.0", than: "0.2.0"))
    }

    func testReadsGitHubsLatestRelease() {
        let json = #"{"tag_name":"v0.2.0","html_url":"https://github.com/ItsMrAkhil/link-director/releases/tag/v0.2.0","draft":false,"prerelease":false}"#
        let r = Updater.parse(Data(json.utf8))
        XCTAssertEqual(r?.version, "0.2.0")
        XCTAssertEqual(r?.url.absoluteString, "https://github.com/ItsMrAkhil/link-director/releases/tag/v0.2.0")
    }

    func testIgnoresPrereleasesAndJunk() {
        XCTAssertNil(Updater.parse(Data(#"{"tag_name":"v0.3.0","prerelease":true}"#.utf8)))
        XCTAssertNil(Updater.parse(Data(#"{"message":"Not Found"}"#.utf8)))
    }
}
