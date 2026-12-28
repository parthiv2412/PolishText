import AppKit
import Carbon.HIToolbox
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static let shared = AppDelegate()
    @MainActor private lazy var controller = Controller()
    private var item: NSStatusItem?
    private var window: NSWindow?

    @MainActor func applicationDidFinishLaunching(_ n: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = menuBarIcon()
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        self.item = item
        registerHotKey()
        controller.start()
        if !AXIsProcessTrusted() || !UserDefaults.standard.bool(forKey: "welcomed") {
            UserDefaults.standard.set(true, forKey: "welcomed")
            showSettings()
        }
    }

    @MainActor func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }

    @MainActor func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, key: String = "", on: Bool? = nil) {
            let i = menu.addItem(withTitle: title, action: action, keyEquivalent: key)
            i.target = self
            if key == "p" { i.keyEquivalentModifierMask = [.control, .option] }
            if let on { i.state = on ? .on : .off }
        }
        if !controller.trusted { add("Finish Setup…", #selector(showSettings)) ; menu.addItem(.separator()) }
        add("Polish Text", #selector(polish), key: "p")
        let tones = NSMenu()
        for style in Style.allCases {
            if style == .fixOnly { tones.addItem(.separator()) }
            let i = tones.addItem(withTitle: style.title, action: #selector(chooseTone), keyEquivalent: "")
            i.target = self
            i.representedObject = style.rawValue
            i.state = controller.style == style ? .on : .off
        }
        menu.addItem(withTitle: "Tone", action: nil, keyEquivalent: "").submenu = tones
        menu.addItem(.separator())
        add("Check Automatically", #selector(toggleLive), on: controller.live)
        if let app = controller.frontApp {
            add("Check in \(app.name)", #selector(toggleApp), on: controller.mutedApps[app.id] == nil)
        }
        menu.addItem(.separator())
        add("Settings…", #selector(showSettings), key: ",")
        add("Quit Polished", #selector(quit), key: "q")
    }

    @MainActor @objc private func polish() {
        // Let the menu close, so the user's app has the keyboard again.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.controller.polishNow() }
    }
    @MainActor @objc private func chooseTone(_ item: NSMenuItem) {
        if let style = (item.representedObject as? String).flatMap(Style.init) { controller.style = style }
    }
    @MainActor @objc private func toggleLive() { controller.live.toggle() }
    @MainActor @objc private func toggleApp() {
        guard let app = controller.frontApp else { return }
        controller.mutedApps[app.id] = controller.mutedApps[app.id] == nil ? app.name : nil
    }
    @objc private func quit() { NSApp.terminate(nil) }

    @MainActor @objc func showSettings() {
        if window == nil {
            let w = settingsWindow(controller)
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    private func registerHotKey() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            MainActor.assumeIsolated { AppDelegate.shared.controller.polishNow() }
            return noErr
        }, 1, &spec, nil, nil)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_P), UInt32(controlKey | optionKey), EventHotKeyID(signature: 0x504C_5348, id: 1),
            GetApplicationEventTarget(), 0, &ref)
        if status != noErr { NSLog("Polished: the shortcut ⌃⌥P is taken by another app (\(status))") }
    }
}

// `Polished --check "some text"` prints the suggestions without starting the app.
if CommandLine.arguments.dropFirst().first == "--check" {
    for text in CommandLine.arguments.dropFirst(2) {
        for style in Style.allCases {
            do { print("\(style.title): \(try await Engine.rewrite(text, style: style))") }
            catch { print("\(style.title): [\(error.localizedDescription)]") }
        }
        print("---")
    }
} else {
    NSApplication.shared.setActivationPolicy(.accessory)
    NSApplication.shared.delegate = AppDelegate.shared
    NSApplication.shared.run()
}
