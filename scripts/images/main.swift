// Draws the README images from the app's real views. Run it with scripts/images.sh.
import AppKit
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

// The app's own AppDelegate lives in main.swift, which isn't compiled here.
final class AppDelegate {
    static let shared = AppDelegate()
    func showSettings() {}
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
let typed = "hey john, i didnt recieved the file yet can u send it again pls"
let polished = "Hello John, I have not received the file yet. Could you please resend it?"

@MainActor func save(_ rep: NSBitmapImageRep, _ name: String) {
    try! rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
}

@MainActor func draw<V: View>(_ view: V, _ name: String) {
    let renderer = ImageRenderer(content: view)
    renderer.scale = 2
    save(NSBitmapImageRep(cgImage: renderer.cgImage!), name)
}

func wait(_ seconds: Double) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

/// Hosts a view in an off-screen window, so that standard controls such as pickers and switches draw too.
@MainActor final class Stage {
    let window: NSWindow
    let host: NSView
    init<V: View>(_ view: V, dark: Bool = false) {
        host = NSHostingView(rootView: view)
        window = NSWindow(contentRect: CGRect(x: -9000, y: -9000, width: 10, height: 10), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        window.setContentSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
    }
    func capture() -> NSBitmapImageRep {
        host.layoutSubtreeIfNeeded()
        let size = host.bounds.size
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        rep.size = size
        host.cacheDisplay(in: host.bounds, to: rep)
        return rep
    }
}

struct Banner: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Polished").font(.system(size: 76, weight: .semibold, design: .serif))
            Text("Better English in the Mac apps you already use.").font(.system(size: 23, weight: .medium))
        }
        .foregroundStyle(Brand.cordovan)
        .padding(.leading, 64)
        .frame(width: 1000, height: 340, alignment: .leading)
        .background(alignment: .trailing) {
            GlossyComma().frame(width: 420, height: 420)
                .shadow(color: Color(hex: 0x8A3B00).opacity(0.5), radius: 20, y: 16)
                .offset(x: 0, y: 34)
        }
        .background(LinearGradient(colors: [Color(hex: 0xFFCB45), Color(hex: 0xFFA60A)], startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

// MARK: Demo

@MainActor final class Demo: ObservableObject {
    @Published var text = ""
    @Published var badge = false
    @Published var card = false
    @Published var pointer = CGPoint(x: 640, y: 400)
    let controller = Controller()
}

struct DemoView: View {
    @ObservedObject var d: Demo
    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(hex: 0xEDE7E9)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    ForEach([0xFF5F57, 0xFEBC2E, 0x28C840], id: \.self) { Circle().fill(Color(hex: $0)).frame(width: 12, height: 12) }
                    Text("New message").font(.system(size: 13, weight: .semibold)).padding(.leading, 8)
                }
                .padding(14)
                Divider()
                HStack(spacing: 1) {
                    Text(d.text).font(.system(size: 16))
                    Rectangle().fill(Brand.cordovan).frame(width: 2, height: 20)
                }
                .padding(18)
                Spacer()
            }
            .foregroundStyle(Color(hex: 0x24161B))
            .frame(width: 640, height: 350, alignment: .topLeading)
            .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color(hex: 0xD3C8CC)))
            .offset(x: 40, y: 35)
            if d.badge { BadgeView(count: WordDiff(typed, polished).count) {}.offset(x: 490, y: 128) }
            if d.card { CardView(c: d.controller).offset(x: 58, y: 132) }
            Image(nsImage: NSCursor.arrow.image).offset(x: d.pointer.x, y: d.pointer.y)
        }
        .frame(width: 720, height: 420)
    }
}

@MainActor func makeDemo() {
    let d = Demo()
    d.controller.target = Target(pid: 0, bundleID: "", appName: "", text: typed, locator: .copied, anchor: .zero)
    d.controller.phase = .ready(polished)
    let stage = Stage(DemoView(d: d))
    var frames: [(CGImage, Double)] = []
    func frame(_ seconds: Double, settle: Double = 0.02) {
        wait(settle)
        frames.append((stage.capture().cgImage!, seconds))
    }
    func move(to p: CGPoint) {
        let from = d.pointer
        for i in 1...8 {
            let t = Double(i) / 8, e = t * t * (3 - 2 * t)
            d.pointer = CGPoint(x: from.x + (p.x - from.x) * e, y: from.y + (p.y - from.y) * e)
            frame(0.05)
        }
    }
    frame(0.6)
    for n in stride(from: 3, through: typed.count, by: 3) { d.text = String(typed.prefix(n)); frame(0.08) }
    d.text = typed
    frame(0.8)
    d.badge = true
    frame(1.0, settle: 0.1)
    move(to: CGPoint(x: 508, y: 138))
    frame(0.4)
    d.badge = false
    d.card = true
    for _ in 0..<9 { frame(0.06, settle: 0.05) }
    frame(3.0, settle: 0.5)
    move(to: CGPoint(x: 455, y: 288))
    frame(0.4)
    d.card = false
    d.text = polished
    frame(2.6, settle: 0.1)

    let url = folder.appendingPathComponent("demo.gif") as CFURL
    let gif = CGImageDestinationCreateWithURL(url, UTType.gif.identifier as CFString, frames.count, nil)!
    CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
    for (image, seconds) in frames {
        CGImageDestinationAddImage(gif, image, [kCGImagePropertyGIFDictionary: [
            kCGImagePropertyGIFDelayTime: seconds, kCGImagePropertyGIFUnclampedDelayTime: seconds,
        ]] as CFDictionary)
    }
    CGImageDestinationFinalize(gif)
}

// MARK: All images

MainActor.assumeIsolated {
    _ = NSApplication.shared
    draw(Banner(), "banner.png")
    draw(AppIconView().frame(width: 1024, height: 1024).scaleEffect(0.25).frame(width: 256, height: 256), "icon.png")
    draw(BadgeView(count: 4) {}.padding(8), "badge.png")

    let c = Controller()
    c.trusted = true
    c.target = Target(pid: 0, bundleID: "", appName: "", text: typed, locator: .copied, anchor: .zero)
    c.phase = .ready(polished)
    for dark in [false, true] {
        let suffix = dark ? "dark" : "light"
        let card = Stage(CardView(c: c), dark: dark)
        wait(1)
        save(card.capture(), "card-\(suffix).png")

        // The header has blurs that only ImageRenderer draws, so it is laid over the window's picture.
        let settings = Stage(SettingsView(c: c), dark: dark)
        wait(1)
        let rep = settings.capture()
        let header = ImageRenderer(content: SettingsHeader().frame(width: 500))
        header.scale = 2
        let context = NSGraphicsContext(bitmapImageRep: rep)!
        let h = CGFloat(rep.pixelsHigh), image = header.cgImage!
        context.cgContext.concatenate(context.cgContext.ctm.inverted())
        context.cgContext.draw(image, in: CGRect(x: 0, y: h - CGFloat(image.height), width: CGFloat(image.width), height: CGFloat(image.height)))
        context.flushGraphics()
        save(rep, "settings-\(suffix).png")
    }
    makeDemo()
}
