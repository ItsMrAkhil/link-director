import AppKit

/// Decides where each link goes: rules first, then apps set to open automatically, then the picker.
final class Router {
    static let shared = Router()
    private var store: Store { Store.shared }

    enum Decision {
        case fallback(BrowserProfile, reason: String)
        case rule(Rule, Target)
        case autoApp(AppEntry, Target)
        /// `rule` is the "Show the picker" rule that sent it here, if any.
        case picker(rule: Rule?, preselect: String?)
    }

    /// The link as it will be opened: without tracking parameters, when that setting is on.
    func prepare(_ raw: URL) -> URL { store.prefs.stripTracking ? URLCleaner.clean(raw) : raw }

    func decide(_ url: URL, source: LinkSource?) -> Decision {
        if !store.pickerActive, let fb = store.fallback {
            return .fallback(fb, reason: store.isPaused ? "Picker paused until \(store.pausedUntilText)" : "The picker is off")
        }
        if let rule = store.prefs.rules.first(where: { $0.matches(url, sourceBundleID: source?.bundleID) }) {
            if rule.kind == .ask { return .picker(rule: rule, preselect: rule.targetID.isEmpty ? nil : rule.targetID) }
            // A rule whose browser or app is gone is skipped.
            if let t = store.target(for: rule, url: url) { return .rule(rule, t) }
        }
        if let m = store.appTarget(for: url), store.mode(for: m.entry) == .auto {
            return .autoApp(m.entry, m.target)
        }
        return .picker(rule: nil, preselect: nil)
    }

    func handle(_ raw: URL, source: LinkSource?) {
        if store.prefs.expandShortLinks, ShortLinks.isShort(raw) {
            ShortLinks.expand(raw) { [weak self] full in self?.route(full, source: source) }
        } else {
            route(raw, source: source)
        }
    }

    private func route(_ raw: URL, source: LinkSource?) {
        let url = prepare(raw)
        switch decide(url, source: source) {
        case .fallback(let b, let reason):
            openWithNotice(url, .browser(b), source: source, subtitle: reason, action: "Choose…")
        case .rule(let rule, let t):
            openWithNotice(url, t, source: source, subtitle: "Your rule for \(rule.pattern)", action: "Change")
        case .autoApp(_, let t):
            openWithNotice(url, t, source: source, subtitle: url.shortDisplay, action: "Choose a browser", includeApp: false)
        case .picker(_, let preselect):
            PickerWindow.shared.show(url: url, source: source, includeApp: true, preselect: preselect)
        }
    }

    /// Opens without asking, then shows the notice, whose button brings up the picker for the same link.
    private func openWithNotice(_ url: URL, _ target: Target, source: LinkSource?, subtitle: String, action: String,
                                includeApp: Bool = true) {
        open(url, target, source: source)
        Notice.shared.show(title: "Opened in \(target.title)", subtitle: subtitle, icon: target.icon, action: action) {
            PickerWindow.shared.show(url: url, source: source, includeApp: includeApp)
        }
    }

    func open(_ url: URL, _ target: Target, privately: Bool = false, source: LinkSource? = nil) {
        switch target {
        case .browser(let b): Opener.open(url, in: b, privately: privately, newWindow: store.opensNewWindow(b))
        case .app(_, let appURL, let openURL): Opener.open(openURL, withAppAt: appURL)
        }
        store.addRecent(url, openedIn: target.title + (privately ? " (private)" : ""), targetID: target.optionID, source: source?.name)
    }

    /// "Always open <site> with my choice".
    func remember(_ url: URL, _ target: Target) {
        let host = url.siteKey
        guard !host.isEmpty else { return }
        let rule: Rule
        switch target {
        case .browser(let b): rule = Rule(match: .domainIs, pattern: host, kind: .browser, targetID: b.id)
        case .app(let a, _, _): rule = Rule(match: .domainIs, pattern: host, kind: .app, targetID: a.id)
        }
        store.prefs.rules.removeAll { $0.match == .domainIs && $0.pattern == host && $0.sourceBundleID == nil }
        store.prefs.rules.append(rule)
    }

    /// Where a link would go, for "Test a link" and the command line: a lead-in and the result,
    /// such as "Matches rule 2 → " and "Chrome — Work".
    func explain(_ raw: URL, source: LinkSource? = nil) -> (lead: String, result: String) {
        let url = prepare(raw)
        switch decide(url, source: source) {
        case .fallback(let b, let reason):
            return ("\(reason) → ", store.name(for: b))
        case .rule(let r, _):
            return ("Matches \(ruleName(r)) → ", store.targetName(for: r))
        case .autoApp(let a, _):
            return ("No rule → ", "\(a.name) app, automatically")
        case .picker(let r?, _):
            return ("Matches \(ruleName(r)) → ", store.targetName(for: r))
        case .picker(nil, _):
            if let m = store.appTarget(for: url), store.mode(for: m.entry) == .ask {
                return ("No rule → ", "Picker, with \(m.entry.name) as 0")
            }
            return ("No rule matches → ", "Show the picker")
        }
    }

    private func ruleName(_ r: Rule) -> String {
        store.prefs.rules.firstIndex { $0.id == r.id }.map { "rule \($0 + 1)" } ?? "your rule for \(r.pattern)"
    }
}
