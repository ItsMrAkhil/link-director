// Puts the app's real picker and notice together into a short demo: docs/demo.gif and docs/demo.mp4.
//
//   LINKDIRECTOR_DEMO=1 "build/Link Director.app/Contents/MacOS/LinkDirector" --demo-frames build/demo-frames
//   swift Tools/make-demo.swift build/demo-frames docs
//
// The frames folder holds picker-0.png (Chrome · Personal selected), picker-1.png (Chrome · Work
// selected), notice-zoom.png and chrome-icon.png. The app icon comes from Resources/AppIcon.icns.
import AppKit
import AVFoundation
import ImageIO
import UniformTypeIdentifiers

let args = CommandLine.arguments
guard args.count == 3 else { print("Usage: swift Tools/make-demo.swift <frames folder> <out folder>"); exit(1) }
let frames = URL(fileURLWithPath: args[1]), out = URL(fileURLWithPath: args[2])
func image(_ name: String) -> NSImage {
    guard let i = NSImage(contentsOf: frames.appendingPathComponent(name)) else { print("Missing \(name)"); exit(1) }
    return i
}
// Frames are 2x renders: draw them at their pixel size on a 2x canvas.
func pixelSize(_ i: NSImage) -> NSSize {
    let rep = i.representations.first!
    return NSSize(width: rep.pixelsWide, height: rep.pixelsHigh)
}
let pickerPersonal = image("picker-0.png"), pickerWork = image("picker-1.png")
let notice = image("notice-zoom.png"), chromeIcon = image("chrome-icon.png")
let appIcon = NSImage(contentsOfFile: "Resources/AppIcon.icns")!

let W: CGFloat = 1600, H: CGFloat = 1120, fps = 30.0, duration = 11.6
let background = NSColor(srgbRed: 0.082, green: 0.09, blue: 0.11, alpha: 1)
let accent = NSColor(srgbRed: 0.24, green: 0.48, blue: 0.98, alpha: 1)

// MARK: Easing and timing

func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
func ease(_ x: Double) -> Double { let t = clamp(x); return t * t * (3 - 2 * t) }
/// 0 before `a`, 1 after `b`, eased between.
func ramp(_ t: Double, _ a: Double, _ b: Double) -> Double { ease((t - a) / (b - a)) }
/// Fades in over [a, a+f] and out over [b-f, b].
func window(_ t: Double, _ a: Double, _ b: Double, fade f: Double = 0.25) -> Double { min(ramp(t, a, a + f), 1 - ramp(t, b - f, b)) }

// MARK: Drawing helpers (y down)

func text(_ s: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, centerX: CGFloat, y: CGFloat, alpha: Double) {
    guard alpha > 0.001 else { return }
    let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                                .foregroundColor: color.withAlphaComponent(color.alphaComponent * alpha)]
    let w = (s as NSString).size(withAttributes: attrs).width
    (s as NSString).draw(at: NSPoint(x: centerX - w / 2, y: y), withAttributes: attrs)
}

func caption(_ title: String, _ sub: String, alpha: Double) {
    text(title, size: 56, weight: .bold, color: .white, centerX: W / 2, y: 56, alpha: alpha)
    text(sub, size: 28, weight: .regular, color: NSColor(white: 1, alpha: 0.6), centerX: W / 2, y: 132, alpha: alpha)
}

/// Draws `img` at its pixel size times `scale`, centred on `c`, with a soft shadow.
func place(_ img: NSImage, center c: NSPoint, scale: CGFloat, alpha: Double, shadow: Bool = true) {
    guard alpha > 0.001 else { return }
    let s = pixelSize(img)
    let r = NSRect(x: c.x - s.width * scale / 2, y: c.y - s.height * scale / 2, width: s.width * scale, height: s.height * scale)
    NSGraphicsContext.saveGraphicsState()
    if shadow {
        let sh = NSShadow()
        sh.shadowBlurRadius = 50
        sh.shadowOffset = NSSize(width: 0, height: -18)
        sh.shadowColor = NSColor.black.withAlphaComponent(0.55 * alpha)
        sh.set()
    }
    img.draw(in: r, from: .zero, operation: .sourceOver, fraction: CGFloat(alpha), respectFlipped: true, hints: nil)
    NSGraphicsContext.restoreGraphicsState()
}

func roundedRect(_ r: NSRect, radius: CGFloat, fill: NSColor, stroke: NSColor? = nil) {
    let p = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)
    fill.setFill()
    p.fill()
    if let stroke { stroke.setStroke(); p.lineWidth = 2; p.stroke() }
}

/// A link in a chat message, the thing you click.
func linkChip(_ label: String, center c: NSPoint, pressed: Double, alpha: Double) {
    guard alpha > 0.001 else { return }
    let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 34, weight: .medium)]
    let tw = (label as NSString).size(withAttributes: attrs).width
    let r = NSRect(x: c.x - tw / 2 - 44, y: c.y - 46, width: tw + 88, height: 92)
    roundedRect(r, radius: 24, fill: NSColor(white: 1, alpha: (0.08 + 0.06 * pressed) * alpha),
                stroke: NSColor(white: 1, alpha: 0.14 * alpha))
    let style: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 34, weight: .medium),
                                                .foregroundColor: NSColor(srgbRed: 0.45, green: 0.66, blue: 1, alpha: alpha),
                                                .underlineStyle: NSUnderlineStyle.single.rawValue,
                                                .underlineColor: NSColor(srgbRed: 0.45, green: 0.66, blue: 1, alpha: 0.6 * alpha)]
    (label as NSString).draw(at: NSPoint(x: c.x - tw / 2, y: c.y - 22), withAttributes: style)
}

/// The macOS arrow pointer, tip at `p`.
func pointer(at p: NSPoint, alpha: Double) {
    guard alpha > 0.001 else { return }
    let k: CGFloat = 2.2
    let pts: [(CGFloat, CGFloat)] = [(0, 0), (0, 17), (4, 13), (7, 20), (10, 19), (7, 12), (12.5, 12)]
    let path = NSBezierPath()
    path.move(to: NSPoint(x: p.x + pts[0].0 * k, y: p.y + pts[0].1 * k))
    for q in pts.dropFirst() { path.line(to: NSPoint(x: p.x + q.0 * k, y: p.y + q.1 * k)) }
    path.close()
    path.lineJoinStyle = .round
    NSColor.black.withAlphaComponent(alpha).setFill()
    path.fill()
    NSColor.white.withAlphaComponent(alpha).setStroke()
    path.lineWidth = 2.6
    path.stroke()
}

/// A key being pressed, beside the picker.
func keycap(_ key: String, center c: NSPoint, pop: Double, alpha: Double) {
    guard alpha > 0.001 else { return }
    let s: CGFloat = 132 * (0.85 + 0.15 * CGFloat(pop))
    let r = NSRect(x: c.x - s / 2, y: c.y - s / 2, width: s, height: s)
    NSGraphicsContext.saveGraphicsState()
    let sh = NSShadow()
    sh.shadowBlurRadius = 24
    sh.shadowOffset = NSSize(width: 0, height: -8)
    sh.shadowColor = NSColor.black.withAlphaComponent(0.5 * alpha)
    sh.set()
    roundedRect(r, radius: 28, fill: NSColor(white: 0.97, alpha: alpha))
    NSGraphicsContext.restoreGraphicsState()
    text(key, size: 72 * (0.85 + 0.15 * CGFloat(pop)), weight: .semibold, color: NSColor(white: 0.12, alpha: 1),
         centerX: c.x, y: c.y - 46 * (0.85 + 0.15 * CGFloat(pop)), alpha: alpha)
}

/// "Opened in" result: browser icon, name and a tick.
func result(icon: NSImage, title: String, sub: String, center c: NSPoint, alpha: Double) {
    guard alpha > 0.001 else { return }
    let r = NSRect(x: c.x - 330, y: c.y - 90, width: 660, height: 180)
    roundedRect(r, radius: 36, fill: NSColor(white: 1, alpha: 0.08 * alpha), stroke: NSColor(white: 1, alpha: 0.12 * alpha))
    icon.draw(in: NSRect(x: r.minX + 40, y: r.minY + 34, width: 112, height: 112), from: .zero, operation: .sourceOver,
              fraction: CGFloat(alpha), respectFlipped: true, hints: nil)
    let tx = r.minX + 184
    let a1: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 44, weight: .bold),
                                             .foregroundColor: NSColor.white.withAlphaComponent(alpha)]
    (title as NSString).draw(at: NSPoint(x: tx, y: r.minY + 36), withAttributes: a1)
    let a2: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 28, weight: .regular),
                                             .foregroundColor: NSColor(white: 1, alpha: 0.6 * alpha)]
    (sub as NSString).draw(at: NSPoint(x: tx, y: r.minY + 100), withAttributes: a2)
    // Tick in a green circle.
    let tc = NSPoint(x: r.maxX - 70, y: c.y)
    NSColor(srgbRed: 0.2, green: 0.78, blue: 0.42, alpha: alpha).setFill()
    NSBezierPath(ovalIn: NSRect(x: tc.x - 30, y: tc.y - 30, width: 60, height: 60)).fill()
    let tick = NSBezierPath()
    tick.move(to: NSPoint(x: tc.x - 14, y: tc.y + 1))
    tick.line(to: NSPoint(x: tc.x - 4, y: tc.y + 11))
    tick.line(to: NSPoint(x: tc.x + 15, y: tc.y - 10))
    tick.lineWidth = 7
    tick.lineCapStyle = .round
    tick.lineJoinStyle = .round
    NSColor.white.withAlphaComponent(alpha).setStroke()
    tick.stroke()
}

// MARK: The story

func draw(at t: Double) {
    background.setFill()
    NSRect(x: 0, y: 0, width: W, height: H).fill()
    let mid = NSPoint(x: W / 2, y: 650)

    // 1. Click a link.
    caption("Click a link in any app", "Link Director is your default browser, so it asks first", alpha: window(t, 0, 1.55))
    let chipA = window(t, 0.1, 1.55, fade: 0.2)
    let press = window(t, 1.0, 1.25, fade: 0.08)
    linkChip("docs.google.com/document/d/1Qx7rT", center: mid, pressed: press, alpha: chipA)
    let move = ramp(t, 0.25, 0.95)
    let from = NSPoint(x: W * 0.82, y: H * 0.92), to = NSPoint(x: mid.x + 120, y: mid.y + 6)
    pointer(at: NSPoint(x: from.x + (to.x - from.x) * move, y: from.y + (to.y - from.y) * move), alpha: chipA)

    // 2. The picker, then press 1.
    caption("Pick a browser or profile with one key", "Every browser, every Chrome profile, numbered 1 to 9", alpha: window(t, 1.5, 4.25))
    let pickerIn = ramp(t, 1.35, 1.7), pickerOut = ramp(t, 4.0, 4.3)
    let pickerAlpha = min(pickerIn, 1 - pickerOut)
    let scale = 0.95 * (0.92 + 0.08 * pickerIn) * (1 - 0.03 * pickerOut)
    let pickerCenter = NSPoint(x: W / 2, y: 660)
    place(t < 3.1 ? pickerPersonal : pickerWork, center: pickerCenter, scale: scale, alpha: pickerAlpha)
    keycap("1", center: NSPoint(x: W / 2 + 560, y: 600), pop: 1 - ramp(t, 3.05, 3.25) * 0.4 + ramp(t, 3.25, 3.4) * 0.4,
           alpha: window(t, 2.85, 4.0, fade: 0.15))

    // 3. It opened in the right profile.
    caption("Opens in the right Chrome profile", "No more work links in your personal browser", alpha: window(t, 4.2, 6.1))
    result(icon: chromeIcon, title: "Chrome · Work", sub: "docs.google.com", center: mid, alpha: window(t, 4.25, 6.1))

    // 4. Apps open directly.
    caption("Meeting and design links skip the browser", "Zoom, Figma, Notion and more open straight in their app", alpha: window(t, 6.05, 8.75))
    let zoomChip = NSPoint(x: W / 2, y: 470)
    let chipB = window(t, 6.1, 8.75)
    linkChip("zoom.us/j/84213377", center: zoomChip, pressed: window(t, 6.65, 6.9, fade: 0.08), alpha: chipB)
    let moveB = ramp(t, 6.15, 6.6)
    let fromB = NSPoint(x: W * 0.8, y: H * 0.9), toB = NSPoint(x: zoomChip.x + 90, y: zoomChip.y + 6)
    pointer(at: NSPoint(x: fromB.x + (toB.x - fromB.x) * moveB, y: fromB.y + (toB.y - fromB.y) * moveB), alpha: chipB * (1 - ramp(t, 7.2, 7.5)))
    let slide = ramp(t, 6.85, 7.25)
    place(notice, center: NSPoint(x: W / 2, y: 760 - 50 * (1 - slide)), scale: 1.3, alpha: window(t, 6.85, 8.75))

    // 5. End card.
    let end = ramp(t, 8.7, 9.1)
    if end > 0.001 {
        let iconSize: CGFloat = 300
        appIcon.draw(in: NSRect(x: W / 2 - iconSize / 2, y: 250, width: iconSize, height: iconSize), from: .zero,
                     operation: .sourceOver, fraction: CGFloat(end), respectFlipped: true, hints: nil)
        text("Link Director", size: 84, weight: .bold, color: .white, centerX: W / 2, y: 590, alpha: end)
        text("A free, open-source browser picker for your Mac", size: 36, weight: .regular,
             color: NSColor(white: 1, alpha: 0.7), centerX: W / 2, y: 700, alpha: end)
        text("github.com/ItsMrAkhil/link-director", size: 32, weight: .medium, color: NSColor(srgbRed: 0.45, green: 0.66, blue: 1, alpha: 1),
             centerX: W / 2, y: 790, alpha: end)
    }
}

func render(at t: Double, width: Int, height: Int) -> CGImage {
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue)!
    ctx.interpolationQuality = .high
    ctx.translateBy(x: 0, y: CGFloat(height))
    ctx.scaleBy(x: CGFloat(width) / W, y: -CGFloat(height) / H)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    draw(at: t)
    NSGraphicsContext.restoreGraphicsState()
    return ctx.makeImage()!
}

// MARK: Output

try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
let total = Int(duration * fps)

// MP4, full size, 30 fps.
let mp4 = out.appendingPathComponent("demo.mp4")
try? FileManager.default.removeItem(at: mp4)
let writer = try! AVAssetWriter(outputURL: mp4, fileType: .mp4)
let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: Int(W), AVVideoHeightKey: Int(H),
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 2_500_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
])
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB, kCVPixelBufferWidthKey as String: Int(W),
    kCVPixelBufferHeightKey as String: Int(H),
])
writer.add(input)
writer.startWriting()
writer.startSession(atSourceTime: .zero)
for i in 0..<total {
    let img = render(at: Double(i) / fps, width: Int(W), height: Int(H))
    var buffer: CVPixelBuffer?
    CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &buffer)
    let pb = buffer!
    CVPixelBufferLockBaseAddress(pb, [])
    let ctx = CGContext(data: CVPixelBufferGetBaseAddress(pb), width: Int(W), height: Int(H), bitsPerComponent: 8,
                        bytesPerRow: CVPixelBufferGetBytesPerRow(pb), space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
    CVPixelBufferUnlockBaseAddress(pb, [])
    while !input.isReadyForMoreMediaData { usleep(2000) }
    adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: CMTimeScale(fps)))
}
input.markAsFinished()
let done = DispatchSemaphore(value: 0)
writer.finishWriting { done.signal() }
done.wait()

// GIF, 1000 wide, 15 fps, looping.
let gif = out.appendingPathComponent("demo.gif")
let gw = 1000, gh = Int(Double(gw) * Double(H / W))
let dest = CGImageDestinationCreateWithURL(gif as CFURL, UTType.gif.identifier as CFString, total / 2, nil)!
CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for i in stride(from: 0, to: total, by: 2) {
    let t = Double(i) / fps
    // Hold the end card longer before looping.
    let delay = i + 2 >= total ? 2.0 : 2 / fps
    CGImageDestinationAddImage(dest, render(at: t, width: gw, height: gh),
                               [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay]] as CFDictionary)
}
CGImageDestinationFinalize(dest)

// A still of the picker moment, for the website and social posts.
let still = render(at: 3.6, width: Int(W), height: Int(H))
try! NSBitmapImageRep(cgImage: still).representation(using: .png, properties: [:])!
    .write(to: out.appendingPathComponent("demo-still.png"))
print("Wrote \(mp4.path), \(gif.path) and demo-still.png")
