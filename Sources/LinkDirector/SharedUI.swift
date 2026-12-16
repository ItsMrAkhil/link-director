import AppKit
import SwiftUI

struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = .behindWindow
        v.state = .active
        return v
    }

    func updateNSView(_ v: NSVisualEffectView, context: Context) { v.material = material }
}

struct KeyCap: View {
    let key: String?
    var inverted = false
    var size: CGFloat = 20

    /// Corners scale with the cap: 5pt on the usual 20pt cap.
    static func cornerRadius(for size: CGFloat) -> CGFloat { size / 4 }
    private var cornerRadius: CGFloat { Self.cornerRadius(for: size) }

    var body: some View {
        Text(key ?? "")
            .font(.system(size: size * 0.6, weight: .bold))
            .foregroundStyle(inverted ? Color.accentColor : Color.primary)
            .frame(width: size, height: size)
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(key == nil ? Color.clear : (inverted ? Color.white : Color(nsColor: .controlBackgroundColor)))
                    .shadow(color: .black.opacity(key == nil || inverted ? 0 : 0.18), radius: 0, x: 0, y: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(key == nil ? 0.2 : (inverted ? 0 : 0.14)), lineWidth: key == nil ? 1 : 0.5)
            )
    }
}

/// A key name in a small rounded chip: "esc", "↩", "⌥".
struct KeyChip: View {
    let text: String
    var fontSize: CGFloat = 11
    var muted = false
    /// Filled purple while ⌥ is held.
    var active = false

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .semibold))
            .foregroundStyle(active ? Color.white : (muted ? Color.secondary : Color.primary))
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: 4).fill(active ? T.privateMode : Color(nsColor: .controlBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary.opacity(0.14), lineWidth: 0.5))
    }
}

/// "1-4 open" in the picker's footer.
struct KeyHint: View {
    let key: String
    let label: String
    var active = false
    var fontSize: CGFloat = 11

    var body: some View {
        HStack(spacing: 4) {
            KeyChip(text: key, fontSize: fontSize, active: active)
            Text(label).font(.system(size: fontSize)).foregroundStyle(.secondary)
        }
    }
}

enum BadgeColor {
    /// The five swatches in Settings → Browsers.
    static let hex: [UInt32] = [0x1F7A4D, 0xB4501F, 0x6B4FC9, 0x0F6E7A, 0x4A4A52]
    static let palette: [Color] = hex.map { Color(nsColor: NSColor(hex: $0)) }

    /// A stable starting colour per profile, so the same profile always looks the same.
    static func index(for id: String) -> Int {
        var h: UInt32 = 5381
        for b in id.utf8 { h = (h &* 33) &+ UInt32(b) }
        return Int(h % UInt32(palette.count))
    }
}

/// The small "opened automatically" notice in the top-right corner.
final class Notice {
    static let shared = Notice()
    private var panel: NSPanel?
    private var timer: Timer?
    private static let duration: TimeInterval = 4

    func show(title: String, subtitle: String, icon: NSImage?, action: String?, handler: (() -> Void)?) {
        hide(animated: false)
        let view = NoticeView(title: title, subtitle: subtitle, icon: icon, action: action,
                              onAction: { [weak self] in self?.hide(); handler?() },
                              onClose: { [weak self] in self?.hide() },
                              onHover: { [weak self] inside in
                                  // Stay while the pointer is on it; leave a moment after it moves away.
                                  if inside { self?.timer?.invalidate() } else { self?.startTimer(2) }
                              })
        let p = NSPanel(floating: FirstClickHostingView(rootView: view), level: .statusBar)
        let size = p.frame.size
        let area = NSScreen.pointerArea
        let frame = NSRect(x: area.maxX - size.width - 12, y: area.maxY - size.height - 10, width: size.width, height: size.height)

        // Slide in from the right, like a macOS notification.
        p.setFrame(frame.offsetBy(dx: 24, dy: 0), display: false)
        p.alphaValue = 0
        p.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { c in
            c.duration = 0.22
            c.timingFunction = CAMediaTimingFunction(name: .easeOut)
            p.animator().setFrame(frame, display: true)
            p.animator().alphaValue = 1
        }
        panel = p
        startTimer(Self.duration)
    }

    private func startTimer(_ t: TimeInterval) {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: t, repeats: false) { [weak self] _ in self?.hide() }
    }

    func hide(animated: Bool = true) {
        timer?.invalidate()
        timer = nil
        guard let p = panel else { return }
        panel = nil
        guard animated else { p.orderOut(nil); return }
        NSAnimationContext.runAnimationGroup({ c in
            c.duration = 0.18
            p.animator().alphaValue = 0
        }, completionHandler: { p.orderOut(nil) })
    }
}

struct NoticeView: View {
    let title: String
    let subtitle: String
    let icon: NSImage?
    let action: String?
    let onAction: () -> Void
    let onClose: () -> Void
    var onHover: (Bool) -> Void = { _ in }
    @State private var hover = false
    @State private var actionHover = false

    var body: some View {
        HStack(spacing: 12) {
            if let icon {
                Image(nsImage: icon).resizable().interpolation(.high).frame(width: 36, height: 36)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(T.text).lineLimit(1)
                Text(subtitle).font(.system(size: 12)).foregroundStyle(T.secondary).lineLimit(1).truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let action {
                Text(action)
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(T.link)
                    .padding(.horizontal, 10).frame(height: 26)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(T.linkBg.opacity(actionHover ? 1.6 : 1)))
                    .contentShape(Rectangle())
                    .onHover { actionHover = $0 }
                    .onTapGesture(perform: onAction)
                    .pointerCursor()
            }
        }
        .padding(14)
        .frame(width: 360)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(T.panel))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(T.panelEdge, lineWidth: 0.5))
        // Close button on hover, at the top-left corner like macOS notifications.
        .overlay(alignment: .topLeading) {
            Image(systemName: "xmark").font(.system(size: 8, weight: .bold)).foregroundStyle(T.secondary)
                .frame(width: 18, height: 18)
                .background(Circle().fill(T.panel))
                .overlay(Circle().strokeBorder(T.panelEdge, lineWidth: 0.5))
                .shadow(color: .black.opacity(0.12), radius: 2, y: 1)
                .offset(x: -6, y: -6)
                .opacity(hover ? 1 : 0)
                .onTapGesture(perform: onClose)
                .pointerCursor(hover)
                .help("Dismiss")
        }
        .padding(8)    // room for the close button outside the corner
        .contentShape(Rectangle())
        .onHover { h in
            withAnimation(.easeOut(duration: 0.12)) { hover = h }
            onHover(h)
        }
    }
}
