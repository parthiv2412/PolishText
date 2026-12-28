import AppKit
import ApplicationServices
import Carbon.HIToolbox

/// A piece of text in another app, and how to find it again.
struct Target {
    enum Locator {
        case range(AXUIElement, NSRange)   // ordinary text fields
        case marker(AXUIElement, CFTypeRef)  // web views, such as Mail's composer
        case copied                          // apps that expose no text: the current selection
    }
    let pid: pid_t
    let bundleID: String
    let appName: String
    let text: String
    let locator: Locator
    /// Where to show the badge or card, in AppKit screen coordinates.
    let anchor: CGRect
}

enum AccessError: LocalizedError {
    case nothing, secure, changed, cannotSelect
    var errorDescription: String? {
        switch self {
        case .nothing: return "No text found. Click into a text field, or select the text, and try again."
        case .secure: return "Polished doesn't read password fields."
        case .changed: return "The text changed, so nothing was replaced. The suggestion is on your clipboard."
        case .cannotSelect:
            return "This app doesn't allow direct replacement. The suggestion is on your clipboard: paste it with ⌘V."
        }
    }
}

/// Reads and replaces text through the macOS Accessibility API. Call it off the main thread.
enum TextAccess {
    static let queue = DispatchQueue(label: "polished.text-access", qos: .userInitiated)

    static func run<T>(_ work: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { c in
            queue.async { c.resume(with: Result(catching: work)) }
        }
    }

    // MARK: Reading

    /// `live` is the automatic check: it only looks at editable, non-search fields and never touches the clipboard.
    static func read(pid: pid_t, bundleID: String, appName: String, live: Bool) throws -> Target {
        if IsSecureEventInputEnabled() { throw AccessError.secure }
        enableWebAccessibility(pid, bundleID)

        func target(_ text: String, _ locator: Target.Locator, _ anchor: CGRect?) -> Target {
            Target(pid: pid, bundleID: bundleID, appName: appName, text: text, locator: locator,
                   anchor: anchor ?? mouseAnchor())
        }

        let app = AXUIElementCreateApplication(pid)
        if let el = focusedElement(app, pid, live: live) {
            AXUIElementSetMessagingTimeout(el, 0.5)
            if isCodeOrTerminal(el) { throw AccessError.nothing }
            let subrole: String = attribute(el, kAXSubroleAttribute) ?? ""
            if subrole == kAXSecureTextFieldSubrole { throw AccessError.secure }
            if live && !isWritingField(el, subrole: subrole) { throw AccessError.nothing }

            if let (text, range) = fromRange(el, selectionAllowed: !live) {
                return target(text, .range(el, range), anchor(el, range))
            }
            if let (text, marker) = fromMarkers(el, selectionAllowed: !live) {
                let box: CGRect? = rect(parameterized(el, "AXBoundsForTextMarkerRange", marker))
                return target(text, .marker(el, marker), box.map(flip) ?? frame(el))
            }
        }
        guard !live, let copied = copySelection() else { throw AccessError.nothing }
        return target(copied, .copied, nil)
    }

    private static var lastFound: (pid: pid_t, element: AXUIElement)?
    private static var lastSearch = Date.distantPast

    /// Some Electron apps, such as Claude, have a focused text box but don't report it, so look for it in the window.
    static func focusedElement(_ app: AXUIElement, _ pid: pid_t, live: Bool) -> AXUIElement? {
        if let el: AXUIElement = attribute(app, kAXFocusedUIElementAttribute) { return el }
        func isFocused(_ el: AXUIElement) -> Bool { attribute(el, kAXFocusedAttribute) ?? false }
        if let found = lastFound, found.pid == pid, isFocused(found.element) { return found.element }
        lastFound = nil
        // The automatic check runs twice a second, so it searches less often than that.
        if live, Date().timeIntervalSince(lastSearch) < 1.5 { return nil }
        lastSearch = Date()
        guard let window: AXUIElement = attribute(app, kAXFocusedWindowAttribute) else { return nil }
        // Web pages are near the top of the window, so there is no need to read everything in it.
        var level = [window], visited = 0
        while !level.isEmpty, visited < 400 {
            var next: [AXUIElement] = []
            for el in level {
                visited += 1
                guard attribute(el, kAXRoleAttribute) as String? == "AXWebArea" else {
                    next += attribute(el, kAXChildrenAttribute) ?? []
                    continue
                }
                let query: [String: Any] = [
                    "AXSearchKey": "AXTextFieldSearchKey", "AXDirection": "AXDirectionNext", "AXResultsLimit": 50,
                ]
                let fields = parameterized(el, "AXUIElementsForSearchPredicate", query as CFDictionary) as? [AXUIElement]
                if let field = fields?.first(where: isFocused) {
                    lastFound = (pid, field)
                    return field
                }
            }
            level = next
        }
        return nil
    }

    /// Terminal and code panes inside other apps are left alone, like terminal and code apps.
    private static func isCodeOrTerminal(_ el: AXUIElement) -> Bool {
        let classes: [String] = attribute(el, "AXDOMClassList") ?? []
        return classes.contains { c in ["xterm", "monaco", "inputarea", "cm-content"].contains(where: c.hasPrefix) }
    }

    private static func isWritingField(_ el: AXUIElement, subrole: String) -> Bool {
        let role: String = attribute(el, kAXRoleAttribute) ?? ""
        guard [kAXTextAreaRole, kAXTextFieldRole, kAXComboBoxRole, "AXWebArea"].contains(role),
            subrole != kAXSearchFieldSubrole
        else { return false }
        if role == kAXTextFieldRole || role == kAXComboBoxRole {
            let label = [kAXDescriptionAttribute, kAXIdentifierAttribute, kAXPlaceholderValueAttribute]
                .compactMap { attribute(el, $0) as String? }.joined(separator: " ").lowercased()
            if ["search", "address", "url", "location"].contains(where: label.contains) { return false }
        }
        if let n: Int = attribute(el, kAXNumberOfCharactersAttribute), n > 50_000 { return false }
        var settable: DarwinBoolean = false
        AXUIElementIsAttributeSettable(el, kAXValueAttribute as CFString, &settable)
        return settable.boolValue
    }

    private static func fromRange(_ el: AXUIElement, selectionAllowed: Bool) -> (String, NSRange)? {
        guard let value: String = attribute(el, kAXValueAttribute), let selected = selectedRange(el) else { return nil }
        let all = value as NSString
        guard selected.location >= 0, selected.location != NSNotFound, NSMaxRange(selected) <= all.length else {
            return nil
        }
        if selected.length > 0 {
            guard selectionAllowed else { return nil }
            let r = trimmed(selected, in: all)
            return r.length > 0 ? (all.substring(with: r), r) : nil
        }
        return paragraph(in: all, at: selected.location)
    }

    /// The paragraph at the caret or, when the caret is on a blank line, the one before it.
    static func paragraph(in all: NSString, at caret: Int) -> (String, NSRange)? {
        var at = min(caret, all.length)
        while true {
            let r = trimmed(all.paragraphRange(for: NSRange(location: at, length: 0)), in: all)
            if r.length > 0 { return (all.substring(with: r), r) }
            let start = all.paragraphRange(for: NSRange(location: at, length: 0)).location
            guard start > 0 else { return nil }
            at = start - 1
        }
    }

    private static func trimmed(_ r: NSRange, in s: NSString) -> NSRange {
        let blank = CharacterSet.whitespacesAndNewlines
        func isBlank(_ i: Int) -> Bool { UnicodeScalar(s.character(at: i)).map(blank.contains) ?? false }
        var a = r.location, b = NSMaxRange(r)
        while a < b, isBlank(a) { a += 1 }
        while b > a, isBlank(b - 1) { b -= 1 }
        return NSRange(location: a, length: b - a)
    }

    private static func fromMarkers(_ el: AXUIElement, selectionAllowed: Bool) -> (String, CFTypeRef)? {
        guard let selected = raw(el, "AXSelectedTextMarkerRange") else { return nil }
        if let s = markerString(el, selected), !blank(s) { return selectionAllowed ? (s, selected) : nil }
        guard let caret = parameterized(el, "AXStartTextMarkerForTextMarkerRange", selected),
            let para = parameterized(el, "AXParagraphTextMarkerRangeForTextMarker", caret),
            let s = markerString(el, para), !blank(s)
        else { return nil }
        return (s, para)
    }

    private static func blank(_ s: String) -> Bool { s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private static func markerString(_ el: AXUIElement, _ range: CFTypeRef) -> String? {
        parameterized(el, "AXStringForTextMarkerRange", range) as? String
    }

    // MARK: Replacing

    /// Selects the original text, checks that the selection really is that text, and only then pastes over it.
    static func replace(_ target: Target, with new: String) throws {
        waitForModifierRelease()
        switch target.locator {
        case .range(let el, let range):
            guard let value: String = attribute(el, kAXValueAttribute) else { throw AccessError.cannotSelect }
            let all = value as NSString
            guard NSMaxRange(range) <= all.length, same(all.substring(with: range), target.text) else {
                throw AccessError.changed
            }
            let before = selectedRange(el)
            if before != range { select(el, range) }
            guard selectionMatches(el, target.text) else {
                if let before { select(el, before) }
                throw AccessError.cannotSelect
            }
        case .marker(let el, let range):
            let before = raw(el, "AXSelectedTextMarkerRange")
            AXUIElementSetAttributeValue(el, "AXSelectedTextMarkerRange" as CFString, range)
            usleep(80_000)
            guard let now = raw(el, "AXSelectedTextMarkerRange"), let s = markerString(el, now),
                same(s, target.text)
            else {
                if let before { AXUIElementSetAttributeValue(el, "AXSelectedTextMarkerRange" as CFString, before) }
                throw AccessError.cannotSelect
            }
        case .copied:
            guard let now = copySelection(), same(now, target.text) else { throw AccessError.changed }
        }
        paste(new)
    }

    private static func selectionMatches(_ el: AXUIElement, _ text: String) -> Bool {
        for _ in 0..<5 {
            usleep(40_000)
            if let s: String = attribute(el, kAXSelectedTextAttribute), same(s, text) { return true }
        }
        return false
    }

    /// Web pages use non-breaking spaces and different line endings for the same visible text.
    private static func same(_ a: String, _ b: String) -> Bool {
        func plain(_ s: String) -> String {
            s.replacingOccurrences(of: "\u{00A0}", with: " ").replacingOccurrences(of: "\r\n", with: "\n")
                .trimmingCharacters(in: .newlines)
        }
        return plain(a) == plain(b)
    }

    // MARK: Clipboard

    private static func copySelection() -> String? {
        waitForModifierRelease()
        let board = NSPasteboard.general
        let saved = save(board)
        let count = board.changeCount
        press(kVK_ANSI_C)
        for _ in 0..<20 where board.changeCount == count { usleep(25_000) }
        guard board.changeCount != count else { return nil }
        let text = board.string(forType: .string)
        restore(saved, to: board)
        guard let text, !blank(text) else { return nil }
        return text
    }

    private static func paste(_ text: String) {
        let board = NSPasteboard.general
        let saved = save(board)
        board.clearContents()
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        // Asks clipboard managers not to keep this copy.
        item.setString("", forType: .init("org.nspasteboard.TransientType"))
        board.writeObjects([item])
        let count = board.changeCount
        press(kVK_ANSI_V)
        usleep(500_000)
        if board.changeCount == count { restore(saved, to: board) }
    }

    private static func save(_ board: NSPasteboard) -> [[NSPasteboard.PasteboardType: Data]] {
        (board.pasteboardItems ?? []).map { item in
            Dictionary(uniqueKeysWithValues: item.types.compactMap { t in item.data(forType: t).map { (t, $0) } })
        }
    }

    private static func restore(_ saved: [[NSPasteboard.PasteboardType: Data]], to board: NSPasteboard) {
        board.clearContents()
        board.writeObjects(saved.map { entry in
            let item = NSPasteboardItem()
            for (type, data) in entry { item.setData(data, forType: type) }
            return item
        })
    }

    private static func press(_ key: Int) {
        let source = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(key), keyDown: down)
            e?.flags = .maskCommand
            e?.post(tap: .cghidEventTap)
            usleep(15_000)
        }
    }

    /// The shortcut's own ⌃⌥ keys would otherwise turn ⌘C into ⌃⌥⌘C.
    private static func waitForModifierRelease() {
        let held: CGEventFlags = [.maskControl, .maskAlternate, .maskShift, .maskCommand]
        for _ in 0..<40 {
            if CGEventSource.flagsState(.combinedSessionState).intersection(held).isEmpty { return }
            usleep(25_000)
        }
    }

    // MARK: Accessibility helpers

    private static var enabled = Set<pid_t>()
    private static let chromium = [
        "com.google.Chrome", "com.microsoft.edgemac", "com.brave.Browser", "company.thebrowser.",
        "com.vivaldi.Vivaldi", "com.operasoftware.Opera", "org.chromium.Chromium",
    ]

    /// Chrome-based browsers and Electron apps only expose their text once an assistive app asks for it.
    private static func enableWebAccessibility(_ pid: pid_t, _ bundleID: String) {
        guard enabled.insert(pid).inserted else { return }
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        if chromium.contains(where: bundleID.hasPrefix) {
            AXUIElementSetAttributeValue(app, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        }
    }

    private static func raw(_ el: AXUIElement, _ name: String) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyAttributeValue(el, name as CFString, &v) == .success ? v : nil
    }

    private static func attribute<T>(_ el: AXUIElement, _ name: String) -> T? { raw(el, name) as? T }

    private static func attribute(_ el: AXUIElement, _ name: String) -> AXUIElement? {
        guard let v = raw(el, name), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        return (v as! AXUIElement)
    }

    private static func parameterized(_ el: AXUIElement, _ name: String, _ p: CFTypeRef) -> CFTypeRef? {
        var v: CFTypeRef?
        return AXUIElementCopyParameterizedAttributeValue(el, name as CFString, p, &v) == .success ? v : nil
    }

    private static func axValue(_ v: CFTypeRef?) -> AXValue? {
        guard let v, CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
        return (v as! AXValue)
    }

    private static func rect(_ v: CFTypeRef?) -> CGRect? {
        var r = CGRect.zero
        guard let a = axValue(v), AXValueGetValue(a, .cgRect, &r), r.height > 0 else { return nil }
        return r
    }

    private static func selectedRange(_ el: AXUIElement) -> NSRange? {
        var r = CFRange()
        guard let a = axValue(raw(el, kAXSelectedTextRangeAttribute)), AXValueGetValue(a, .cfRange, &r) else { return nil }
        return NSRange(location: r.location, length: r.length)
    }

    private static func select(_ el: AXUIElement, _ range: NSRange) {
        var r = CFRange(location: range.location, length: range.length)
        guard let v = AXValueCreate(.cfRange, &r) else { return }
        AXUIElementSetAttributeValue(el, kAXSelectedTextRangeAttribute as CFString, v)
    }

    // MARK: Geometry

    private static func anchor(_ el: AXUIElement, _ range: NSRange) -> CGRect? {
        let field = frame(el)
        // In a chat box, sit at the field's corner. In a tall document, sit by the paragraph.
        if let field, field.height < 160 { return field }
        var r = CFRange(location: range.location, length: range.length)
        if let v = AXValueCreate(.cfRange, &r),
            let box = rect(parameterized(el, kAXBoundsForRangeParameterizedAttribute, v)).map(flip)
        {
            guard let field else { return box }
            let visible = box.intersection(field)
            if !visible.isNull, visible.height > 0 { return visible }
        }
        return field
    }

    private static func frame(_ el: AXUIElement) -> CGRect? {
        var p = CGPoint.zero, s = CGSize.zero
        guard let pv = axValue(raw(el, kAXPositionAttribute)), let sv = axValue(raw(el, kAXSizeAttribute)),
            AXValueGetValue(pv, .cgPoint, &p), AXValueGetValue(sv, .cgSize, &s), s.width > 0, s.height > 0
        else { return nil }
        return flip(CGRect(origin: p, size: s))
    }

    /// Accessibility measures from the top of the main screen, AppKit from the bottom.
    private static func flip(_ r: CGRect) -> CGRect {
        let height = CGDisplayBounds(CGMainDisplayID()).height
        return CGRect(x: r.minX, y: height - r.maxY, width: r.width, height: r.height)
    }

    private static func mouseAnchor() -> CGRect {
        CGRect(origin: NSEvent.mouseLocation, size: CGSize(width: 1, height: 1))
    }
}
