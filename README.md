# Link Director

A macOS menu bar app that becomes your default browser and asks where each link should open:
an app at key 0 (Figma, Zoom, Notion, Slack…), then every browser and profile at keys 1 to 9.

<p align="center">
  <img src="docs/screenshots/picker.png" width="420" alt="The picker: a Figma link from Slack, with the Figma app as option 0 and four browsers below">
  <img src="docs/screenshots/menu.png" width="320" alt="The menu bar menu: recent links, reopen in another browser, pause the picker">
</p>

## Install

Download the `.dmg` from the [latest release](https://github.com/ItsMrAkhil/link-director/releases/latest),
open it and drag **Link Director** onto **Applications**. It isn't signed with an Apple Developer ID, so
the first time you open it macOS stops it: open **System Settings → Privacy & Security** and click
**Open Anyway**. Then make it your default browser from its menu bar menu.

Link Director checks GitHub for a newer release about once a day and tells you when there is one.
You can check yourself from its menu, or turn this off in Settings → General.

## Screenshots

**Apps:** links that open straight in Figma, Zoom, Notion, Slack and more.

<img src="docs/screenshots/apps.png" width="760" alt="Settings, Apps: which links open in which app">

**Browsers:** order, names and options for each browser and profile.

<img src="docs/screenshots/browsers.png" width="760" alt="Settings, Browsers: order, names and options for each browser">

## Build and run

```bash
./build.sh
open "build/Link Director.app"
```

`build.sh` compiles with Swift (Command Line Tools work; Xcode isn't required), packages
`build/Link Director.app`, signs it for this Mac, and registers it with macOS. To keep it,
drag the app into /Applications.

Then click the menu bar icon → **Make Link Director Your Default Browser…** and confirm the
macOS prompt. Links clicked in other apps now show the picker.

## Checks without clicking links

```bash
APP="build/Link Director.app/Contents/MacOS/LinkDirector"
"$APP" --list                                   # browsers, profiles, apps and their keys
"$APP" --route "https://zoom.us/j/123?pwd=abc"  # what would happen to a link
"$APP" --snapshot /tmp/ld-shots                 # PNGs of the picker and Settings, light and dark
```

## How a link is handled

1. Picker off or paused → opens in the fallback browser, with a notice.
2. A matching rule (Settings → Rules) → opens there, with a notice and a **Change** button.
3. An installed app set to **Open automatically** → opens in the app, with **Choose a browser**.
4. Otherwise → the picker. 0 = app, 1-9 = browsers, ↑↓ ↩, ⌥ = private window, esc, type to filter.

Settings are saved in `~/Library/Application Support/Link Director/settings.json`.

## Code map

| File | What it does |
|---|---|
| `App.swift` | Entry point, receives links (Apple event with sender app), menu bar menu, command-line checks |
| `Router.swift` | Rules → auto-open apps → picker |
| `Browsers.swift` | Finds browsers and Chromium/Firefox profiles, opens links in a profile, default-browser setting |
| `AppCatalog.swift` | The key-0 app list and how each turns a web link into an app link; tracking-parameter cleanup |
| `Picker.swift` | The floating picker window and its keyboard handling |
| `SharedUI.swift` | Key caps, the notice, shared views |
| `Settings.swift` | General, Browsers, Apps and Rules |
| `Store.swift` | Saved settings, browser list, recent links, appearance, open at login |

## Releasing

On GitHub: **Actions → Release → Run workflow**, and pick which part of the version goes up (patch by default).

1. It compares the code with the last release (the newest `v1.2.3` tag). Only `Sources`, `Resources`,
   `Package.swift` and `build.sh` count, so README or workflow edits alone don't make a release.
   If nothing changed, it stops there and says so.
2. Otherwise it runs the tests, builds the app and makes a **draft** release with a `.dmg` attached
   (`Tools/make-dmg.sh`: the app next to an Applications shortcut, to drag across)
   and the changes since the last release listed.
3. Open the draft, write the release notes and press **Publish release**. Publishing tags the commit,
   which becomes the "last release" for next time. Running the workflow again before publishing
   replaces the draft.

`Tools/release-check.sh` is the check, and runs the same on your Mac.

## Not done yet

- Opening files with an editor picker (the router and picker are built to take it later).
- Onboarding screens: first launch opens Settings → General with the default-browser banner instead.
- Safari profiles and Arc spaces: no public way to choose them.
- Firefox profiles open with `-P`; if that profile is already running elsewhere Firefox may refuse.
- Developer ID signing and notarisation, needed to give the app to other people.

## Licence

MIT: see [LICENSE](LICENSE). The picker's tick sound, `Resources/Sounds/tick.mp3`, is Mixkit's
"Cool interface click tone", used under the [Mixkit free licence](https://mixkit.co/license/#sfxFree), not MIT.
