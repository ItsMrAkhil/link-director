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
        XCTAssertEqual(m.keyRange, "0–2")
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
