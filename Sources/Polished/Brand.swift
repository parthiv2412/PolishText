import AppKit
import SwiftUI

/// Polished's colors: marigold (highlighter), cordovan (shoe polish) and red pen.
enum Brand {
    static let marigold = Color(hex: 0xFFB81C)
    static let cordovan = Color(hex: 0x5B1228)

    static let card = dynamic(light: 0xFFFFFF, dark: 0x231C1F)
    static let ink = dynamic(light: 0x24161B, dark: 0xF6EFF1)
    static let faded = dynamic(light: 0x75656B, dark: 0xB3A2A8)
    static let line = dynamic(light: 0xE9E1E4, dark: 0x40353A)
    static let redPen = dynamic(light: 0xCF2E3F, dark: 0xFF7A85)
    static let highlight = dynamic(light: 0xFFD166, dark: 0x7A5410)
    /// The main button: cordovan on white cards, marigold on dark ones.
    static let action = dynamic(light: 0x5B1228, dark: 0xFFB81C)
    static let onAction = dynamic(light: 0xFFFFFF, dark: 0x3A0A19)

    private static func dynamic(light: Int, dark: Int) -> Color {
        Color(nsColor: NSColor(name: nil) { look in
            NSColor(Color(hex: look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light))
        })
    }
}

extension Color {
    init(hex: Int) {
        self.init(
            .sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }
}

/// The mark: a plump comma.
struct Comma: Shape {
    func path(in r: CGRect) -> Path {
        let side = min(r.width, r.height)
        let origin = CGPoint(x: r.midX - side / 2, y: r.midY - side / 2)
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * side, y: origin.y + y * side) }
        var c = Path()
        c.move(to: p(0.84, 0.37))
        c.addCurve(to: p(0.355, 0.955), control1: p(0.84, 0.66), control2: p(0.65, 0.87))
        c.addCurve(to: p(0.32, 0.875), control1: p(0.295, 0.972), control2: p(0.265, 0.912))
        c.addCurve(to: p(0.50, 0.69), control1: p(0.415, 0.815), control2: p(0.475, 0.76))
        c.addCurve(to: p(0.18, 0.37), control1: p(0.315, 0.685), control2: p(0.18, 0.55))
        c.addCurve(to: p(0.51, 0.045), control1: p(0.18, 0.185), control2: p(0.325, 0.045))
        c.addCurve(to: p(0.84, 0.37), control1: p(0.70, 0.045), control2: p(0.84, 0.185))
        c.closeSubpath()
        return c
    }
}

/// The comma as a lacquered object, for the app icon and the settings header.
struct GlossyComma: View {
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                Comma().fill(RadialGradient(
                    stops: [
                        .init(color: Color(hex: 0xC4305A), location: 0),
                        .init(color: Color(hex: 0x861A3C), location: 0.35),
                        .init(color: Color(hex: 0x4E0C22), location: 0.75),
                        .init(color: Color(hex: 0x3A0718), location: 1),
                    ], center: .init(x: 0.40, y: 0.24), startRadius: 0, endRadius: s * 0.72))
                // Warm light bouncing back up from the marigold.
                Comma().stroke(Color(hex: 0xFF7A3A), lineWidth: s * 0.05)
                    .blur(radius: s * 0.03)
                    .mask(LinearGradient(
                        stops: [.init(color: .clear, location: 0.45), .init(color: .black.opacity(0.75), location: 0.9)],
                        startPoint: .init(x: 0.25, y: 0.1), endPoint: .init(x: 0.85, y: 0.8)))
                // The lamp above, curving with the surface.
                highlight(from: 178, to: 284, radius: 0.250, width: 0.046, s).blur(radius: s * 0.010)
                highlight(from: 307, to: 312, radius: 0.250, width: 0.042, s).blur(radius: s * 0.008)
            }
            .frame(width: s, height: s)
            .clipShape(Comma())
            .frame(width: g.size.width, height: g.size.height)
        }
    }

    private func highlight(from: Double, to: Double, radius: CGFloat, width: CGFloat, _ s: CGFloat) -> some View {
        Path { p in
            p.addArc(
                center: CGPoint(x: s * 0.51, y: s * 0.37), radius: s * radius, startAngle: .degrees(from),
                endAngle: .degrees(to), clockwise: false)
        }
        .stroke(
            LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.35)], startPoint: .top, endPoint: .init(x: 0.3, y: 0.42)),
            style: StrokeStyle(lineWidth: s * width, lineCap: .round))
    }
}

struct AppIconView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 186, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0xFFD04F), Color(hex: 0xFFB010), Color(hex: 0xF58F00)], startPoint: .top, endPoint: .bottom))
                .overlay(
                    RoundedRectangle(cornerRadius: 186, style: .continuous)
                        .strokeBorder(LinearGradient(colors: [.white.opacity(0.7), .white.opacity(0)], startPoint: .top, endPoint: .center), lineWidth: 5))
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.28), radius: 14, y: 10)
            GlossyComma()
                .frame(width: 660, height: 660)
                .shadow(color: Color(hex: 0x8A3B00).opacity(0.55), radius: 26, x: 0, y: 24)
                .offset(x: 0, y: 6)
        }
        .frame(width: 1024, height: 1024)
    }
}

/// The comma for the menu bar. macOS colors it to suit the bar.
func menuBarIcon() -> NSImage {
    let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { r in
        NSColor.black.setFill()
        NSBezierPath(cgPath: Comma().path(in: r.insetBy(dx: 1, dy: 1)).cgPath).fill()
        return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "Polished"
    return image
}

// MARK: Marked-up text

/// Text with an editor's marks: a highlighter stroke behind new words, or a red pen line through removed ones.
struct MarkedText: View {
    enum Pen { case highlighter, strike }
    let pieces: [WordDiff.Piece]
    let pen: Pen
    // Not @State: Apple's Command Line Tools can't compile it without Xcode.
    @StateObject private var sweep = Sweep()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        text.textRenderer(MarkRenderer(progress: sweep.progress, pen: pen))
            .onAppear {
                if reduceMotion { sweep.progress = 1 } else { withAnimation(.easeOut(duration: 0.45)) { sweep.progress = 1 } }
            }
    }

    private var text: Text {
        pieces.indices.reduce(Text(verbatim: "")) { out, i in
            let piece = Text(verbatim: pieces[i].text)
            return Text("\(out)\(isMarked(i) ? piece.customAttribute(Marked(isSpace: pieces[i].text.allSatisfy(\.isWhitespace))) : piece)")
        }
    }

    /// A space between two marked words is marked too, so one stroke covers both.
    private func isMarked(_ i: Int) -> Bool {
        if pieces[i].text.allSatisfy(\.isWhitespace) {
            return i > 0 && i + 1 < pieces.count && pieces[i - 1].changed && pieces[i + 1].changed
        }
        return pieces[i].changed
    }
}

private final class Sweep: ObservableObject { @Published var progress = 0.0 }

private struct Marked: TextAttribute { let isSpace: Bool }

private struct MarkRenderer: TextRenderer {
    var progress: Double
    let pen: MarkedText.Pen
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    var displayPadding: EdgeInsets { EdgeInsets(top: 3, leading: 5, bottom: 3, trailing: 5) }

    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        var strokes: [CGRect] = []
        for line in layout {
            var open: CGRect?
            for run in line {
                if let marked = run[Marked.self] {
                    // A space only counts once a marked word follows it on the same line.
                    if marked.isSpace { continue }
                    let box = run.typographicBounds.rect
                    open = open?.union(box) ?? box
                } else if let box = open {
                    strokes.append(box)
                    open = nil
                }
            }
            if let open { strokes.append(open) }
        }
        if pen == .highlighter { mark(strokes, ctx) }
        for line in layout { ctx.draw(line) }
        if pen == .strike { mark(strokes, ctx) }
    }

    /// Draws the strokes one after another, as a hand would.
    private func mark(_ strokes: [CGRect], _ ctx: GraphicsContext) {
        var ink = strokes.reduce(0) { $0 + $1.width } * progress
        for box in strokes where ink > 0 {
            let width = min(box.width, ink)
            ink -= box.width
            switch pen {
            case .highlighter:
                let r = CGRect(x: box.minX - 2, y: box.minY + box.height * 0.10, width: width + 4, height: box.height * 0.86)
                ctx.fill(Path(roundedRect: r, cornerRadius: 5), with: .color(Brand.highlight))
            case .strike:
                var line = Path()
                line.move(to: CGPoint(x: box.minX, y: box.midY + 1.5))
                line.addLine(to: CGPoint(x: box.minX + width, y: box.midY + 0.5))
                ctx.stroke(line, with: .color(Brand.redPen), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
            }
        }
    }
}

// MARK: Buttons

struct BrandButton: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: primary ? .semibold : .medium))
            .foregroundStyle(primary ? Brand.onAction : Brand.ink)
            .padding(.horizontal, primary ? 14 : 10)
            .frame(height: 30)
            .background(primary ? Brand.action : Brand.line.opacity(configuration.isPressed ? 1 : 0.55),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .opacity(primary && configuration.isPressed ? 0.8 : 1)
            .contentShape(Rectangle())
    }
}

/// A key drawn as a keycap.
struct Key: View {
    let name: String
    var body: some View {
        Text(name)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Brand.cordovan)
            .frame(minWidth: 26, minHeight: 26)
            .background {
                let cap = RoundedRectangle(cornerRadius: 6, style: .continuous)
                cap.fill(Color(hex: 0xC2701A)).offset(y: 2)
                cap.fill(.white)
            }
    }
}
