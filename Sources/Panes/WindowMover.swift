import AppKit
import ApplicationServices

/// Moves the focused window of the frontmost app through the Accessibility API.
/// Accessibility uses a top-left origin (y down from the top of the main display); AppKit screens use
/// bottom-left — `toAX` / `fromAX` convert between them.
@MainActor
final class WindowMover {
    private struct Entry { let window: AXUIElement; let frame: CGRect } // frames in AppKit coordinates
    private var undoStack: [Entry] = []
    private var redoStack: [Entry] = []
    var onMove: ((CGRect) -> Void)?   // called with the target frame (AppKit coordinates), for the preview

    static var isTrusted: Bool { AXIsProcessTrusted() }

    /// Shows macOS's own "allow Accessibility" prompt (the user approves it in System Settings).
    static func requestTrust() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    // MARK: Coordinates

    private static var mainHeight: CGFloat { NSScreen.screens.first?.frame.height ?? 0 }
    static func toAX(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: mainHeight - r.maxY, width: r.width, height: r.height) }
    static func fromAX(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: mainHeight - r.maxY, width: r.width, height: r.height) }

    // MARK: AX helpers

    private func focusedWindow() -> AXUIElement? {
        guard let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != getpid() else { return nil }
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, kAXFocusedWindowAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private func frame(of w: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?, sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(w, kAXPositionAttribute as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(w, kAXSizeAttribute as CFString, &sizeRef) == .success,
              let posRef, let sizeRef else { return nil }
        var p = CGPoint.zero, s = CGSize.zero
        AXValueGetValue(posRef as! AXValue, .cgPoint, &p)
        AXValueGetValue(sizeRef as! AXValue, .cgSize, &s)
        return Self.fromAX(CGRect(origin: p, size: s))
    }

    private func setFrame(_ w: AXUIElement, _ f: CGRect) {
        let ax = Self.toAX(f)
        var p = ax.origin, s = ax.size
        guard let pos = AXValueCreate(.cgPoint, &p), let size = AXValueCreate(.cgSize, &s) else { return }
        // Size, position, size again: apps that clamp their size against the current screen edge
        // otherwise end up the wrong size after moving.
        AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, size)
        AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, pos)
        AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, size)
    }

    private func screen(for f: CGRect) -> NSScreen? {
        let center = CGPoint(x: f.midX, y: f.midY)
        return NSScreen.screens.first { $0.frame.contains(center) }
            ?? NSScreen.screens.max { $0.frame.intersection(f).width * $0.frame.intersection(f).height
                                    < $1.frame.intersection(f).width * $1.frame.intersection(f).height }
    }

    // MARK: Actions

    /// Returns false (and beeps) when there is no window to move.
    @discardableResult
    func perform(_ action: Action) -> Bool {
        switch action {
        case .UndoLastMove: return step(from: &undoStack, to: &redoStack)
        case .RedoLastMove: return step(from: &redoStack, to: &undoStack)
        default: break
        }
        guard Self.isTrusted else { Self.requestTrust(); return false }
        guard let w = focusedWindow(), let current = frame(of: w), let scr = screen(for: current) else {
            NSSound.beep(); return false
        }
        let target: CGRect?
        switch action {
        case .MoveToNextDisplay, .MoveToPreviousDisplay:
            let screens = NSScreen.screens.sorted { $0.frame.minX < $1.frame.minX }
            guard screens.count > 1, let i = screens.firstIndex(of: scr) else { NSSound.beep(); return false }
            let j = (i + (action == .MoveToNextDisplay ? 1 : screens.count - 1)) % screens.count
            target = Layout.move(current, from: scr.visibleFrame, to: screens[j].visibleFrame)
        default:
            target = Layout.target(action, window: current, screen: scr.visibleFrame)
        }
        guard let target, !Layout.close(target, current) || action == .MoveToCenter else { return true }
        undoStack.append(Entry(window: w, frame: current))
        if undoStack.count > 30 { undoStack.removeFirst() }
        redoStack.removeAll()
        setFrame(w, target)
        onMove?(target)
        return true
    }

    private func step(from: inout [Entry], to: inout [Entry]) -> Bool {
        guard let e = from.popLast(), let now = frame(of: e.window) else { NSSound.beep(); return false }
        to.append(Entry(window: e.window, frame: now))
        setFrame(e.window, e.frame)
        onMove?(e.frame)
        return true
    }
}
