import AppKit

/// Which build this is. The Mac App Store build (`swift build -Xswiftc -DAPPSTORE`, see
/// Tools/build-appstore.sh) runs in Apple's sandbox, so a few things work differently there:
/// the App Store handles updates, macOS doesn't let a sandboxed app make itself the default
/// browser, and a running Chrome can't be reached directly.
enum Distribution {
    #if APPSTORE
    static let isAppStore = true
    #else
    static let isAppStore = false
    #endif

    /// Where people can support the project. Left out of the App Store build entirely, since
    /// Apple allows tips there only through its own in-app purchase.
    #if APPSTORE
    static let supportURL: URL? = nil
    #else
    static let supportURL = URL(string: "https://buymeacoffee.com/itsmrakhil")
    #endif

    /// Buy Me a Coffee's cup, from its own button logo, with a light outline for dark mode.
    static func supportIcon(dark: Bool) -> NSImage? {
        Bundle.main.url(forResource: dark ? "coffee-dark" : "coffee", withExtension: "png", subdirectory: "Support")
            .flatMap(NSImage.init(contentsOf:))
    }

    /// System Settings › Desktop & Dock, where "Default web browser" is.
    static let defaultBrowserSettings = URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension")!
}
