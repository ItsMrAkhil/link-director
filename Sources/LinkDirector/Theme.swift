import AppKit
import SwiftUI

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    /// One colour for light mode and one for dark, resolved when drawn.
    static func pair(_ light: UInt32, _ dark: UInt32, alpha: CGFloat = 1, darkAlpha: CGFloat? = nil) -> NSColor {
        NSColor(name: nil) { look in
            look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(hex: dark, alpha: darkAlpha ?? alpha) : NSColor(hex: light, alpha: alpha)
        }
    }
}

/// The Settings colours from the design, with darker equivalents for dark mode.
enum T {
    private static func c(_ l: UInt32, _ d: UInt32, _ a: CGFloat = 1, _ da: CGFloat? = nil) -> Color {
        Color(nsColor: .pair(l, d, alpha: a, darkAlpha: da))
    }

    static let window = c(0xFFFFFF, 0x1E1E21)
    static let topBar = c(0xF3F3F5, 0x29292D)
    static let topBorder = c(0xE2E2E6, 0x38383D)
    static let text = c(0x1D1D1F, 0xF2F2F5)
    static let secondary = c(0x5F5F65, 0xA0A0A8)
    static let label = c(0x3A3A3F, 0xC9C9CF)
    static let tabText = c(0x4A4A50, 0xB4B4BC)
    static let muted = c(0x6E6E73, 0x85858C)
    static let headerBg = c(0xF6F6F8, 0x26262A)
    static let headerText = c(0x4A4A50, 0xB4B4BC)
    static let box = c(0xE4E4E8, 0x38383D)
    static let divider = c(0xEFEFF2, 0x2F2F33)
    static let paneDivider = c(0xE8E8EC, 0x34343A)
    static let detail = c(0xFBFBFC, 0x232327)
    static let accent = c(0x0A63D1, 0x2F7BEA)
    static let link = c(0x0A5BC4, 0x5EA2FF)
    static let linkBg = c(0xE4EEFB, 0x5090FF, 1, 0.18)
    /// Floating panels (the notice): solid, so text stays readable over any window.
    static let panel = c(0xF8F8FA, 0x2C2D32, 0.98, 0.98)
    static let panelEdge = c(0x000000, 0xFFFFFF, 0.14, 0.14)
    static let segBg = c(0xE9E9ED, 0x323237)
    static let segOn = c(0xFFFFFF, 0x5A5A62)
    static let control = c(0xFFFFFF, 0x2E2E33)
    static let controlBorder = c(0x000000, 0xFFFFFF, 0.25, 0.16)
    static let switchOff = c(0xD3D3D8, 0x46464C)
    static let codeBg = c(0xF1F1F4, 0x313136)
    static let keyBg = c(0xFFFFFF, 0x3A3A40)
    static let info = c(0xEEF3FA, 0x1B2738)
    static let infoText = c(0x23405F, 0xA9C3E4)
    static let rowSelected = c(0xEEF3FA, 0x1B2738)
    static let installed = c(0x1F7A4D, 0x4CC38A)
    static let warn = c(0x8A5A00, 0xE2B252)
    static let okBg = c(0xE3F1E9, 0x153222)
    static let okText = c(0x165C3A, 0x8ED8AD)
    static let okIcon = c(0x1F7A4D, 0x2E9E63)
    static let warnBg = c(0xFBF1DC, 0x33290F)
    static let warnText = c(0x6B4A00, 0xEFCB7B)
    static let warnIcon = c(0xC98A00, 0xD9A02A)
    /// Drag handles and other quiet marks.
    static let grip = c(0xA0A0A8, 0xA0A0A8)
    /// Private windows: the ⌥ key hint and the "Private" tag in the picker.
    static let privateMode = c(0x6B4FC9, 0x6B4FC9)
}

/// The pointing-hand cursor over something clickable. Off while the control is disabled.
struct PointerCursor: ViewModifier {
    var on = true
    /// The I-beam, for places you type into, instead of the pointing hand.
    var text = false
    @Environment(\.isEnabled) private var isEnabled
    @State private var pushed = false

    func body(content: Content) -> some View {
        let active = on && isEnabled
        if #available(macOS 15.0, *) {
            content.pointerStyle(active ? (text ? .horizontalText : .link) : nil)
        } else {
            content
                .onHover { inside in set(inside && active) }
                .onChange(of: active) { if !$0 { set(false) } }
                .onDisappear { set(false) }
        }
    }

    /// Before macOS 15 the cursor is a stack: push once on the way in, pop once on the way out.
    private func set(_ hand: Bool) {
        if hand, !pushed { (text ? NSCursor.iBeam : NSCursor.pointingHand).push(); pushed = true }
        if !hand, pushed { NSCursor.pop(); pushed = false }
    }
}

extension View {
    func pointerCursor(_ on: Bool = true) -> some View { modifier(PointerCursor(on: on)) }
    /// The text cursor over a field the app draws itself.
    func textCursor() -> some View { modifier(PointerCursor(text: true)) }
}

/// The space between a Settings page's edges and its content, the same on every tab. In a page
/// split into two panes, each pane keeps it on all four sides.
enum PageInset {
    static let side: CGFloat = 28
    static let top: CGFloat = 20
    static let bottom: CGFloat = 20
}

extension View {
    func pageInsets() -> some View {
        padding(.horizontal, PageInset.side).padding(.top, PageInset.top).padding(.bottom, PageInset.bottom)
    }

    /// A thin rule along the top or bottom edge, between rows.
    func hairline(_ edge: VerticalEdge, _ color: Color = T.divider, hidden: Bool = false) -> some View {
        overlay(alignment: edge == .top ? .top : .bottom) {
            if !hidden { Rectangle().fill(color).frame(height: 1) }
        }
    }

    /// The design's bordered list or table: rounded, with a 1pt outline.
    func boxed(radius: CGFloat = 8) -> some View {
        clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(T.box, lineWidth: 1))
    }

    /// A tinted, rounded block: banners, notes and the "Test a link" area.
    func callout(_ fill: Color, radius: CGFloat = 10, vertical: CGFloat = 12) -> some View {
        padding(.horizontal, 14).padding(.vertical, vertical)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
    }

    /// Secondary text: hints under titles and table notes.
    func note(_ size: CGFloat = 12) -> some View {
        font(.system(size: size)).foregroundStyle(T.secondary)
    }
}

/// A switch drawn like the design's (34×20, or 30×18 in tables).
struct LDSwitch: View {
    @Binding var isOn: Bool
    var small = false
    /// Track colours for a switch drawn on a coloured background, such as a selected row.
    var onTint: Color? = nil
    var offTint: Color? = nil
    var knobTint: Color? = nil

    var body: some View {
        let w: CGFloat = small ? 30 : 34, h: CGFloat = small ? 18 : 20, k: CGFloat = small ? 14 : 16
        Button { isOn.toggle() } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule().fill(isOn ? (onTint ?? T.accent) : (offTint ?? T.switchOff))
                Circle().fill(knobTint ?? Color.white).shadow(color: .black.opacity(0.25), radius: 1, y: 1)
                    .frame(width: k, height: k).padding(2)
            }
            .frame(width: w, height: h)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .animation(.easeOut(duration: 0.12), value: isOn)
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

/// The design's segmented control: a grey track with a white selected segment.
struct Seg<V: Hashable>: View {
    let options: [(V, String)]
    @Binding var value: V
    var track: Color = T.segBg
    var disabled = false

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { i in
                let on = options[i].0 == value
                Button { value = options[i].0 } label: {
                    Text(options[i].1)
                        .font(.system(size: 12, weight: on ? .semibold : .regular))
                        .lineLimit(1).fixedSize()
                        .foregroundStyle(on ? T.text : T.label)
                        .padding(.horizontal, 12).padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(on ? T.segOn : Color.clear)
                                .shadow(color: .black.opacity(on ? 0.15 : 0), radius: 1, y: 1)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .pointerCursor()
            }
        }
        .padding(2)
        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(track))
        .disabled(disabled)
        .opacity(disabled ? 0.5 : 1)
    }
}

struct Chevrons: View {
    var body: some View {
        Path { p in
            p.move(to: CGPoint(x: 1.5, y: 4.5)); p.addLine(to: CGPoint(x: 4, y: 2)); p.addLine(to: CGPoint(x: 6.5, y: 4.5))
            p.move(to: CGPoint(x: 1.5, y: 7.5)); p.addLine(to: CGPoint(x: 4, y: 10)); p.addLine(to: CGPoint(x: 6.5, y: 7.5))
        }
        .stroke(T.secondary, style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
        .frame(width: 8, height: 12)
    }
}

/// Gives SwiftUI code the NSView under a control, to open an NSMenu from it.
final class AnchorHolder { weak var view: NSView? }

struct AnchorView: NSViewRepresentable {
    let holder: AnchorHolder
    func makeNSView(context: Context) -> NSView { let v = NSView(); holder.view = v; return v }
    func updateNSView(_ v: NSView, context: Context) { holder.view = v }
}

/// The design's pop-up: a rounded box with the value and up-down chevrons, opening a menu.
struct PopupPill: View {
    let label: String
    let choices: [MenuChoice]
    var height: CGFloat = 26
    @State private var holder = AnchorHolder()

    var body: some View {
        Button(action: show) {
            HStack(spacing: 8) {
                Text(label).font(.system(size: 12)).foregroundStyle(T.text).lineLimit(1)
                Chevrons()
            }
            .padding(.leading, 10).padding(.trailing, 8)
            .frame(height: height)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(T.control))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(T.controlBorder, lineWidth: 0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointerCursor()
        .background(AnchorView(holder: holder))
    }

    private func show() {
        guard let v = holder.view else { return }
        NSMenu(choices: choices).popUp(over: v, dx: -2)
    }
}

/// A plain bordered button (white, thin outline) or the blue primary one.
struct PlainButton: View {
    let title: String
    var primary = false
    var height: CGFloat = 28
    var fontSize: CGFloat = 12
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: fontSize, weight: primary ? .semibold : .regular))
                .foregroundStyle(primary ? Color.white : T.text)
                .padding(.horizontal, primary || height >= 26 ? 12 : 10)
                .frame(height: height)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(primary ? T.accent : T.control))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(primary ? Color.clear : T.controlBorder, lineWidth: 0.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointerCursor()
    }
}

/// A text field with the design's thin outline.
struct BoxField: View {
    let placeholder: String
    @Binding var text: String
    var height: CGFloat = 28
    var onSubmit: () -> Void = {}

    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.plain)
            .font(.system(size: 13))
            .padding(.horizontal, 8)
            .frame(height: height)
            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(T.control))
            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(T.controlBorder, lineWidth: 0.5))
            .onSubmit(onSubmit)
    }
}

/// The key cap used in Settings (white square with a soft edge).
struct SettingsKey: View {
    let key: String?
    var size: CGFloat = 20
    var selected = false

    var body: some View {
        Text(key ?? "")
            .font(.system(size: size > 22 ? 13 : 12, weight: .bold))
            .foregroundStyle(selected ? T.accent : T.text)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: size > 22 ? 6 : 5, style: .continuous)
                    .fill(key == nil ? Color.clear : (selected ? Color.white : T.keyBg))
                    .shadow(color: .black.opacity(key == nil || selected ? 0 : 0.14), radius: 0, y: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: size > 22 ? 6 : 5, style: .continuous)
                    .strokeBorder(key == nil ? T.switchOff : (selected ? Color.clear : T.controlBorder), lineWidth: key == nil ? 1 : 0.5)
            )
    }
}

/// An app icon with an optional profile letter in the corner.
struct BadgedIcon: View {
    let icon: NSImage
    let badge: String?
    var badgeColor: Color = .gray
    var size: CGFloat = 24
    var ring: Color = T.window
    var badgeSize: CGFloat? = nil

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Image(nsImage: icon).resizable().interpolation(.high).frame(width: size, height: size)
            if let badge {
                let b = badgeSize ?? max(13, size * 0.48)
                Text(badge)
                    .font(.system(size: b * 0.55, weight: .bold)).foregroundStyle(.white)
                    .frame(width: b, height: b)
                    .background(Circle().fill(badgeColor))
                    .overlay(Circle().strokeBorder(ring, lineWidth: max(1.5, b * 0.1)))
                    .offset(x: b * 0.25, y: b * 0.2)
            }
        }
    }
}

/// The empty parts of the custom title bar: dragging there moves the window.
/// The Settings window turns off macOS's own title-bar dragging (it also fired on the tabs,
/// which sit in the title bar), so this view moves the window itself. Its mouse events only
/// arrive where no tab sits on top.
struct WindowDragArea: NSViewRepresentable {
    final class DragView: NSView {
        private var start: (mouse: NSPoint, origin: NSPoint)?

        override var mouseDownCanMoveWindow: Bool { false }

        override func mouseDown(with event: NSEvent) {
            guard let window else { return }
            start = (NSEvent.mouseLocation, window.frame.origin)
        }

        override func mouseDragged(with event: NSEvent) {
            guard let window, let start else { return }
            let now = NSEvent.mouseLocation
            var frame = window.frame
            frame.origin = NSPoint(x: start.origin.x + now.x - start.mouse.x, y: start.origin.y + now.y - start.mouse.y)
            // Keeps the title bar below the menu bar, as a normal drag does.
            window.setFrame(window.constrainFrameRect(frame, to: window.screen), display: false)
        }

        override func mouseUp(with event: NSEvent) { start = nil }
    }
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ v: NSView, context: Context) {}
}

/// Drag-to-reorder for the Browsers and Rules lists.
struct ReorderDrop<ID: Equatable>: DropDelegate {
    let item: ID
    @Binding var dragging: ID?
    let move: (ID, ID) -> Void

    func dropEntered(info: DropInfo) {
        guard let d = dragging, d != item else { return }
        withAnimation(.easeOut(duration: 0.15)) { move(d, item) }
    }
    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
    func performDrop(info: DropInfo) -> Bool { dragging = nil; return true }
}
