import Foundation

/// An app that can open some web links itself. It shows as key 0 in the picker.
struct AppEntry: Identifiable {
    static func custom(_ c: CustomApp) -> AppEntry {
        AppEntry(id: "custom:\(c.id)", name: c.name, bundleIDs: [c.bundleID], opens: c.domains.joined(separator: ", "),
                 partialNote: nil, defaultMode: .ask, isCustom: true) { url in
            AppCatalog.host(url, in: c.domains.map(Rule.bare)) ? url : nil
        }
    }

    let id: String
    static let optionPrefix = "app:"
    /// The picker option and rule target for this app.
    var optionID: String { Self.optionPrefix + id }
    let name: String
    let bundleIDs: [String]
    let opens: String
    let partialNote: String?
    let defaultMode: AppMode
    var color: UInt32 = 0x6E6E73
    var isCustom = false
    /// Returns the URL to hand to the app, or nil when the app can't open this link.
    let transform: (URL) -> URL?

    init(id: String, name: String, bundleIDs: [String], opens: String, partialNote: String?, defaultMode: AppMode,
         color: UInt32 = 0x6E6E73, isCustom: Bool = false, transform: @escaping (URL) -> URL?) {
        self.id = id; self.name = name; self.bundleIDs = bundleIDs; self.opens = opens
        self.partialNote = partialNote; self.defaultMode = defaultMode; self.color = color
        self.isCustom = isCustom; self.transform = transform
    }
}

enum AppCatalog {
    static func host(_ url: URL, in domains: [String]) -> Bool {
        guard let h = url.host?.lowercased() else { return false }
        return domains.contains { h == $0 || h.hasSuffix("." + $0) }
    }

    static func pathParts(_ url: URL) -> [String] {
        url.path.split(separator: "/").map(String.init)
    }

    static func replacingScheme(_ url: URL, with scheme: String) -> URL? {
        var c = URLComponents(url: url, resolvingAgainstBaseURL: false)
        c?.scheme = scheme
        return c?.url
    }

    static let all: [AppEntry] = [
        AppEntry(id: "figma", name: "Figma", bundleIDs: ["com.figma.Desktop"],
                 opens: "figma.com/file, /design, /board, /proto", partialNote: nil, defaultMode: .ask, color: 0x3B3B44) { url in
            guard host(url, in: ["figma.com"]) else { return nil }
            let first = pathParts(url).first ?? ""
            guard ["file", "design", "board", "proto", "slides", "deck", "make"].contains(first) else { return nil }
            // The desktop app only takes figma:// links: figma://design/<key>/<name>?node-id=…
            guard let c = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
            var s = "figma://" + c.percentEncodedPath.drop(while: { $0 == "/" })
            if let q = c.percentEncodedQuery, !q.isEmpty { s += "?" + q }
            return URL(string: s)
        },
        AppEntry(id: "zoom", name: "Zoom", bundleIDs: ["us.zoom.xos"],
                 opens: "zoom.us/j, zoom.us/w", partialNote: nil, defaultMode: .auto, color: 0x2563C9) { url in
            guard host(url, in: ["zoom.us", "zoomgov.com"]) else { return nil }
            let parts = pathParts(url)
            guard let i = parts.firstIndex(where: { $0 == "j" || $0 == "w" }), i + 1 < parts.count else { return nil }
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            var c = URLComponents()
            c.scheme = "zoommtg"
            c.host = url.host
            c.path = "/join"
            var items = [URLQueryItem(name: "action", value: "join"), URLQueryItem(name: "confno", value: parts[i + 1])]
            if let pwd = query.first(where: { $0.name == "pwd" })?.value { items.append(URLQueryItem(name: "pwd", value: pwd)) }
            c.queryItems = items
            return c.url
        },
        AppEntry(id: "notion", name: "Notion", bundleIDs: ["notion.id"],
                 opens: "notion.so, notion.com", partialNote: nil, defaultMode: .ask, color: 0x2B2B2F) { url in
            guard host(url, in: ["notion.so", "notion.com"]), !pathParts(url).isEmpty else { return nil }
            return replacingScheme(url, with: "notion")
        },
        AppEntry(id: "slack", name: "Slack", bundleIDs: ["com.tinyspeck.slackmacgap"],
                 opens: "app.slack.com/client",
                 partialNote: "Partly supported: some links open in a browser",
                 defaultMode: .ask, color: 0x5B2D6E) { url in
            guard host(url, in: ["slack.com"]) else { return nil }
            let parts = pathParts(url)
            // app.slack.com/client/T0123/C0456 carries the workspace ID the app needs.
            if parts.count >= 3, parts[0] == "client" {
                var c = URLComponents()
                c.scheme = "slack"
                c.host = "channel"
                c.queryItems = [URLQueryItem(name: "team", value: parts[1]), URLQueryItem(name: "id", value: parts[2])]
                return c.url
            }
            return nil
        },
        AppEntry(id: "linear", name: "Linear", bundleIDs: ["com.linear"],
                 opens: "linear.app", partialNote: nil, defaultMode: .ask, color: 0x5E6AD2) { url in
            guard host(url, in: ["linear.app"]), !pathParts(url).isEmpty else { return nil }
            return URL(string: "linear://" + pathParts(url).joined(separator: "/"))
        },
        AppEntry(id: "spotify", name: "Spotify", bundleIDs: ["com.spotify.client"],
                 opens: "open.spotify.com", partialNote: nil, defaultMode: .ask, color: 0x1D8A4E) { url in
            guard host(url, in: ["open.spotify.com"]) else { return nil }
            let parts = pathParts(url).filter { !$0.hasPrefix("intl-") }
            guard parts.count >= 2 else { return nil }
            return URL(string: "spotify:\(parts[0]):\(parts[1])")
        },
        AppEntry(id: "teams", name: "Microsoft Teams", bundleIDs: ["com.microsoft.teams2", "com.microsoft.teams"],
                 opens: "teams.microsoft.com/l", partialNote: nil, defaultMode: .ask, color: 0x4B53BC) { url in
            guard host(url, in: ["teams.microsoft.com", "teams.live.com"]), pathParts(url).first == "l" else { return nil }
            return replacingScheme(url, with: "msteams")
        },
        AppEntry(id: "discord", name: "Discord", bundleIDs: ["com.hnc.Discord"],
                 opens: "discord.com/channels, discord.gg invites", partialNote: nil, defaultMode: .ask, color: 0x5865F2) { url in
            let parts = pathParts(url)
            if host(url, in: ["discord.gg"]), let code = parts.first { return URL(string: "discord://-/invite/\(code)") }
            guard host(url, in: ["discord.com", "discordapp.com"]), let first = parts.first else { return nil }
            if first == "invite", parts.count >= 2 { return URL(string: "discord://-/invite/\(parts[1])") }
            guard first == "channels" else { return nil }
            return URL(string: "discord://-/" + parts.joined(separator: "/"))
        },
        AppEntry(id: "telegram", name: "Telegram", bundleIDs: ["ru.keepcoder.Telegram", "org.telegram.desktop"],
                 opens: "t.me", partialNote: nil, defaultMode: .ask, color: 0x2AABEE) { url in
            guard host(url, in: ["t.me", "telegram.me"]) else { return nil }
            var parts = pathParts(url)
            if parts.first == "s" { parts.removeFirst() }            // t.me/s/<name> is the web preview of a channel
            guard let first = parts.first else { return nil }
            var c = URLComponents()
            c.scheme = "tg"
            if first == "joinchat", parts.count >= 2 {
                c.host = "join"; c.queryItems = [URLQueryItem(name: "invite", value: parts[1])]
            } else if first.hasPrefix("+") {
                c.host = "join"; c.queryItems = [URLQueryItem(name: "invite", value: String(first.dropFirst()))]
            } else {
                c.host = "resolve"
                c.queryItems = [URLQueryItem(name: "domain", value: first)]
                if parts.count >= 2, Int(parts[1]) != nil { c.queryItems?.append(URLQueryItem(name: "post", value: parts[1])) }
            }
            return c.url
        },
        AppEntry(id: "whatsapp", name: "WhatsApp", bundleIDs: ["net.whatsapp.WhatsApp", "desktop.WhatsApp"],
                 opens: "wa.me, chat.whatsapp.com", partialNote: nil, defaultMode: .ask, color: 0x1DA851) { url in
            let parts = pathParts(url)
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            var c = URLComponents()
            c.scheme = "whatsapp"
            if host(url, in: ["chat.whatsapp.com"]), let code = parts.first {
                c.host = "chat"; c.queryItems = [URLQueryItem(name: "code", value: code)]
            } else if host(url, in: ["wa.me"]), let phone = parts.first {
                c.host = "send"
                c.queryItems = [URLQueryItem(name: "phone", value: phone)] + query.filter { $0.name == "text" }
            } else if host(url, in: ["api.whatsapp.com"]), parts.first == "send" {
                c.host = "send"; c.queryItems = query.filter { $0.name == "phone" || $0.name == "text" }
            } else {
                return nil
            }
            return c.url
        },
        AppEntry(id: "music", name: "Apple Music", bundleIDs: ["com.apple.Music"],
                 opens: "music.apple.com", partialNote: nil, defaultMode: .ask, color: 0xFA2D48) { url in
            guard host(url, in: ["music.apple.com"]), !pathParts(url).isEmpty else { return nil }
            return replacingScheme(url, with: "music")
        },
        AppEntry(id: "podcasts", name: "Podcasts", bundleIDs: ["com.apple.podcasts"],
                 opens: "podcasts.apple.com", partialNote: nil, defaultMode: .ask, color: 0x9933CC) { url in
            guard host(url, in: ["podcasts.apple.com"]), !pathParts(url).isEmpty else { return nil }
            return replacingScheme(url, with: "podcasts")
        },
        AppEntry(id: "appstore", name: "App Store", bundleIDs: ["com.apple.AppStore"],
                 opens: "apps.apple.com app pages", partialNote: nil, defaultMode: .ask, color: 0x0D84FF) { url in
            guard host(url, in: ["apps.apple.com"]), pathParts(url).contains("app") else { return nil }
            return replacingScheme(url, with: "macappstore")
        },
        AppEntry(id: "maps", name: "Maps", bundleIDs: ["com.apple.Maps"],
                 opens: "maps.apple.com searches and directions", partialNote: nil, defaultMode: .ask, color: 0x34A853) { url in
            // Apple's map-link format: maps.apple.com/?q=… or ?daddr=… becomes maps://?q=…
            guard host(url, in: ["maps.apple.com"]), pathParts(url).isEmpty,
                  let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery, !q.isEmpty else { return nil }
            return URL(string: "maps://?" + q)
        },
    ]
}

/// Short links (bit.ly, t.co…) resolved before rules run, when that setting is on.
enum ShortLinks {
    static let hosts: Set<String> = [
        "bit.ly", "t.co", "tinyurl.com", "ow.ly", "buff.ly", "goo.gl", "lnkd.in", "rebrand.ly", "is.gd",
        "cutt.ly", "shorturl.at", "t.ly", "tiny.cc", "rb.gy", "dub.sh", "bit.do", "trib.al", "spoti.fi",
    ]

    static func isShort(_ url: URL) -> Bool { hosts.contains(url.siteKey) }

    /// Follows the redirects with a HEAD request; gives back the original link if that fails.
    static func expand(_ url: URL, done: @escaping (URL) -> Void) {
        var c = URLComponents(url: url, resolvingAgainstBaseURL: false)
        c?.scheme = "https"
        var req = URLRequest(url: c?.url ?? url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 3)
        req.httpMethod = "HEAD"
        URLSession.shared.dataTask(with: req) { _, response, _ in
            let final = response?.url
            let ok = final.map { ($0.scheme == "https" || $0.scheme == "http") && !isShort($0) } ?? false
            DispatchQueue.main.async { done(ok ? final! : url) }
        }.resume()
    }
}

enum URLCleaner {
    static let trackingNames: Set<String> = [
        "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "mc_cid", "mc_eid",
        "igshid", "_hsenc", "_hsmi", "mkt_tok", "yclid", "twclid", "li_fat_id",
    ]

    static func clean(_ url: URL) -> URL {
        guard var c = URLComponents(url: url, resolvingAgainstBaseURL: false), let items = c.queryItems, !items.isEmpty else { return url }
        let kept = items.filter { item in
            let n = item.name.lowercased()
            return !(n.hasPrefix("utm_") || trackingNames.contains(n))
        }
        guard kept.count != items.count else { return url }
        c.queryItems = kept.isEmpty ? nil : kept
        return c.url ?? url
    }
}
