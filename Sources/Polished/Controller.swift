import AppKit
import ServiceManagement
import SwiftUI

@MainActor
final class Controller: ObservableObject {
    enum Phase: Equatable { case working, ready(String), clean, failed(String) }

    @Published var phase: Phase = .working
    @Published var target: Target?
    @Published var trusted = AXIsProcessTrusted()
    @Published var live = UserDefaults.standard.object(forKey: "live") as? Bool ?? true {
        didSet { UserDefaults.standard.set(live, forKey: "live"); if !live { reset() } }
    }
    @Published var style = Style(rawValue: UserDefaults.standard.string(forKey: "style") ?? "") ?? .professional {
        didSet {
            guard style != oldValue else { return }
            UserDefaults.standard.set(style.rawValue, forKey: "style")
            settled.removeAll()
            if card.isVisible, let target { polish(target) } else { reset() }
        }
    }
    @Published var mutedApps = UserDefaults.standard.dictionary(forKey: "muted") as? [String: String] ?? [:] {
        didSet { UserDefaults.standard.set(mutedApps, forKey: "muted"); reset() }
    }

    /// Terminals, code editors and password managers: never read, not even with the shortcut.
    private let blocked = [
        "com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.", "com.mitchellh.ghostty", "net.kovidgoyal.kitty",
        "org.alacritty", "com.apple.dt.Xcode", "com.microsoft.VSCode", "com.todesktop.", "com.jetbrains.",
        "com.sublimetext.", "dev.zed.", "com.apple.keychainaccess", "com.apple.Passwords", "com.1password.",
        "com.agilebits.", "com.bitwarden.", "com.lastpass.", "com.dashlane.",
    ]

    private lazy var badge = BadgePanel { [weak self] in self?.openFromBadge() }
    private lazy var card = CardPanel(controller: self)
    private var job: Task<Void, Never>?
    private var reading = false
    private var watched: Target?
    private var changedAt = Date.distantPast
    private var checked = false
    /// Text that was accepted, dismissed or already fine, so it isn't flagged again.
    private var settled = Set<String>()
    private var cache: [String: String] = [:]

    func start() {
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
    }

    var frontApp: (id: String, name: String)? {
        guard let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier,
            id != Bundle.main.bundleIdentifier
        else { return nil }
        return (id, app.localizedName ?? id)
    }

    private func isBlocked(_ id: String) -> Bool { blocked.contains(where: id.hasPrefix) }

    // MARK: Automatic checking

    private func tick() {
        let now = AXIsProcessTrusted()
        if now != trusted { trusted = now }
        guard live, trusted, !reading, !card.isVisible, Engine.problem == nil else { return }
        guard let app = NSWorkspace.shared.frontmostApplication, let front = frontApp,
            mutedApps[front.id] == nil, !isBlocked(front.id)
        else { return reset() }
        reading = true
        let pid = app.processIdentifier
        Task {
            let found = try? await TextAccess.run {
                try TextAccess.read(pid: pid, bundleID: front.id, appName: front.name, live: true)
            }
            reading = false
            guard live, !card.isVisible else { return }
            if let found, NSWorkspace.shared.frontmostApplication?.processIdentifier == pid { observe(found) } else { reset() }
        }
    }

    private func observe(_ found: Target) {
        guard found.text == watched?.text, found.pid == watched?.pid else {
            reset()
            watched = found
            changedAt = Date()
            return
        }
        watched = found
        badge.move(to: found.anchor)
        let words = found.text.split(whereSeparator: \.isWhitespace).count
        guard !checked, Date().timeIntervalSince(changedAt) > 1.0, words >= 3, found.text.count <= 3000,
            !settled.contains(found.text)
        else { return }
        checked = true
        job = Task {
            guard let result = try? await suggestion(for: found.text), !Task.isCancelled, !card.isVisible,
                let current = watched, current.text == found.text
            else { return }
            if result == found.text {
                settled.insert(found.text)
                badge.show(0, at: current.anchor)
            } else {
                badge.show(WordDiff(found.text, result).count, at: current.anchor)
            }
        }
    }

    private func reset() {
        job?.cancel()
        job = nil
        watched = nil
        checked = false
        badge.orderOut(nil)
    }

    private func suggestion(for text: String) async throws -> String {
        let key = style.rawValue + "\n" + text
        if let hit = cache[key] { return hit }
        let result = try await Engine.rewrite(text, style: style)
        if cache.count > 200 { cache.removeAll() }
        cache[key] = result
        return result
    }

    // MARK: Card

    private func openFromBadge() {
        guard let watched else { return }
        badge.orderOut(nil)
        polish(watched)
    }

    /// The keyboard shortcut: the selected text or, with no selection, the paragraph at the caret.
    func polishNow() {
        if card.isVisible { return card.close() }
        guard AXIsProcessTrusted() else { return AppDelegate.shared.showSettings() }
        guard let app = NSWorkspace.shared.frontmostApplication, let front = frontApp else { return }
        reset()
        guard !isBlocked(front.id) else {
            return show(.failed("Polished is off in \(front.name), because it's a terminal, code editor or password app."))
        }
        let pid = app.processIdentifier
        Task {
            do {
                let found = try await TextAccess.run {
                    try TextAccess.read(pid: pid, bundleID: front.id, appName: front.name, live: false)
                }
                guard found.text.count <= 12_000 else {
                    return show(.failed("That's too much text at once. Select a shorter part."))
                }
                polish(found)
            } catch { show(.failed(error.localizedDescription)) }
        }
    }

    private func show(_ p: Phase) {
        target = nil
        phase = p
        card.present(at: nil)
    }

    private func polish(_ t: Target) {
        job?.cancel()
        target = t
        phase = .working
        card.present(at: t.anchor)
        job = Task {
            do {
                let result = try await suggestion(for: t.text)
                guard !Task.isCancelled else { return }
                phase = result == t.text ? .clean : .ready(result)
            } catch {
                guard !Task.isCancelled else { return }
                phase = .failed(error.localizedDescription)
            }
            card.fit()
        }
    }

    func accept() {
        guard case .ready(let new) = phase, let t = target else { return }
        settled.formUnion([t.text, new])
        new.split(separator: "\n").forEach { settled.insert(String($0)) }
        card.close()
        Task {
            do {
                // Give the keyboard focus back to the app before typing into it.
                if NSWorkspace.shared.frontmostApplication?.processIdentifier != t.pid {
                    NSRunningApplication(processIdentifier: t.pid)?.activate()
                    try await Task.sleep(for: .milliseconds(250))
                }
                try await Task.sleep(for: .milliseconds(150))
                guard NSWorkspace.shared.frontmostApplication?.processIdentifier == t.pid else {
                    throw AccessError.changed
                }
                try await TextAccess.run { try TextAccess.replace(t, with: new) }
            } catch {
                put(new)
                show(.failed(error.localizedDescription))
            }
        }
    }

    func copy() {
        guard case .ready(let new) = phase else { return }
        put(new)
        dismiss()
    }

    func dismiss() {
        if let target { settled.insert(target.text) }
        card.close()
    }

    func cardClosed() { job?.cancel(); reset() }

    private func put(_ s: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
    }

    // MARK: Settings

    var opensAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            do { try newValue ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
            catch { NSLog("Polished: open at login: \(error)") }
        }
    }

    func askForAccess() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
