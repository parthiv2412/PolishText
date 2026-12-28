import AppKit
import SwiftUI

private final class ClickThroughHost<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private func screenArea(for r: CGRect) -> CGRect {
    let mid = CGPoint(x: r.midX, y: r.midY)
    return (NSScreen.screens.first { $0.frame.contains(mid) } ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
}

private func configure(_ p: NSPanel) {
    p.level = .floating
    p.isOpaque = false
    p.backgroundColor = .clear
    p.hasShadow = true
    p.hidesOnDeactivate = false
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    p.isReleasedWhenClosed = false
    p.animationBehavior = .none
}

// MARK: Badge

/// The small count next to the text field. It never takes keyboard focus.
final class BadgePanel: NSPanel {
    private let onClick: () -> Void
    private var hide: DispatchWorkItem?

    init(onClick: @escaping () -> Void) {
        self.onClick = onClick
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        configure(self)
    }

    override var canBecomeKey: Bool { false }

    func show(_ count: Int, at anchor: CGRect) {
        hide?.cancel()
        let host = ClickThroughHost(rootView: BadgeView(count: count, action: onClick))
        contentView = host
        setContentSize(host.fittingSize)
        place(anchor)
        orderFrontRegardless()
        if count == 0 {
            let work = DispatchWorkItem { [weak self] in self?.orderOut(nil) }
            hide = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)
        }
    }

    func move(to anchor: CGRect) { if isVisible { place(anchor) } }

    private func place(_ a: CGRect) {
        let s = screenArea(for: a)
        let x = min(max(a.maxX - frame.width - 6, s.minX + 4), s.maxX - frame.width - 4)
        // Tuck under the text when there is room, so it doesn't cover the words.
        let below = a.minY - frame.height - 4
        let y = min(max(below < s.minY ? a.maxY + 4 : below, s.minY + 4), s.maxY - frame.height - 4)
        setFrameOrigin(CGPoint(x: x, y: y))
    }
}

struct BadgeView: View {
    let count: Int
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 3) {
                Comma().frame(width: 15, height: 15)
                if count == 0 {
                    Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy))
                } else {
                    Text("\(count)").font(.system(size: 13, weight: .bold, design: .rounded)).monospacedDigit()
                }
            }
            .foregroundStyle(Brand.cordovan)
            .padding(.leading, 7).padding(.trailing, 10)
            .frame(height: 26)
            .background(
                LinearGradient(colors: [Color(hex: 0xFFCB45), Color(hex: 0xFFAE0D)], startPoint: .top, endPoint: .bottom),
                in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.45), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .help(count == 1 ? "Show 1 suggestion" : "Show \(count) suggestions")
        .accessibilityLabel(count == 0 ? "No suggestions" : count == 1 ? "Show 1 suggestion" : "Show \(count) suggestions")
    }
}

// MARK: Card

/// Takes the keyboard (Return, Esc) without making the user's app inactive.
final class CardPanel: NSPanel {
    private weak var controller: Controller?
    private var anchor: CGRect?
    /// Until then, losing the keyboard is a side effect of the tone menu closing.
    private var holdUntil = Date.distantPast

    init(controller: Controller) {
        self.controller = controller
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        configure(self)
        contentView = ClickThroughHost(rootView: CardView(c: controller))
        for name in [NSMenu.didSendActionNotification, NSMenu.didEndTrackingNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(menuUsed), name: name, object: nil)
        }
    }

    /// Keeps the card open after its own menu is used. Clicking elsewhere to close the menu still closes the card.
    @objc private func menuUsed(_ n: Notification) {
        guard isVisible, let menu = n.object as? NSMenu, menu.supermenu == nil, !(menu.delegate is AppDelegate),
            n.name == NSMenu.didSendActionNotification || frame.contains(NSEvent.mouseLocation)
        else { return }
        holdUntil = Date().addingTimeInterval(0.5)
    }

    override var canBecomeKey: Bool { true }

    func present(at a: CGRect?) {
        anchor = a ?? CGRect(origin: NSEvent.mouseLocation, size: CGSize(width: 1, height: 1))
        place()
        makeKeyAndOrderFront(nil)
        fit()
    }

    /// Resizes after SwiftUI has drawn the new content.
    func fit() { DispatchQueue.main.async { [self] in place() } }

    private func place() {
        guard let anchor, let view = contentView else { return }
        view.layoutSubtreeIfNeeded()
        let size = view.fittingSize, s = screenArea(for: anchor)
        let x = min(max(anchor.minX, s.minX + 8), s.maxX - size.width - 8)
        var y = anchor.minY - size.height - 8
        if y < s.minY + 8 { y = anchor.maxY + 8 }
        y = min(max(y, s.minY + 8), s.maxY - size.height - 8)
        setFrame(CGRect(x: x, y: y, width: size.width, height: size.height), display: true)
        invalidateShadow()
    }

    override func close() {
        guard isVisible else { return }
        orderOut(nil)
        controller?.cardClosed()
    }

    override func resignKey() {
        super.resignKey()
        guard Date() < holdUntil else { return close() }
        DispatchQueue.main.async { [self] in if isVisible { makeKeyAndOrderFront(nil) } }
    }
    override func cancelOperation(_ sender: Any?) { controller?.dismiss() }
}

struct CardView: View {
    @ObservedObject var c: Controller

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 5) {
                Comma().fill(Brand.action).frame(width: 17, height: 17)
                Text("Polished").font(.system(size: 13, weight: .semibold)).foregroundStyle(Brand.ink)
                Spacer()
                if c.target != nil {
                    Picker("Tone", selection: $c.style) {
                        ForEach(Style.allCases) { style in
                            if style == .fixOnly { Divider() }
                            Text(style.title).tag(style)
                        }
                    }
                    .pickerStyle(.menu).labelsHidden().fixedSize()
                }
            }
            content
        }
        .padding(EdgeInsets(top: 14, leading: 18, bottom: 16, trailing: 16))
        .frame(width: 460, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(Brand.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Brand.line))
    }

    @ViewBuilder private var content: some View {
        switch c.phase {
        case .working:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Checking your text…").font(.system(size: 13)).foregroundStyle(Brand.faded)
            }
            .frame(minHeight: 40)
        case .clean:
            message("This already reads well.", "There is nothing to change.")
            HStack { Spacer(); Button("Done") { c.dismiss() }.buttonStyle(BrandButton(primary: true)).keyboardShortcut(.defaultAction) }
        case .failed(let why):
            Text(why).font(.system(size: 13)).foregroundStyle(Brand.ink).lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            HStack { Spacer(); Button("Close") { c.dismiss() }.buttonStyle(BrandButton(primary: true)).keyboardShortcut(.defaultAction) }
        case .ready(let new):
            let diff = WordDiff(c.target?.text ?? "", new)
            Group {
                if new.count + (c.target?.text.count ?? 0) > 1000 {
                    ScrollView { comparison(diff) }.frame(height: 340)
                } else {
                    comparison(diff)
                }
            }
            .id(new)
            HStack(spacing: 8) {
                Button("Copy") { c.copy() }.buttonStyle(BrandButton())
                Spacer()
                Button("Dismiss") { c.dismiss() }.buttonStyle(BrandButton()).keyboardShortcut(.cancelAction)
                Button { c.accept() } label: {
                    HStack(spacing: 6) { Text("Replace"); Image(systemName: "return").font(.system(size: 11, weight: .bold)).opacity(0.75) }
                }
                .buttonStyle(BrandButton(primary: true)).keyboardShortcut(.defaultAction)
                .accessibilityLabel("Replace")
            }
        }
    }

    private func message(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 17, design: .serif)).foregroundStyle(Brand.ink)
            Text(detail).font(.system(size: 13)).foregroundStyle(Brand.faded)
        }
    }

    private func comparison(_ d: WordDiff) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            MarkedText(pieces: d.new, pen: .highlighter)
                .font(.system(size: 17, design: .serif)).foregroundStyle(Brand.ink).lineSpacing(5)
            MarkedText(pieces: d.old, pen: .strike)
                .font(.system(size: 12.5)).foregroundStyle(Brand.faded).lineSpacing(3)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: Settings

/// The header runs up behind the window's buttons.
@MainActor func settingsWindow(_ c: Controller) -> NSWindow {
    let host = NSHostingController(rootView: SettingsView(c: c))
    host.safeAreaRegions = []
    let w = NSWindow(contentViewController: host)
    w.title = "Polished"
    w.styleMask = [.titled, .closable, .fullSizeContentView]
    w.titlebarAppearsTransparent = true
    w.titleVisibility = .hidden
    w.isMovableByWindowBackground = true
    w.isReleasedWhenClosed = false
    return w
}

struct SettingsView: View {
    @ObservedObject var c: Controller

    var body: some View {
        VStack(spacing: 0) {
            SettingsHeader()
            Form {
                if let problem = Engine.problem {
                    Section { Label(problem, systemImage: "exclamationmark.triangle.fill") }
                }
                if !c.trusted {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Let Polished work in your apps").font(.system(size: 14, weight: .semibold))
                            Text("In Accessibility settings, switch on Polished. If it's already on, remove it from the list and add it again.")
                                .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            Button("Open Accessibility settings") { c.askForAccess() }.buttonStyle(BrandButton(primary: true))
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section("Tone") {
                    TonePicker(style: $c.style)
                }
                Section {
                    Toggle("Check when I pause typing", isOn: $c.live)
                    Toggle("Open at login", isOn: Binding(get: { c.opensAtLogin }, set: { c.opensAtLogin = $0 }))
                }
                if !c.mutedApps.isEmpty {
                    Section("Not checked when you pause typing") {
                        ForEach(c.mutedApps.sorted { $0.value < $1.value }, id: \.key) { id, name in
                            LabeledContent(name) { Button("Check again") { c.mutedApps[id] = nil } }
                        }
                    }
                }
                Section {
                    Text("Your text stays on this Mac. Polished skips password fields, terminals and code editors.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)
        }
        .tint(Brand.action)
        .frame(width: 500)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Every tone at a glance, with the same message rewritten in the chosen one.
struct TonePicker: View {
    @Binding var style: Style

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Grid(horizontalSpacing: 6, verticalSpacing: 6) {
                ForEach(0..<3, id: \.self) { row in
                    GridRow { ForEach(Style.allCases[(row * 3)..<(row * 3 + 3)]) { chip($0) } }
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                Text(style.purpose).font(.system(size: 13)).foregroundStyle(Brand.ink)
                Text(style.sample)
                    .font(.system(size: 15, design: .serif)).foregroundStyle(Brand.ink).lineSpacing(3)
                    .lineLimit(2, reservesSpace: true)
                Text(Style.sampleDraft).strikethrough(color: Brand.redPen)
                    .font(.system(size: 12)).foregroundStyle(Brand.faded)
                    .lineLimit(2, reservesSpace: true)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(style.purpose) Example: \(style.sample)")
        }
        .padding(.vertical, 6)
    }

    private func chip(_ s: Style) -> some View {
        Button { style = s } label: {
            Text(s.title)
                .font(.system(size: 13, weight: s == style ? .semibold : .medium))
                .foregroundStyle(s == style ? Brand.onAction : Brand.ink)
                .frame(maxWidth: .infinity, minHeight: 30)
                .background(s == style ? Brand.action : Brand.line.opacity(0.6),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(s == style ? .isSelected : [])
    }
}

struct SettingsHeader: View {
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 14) {
                Text("Write it your way.\nSend it polished.")
                    .font(.system(size: 26, weight: .semibold, design: .serif))
                    .foregroundStyle(Brand.cordovan)
                    .fixedSize()
                HStack(spacing: 5) {
                    Key(name: "⌃"); Key(name: "⌥"); Key(name: "P")
                    Text("in any app").font(.system(size: 13, weight: .medium)).foregroundStyle(Brand.cordovan).padding(.leading, 4)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Press Control, Option, P in any app")
            }
            Spacer()
        }
        .padding(.leading, 28)
        .frame(height: 176)
        .background(alignment: .trailing) {
            GlossyComma().frame(width: 230, height: 230)
                .shadow(color: Color(hex: 0x8A3B00).opacity(0.5), radius: 12, y: 10)
                .offset(x: 14, y: 22)
        }
        .background(LinearGradient(colors: [Color(hex: 0xFFCB45), Color(hex: 0xFFA60A)], startPoint: .top, endPoint: .bottom))
        .clipped()
    }
}
