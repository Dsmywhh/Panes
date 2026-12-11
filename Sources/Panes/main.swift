import AppKit
import ServiceManagement
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let mover = WindowMover()
    let preview = SnapPreview()
    let hotKeys = HotKeyCenter()
    var statusItem: NSStatusItem!
    var bindings: [Action: String] = [:]
    var source = ""
    var failed: [Action] = []      // shortcuts another app already owns

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = MenuBarIcon.image
        statusItem.button?.setAccessibilityLabel("Panes")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        mover.onMove = { [weak self] f in self?.preview.flash(f) }
        reloadShortcuts()
        if !WindowMover.isTrusted { WindowMover.requestTrust() }
    }

    func reloadShortcuts() {
        hotKeys.removeAll()
        (bindings, source) = ShortcutStore.load()
        failed = []
        for (i, action) in Action.allCases.enumerated() {
            guard let text = bindings[action], let s = Shortcut(text) else { continue }
            if !hotKeys.register(id: UInt32(i + 1), s, action: { [weak self] in
                MainActor.assumeIsolated { _ = self?.mover.perform(action) }
            }) { failed.append(action) }
        }
    }

    // Rebuilt every time it opens.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if !WindowMover.isTrusted {
            let warn = NSMenuItem(title: "⚠︎ 需要“辅助功能”权限才能移动窗口…", action: #selector(openAccessibility), keyEquivalent: "")
            warn.target = self
            menu.addItem(warn)
            menu.addItem(.separator())
        }
        for group in Action.groups {
            for action in group {
                let item = NSMenuItem(title: action.title, action: #selector(run(_:)), keyEquivalent: "")
                item.representedObject = action.rawValue
                item.target = self
                if let text = bindings[action], let s = Shortcut(text) {
                    item.keyEquivalent = s.keyEquivalent
                    item.keyEquivalentModifierMask = s.modifierFlags
                }
                if failed.contains(action) { item.title += "（快捷键被其他 App 占用）" }
                menu.addItem(item)
            }
            menu.addItem(.separator())
        }
        let previewItem = NSMenuItem(title: "移动时显示玻璃预览", action: #selector(togglePreview), keyEquivalent: "")
        previewItem.state = SnapPreview.enabled ? .on : .off
        previewItem.target = self
        menu.addItem(previewItem)
        let edit = NSMenuItem(title: "编辑快捷键…", action: #selector(editShortcuts), keyEquivalent: "")
        edit.target = self
        menu.addItem(edit)
        let reload = NSMenuItem(title: "重新载入快捷键", action: #selector(reloadFromMenu), keyEquivalent: "")
        reload.target = self
        menu.addItem(reload)
        let login = NSMenuItem(title: "开机自动启动", action: #selector(toggleLogin), keyEquivalent: "")
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        login.target = self
        menu.addItem(login)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "退出 Panes", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc func run(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let a = Action(rawValue: raw) else { return }
        // Let the menu close and focus return to the previous app first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.mover.perform(a) }
    }
    @objc func togglePreview() { SnapPreview.enabled.toggle() }
    @objc func editShortcuts() { NSWorkspace.shared.open(ShortcutStore.file) }
    @objc func reloadFromMenu() { reloadShortcuts() }
    @objc func openAccessibility() {
        WindowMover.requestTrust()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
    @objc func toggleLogin() {
        if SMAppService.mainApp.status == .enabled { try? SMAppService.mainApp.unregister() }
        else { try? SMAppService.mainApp.register() }
    }
}

/// Menu-bar icon: a window split into two panes, the left one filled. Template image.
enum MenuBarIcon {
    static func draw(size: CGFloat) -> NSImage {
        let img = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
            let u = size / 18
            NSColor.black.set()
            let outer = NSBezierPath(roundedRect: NSRect(x: 1.75 * u, y: 3.25 * u, width: 14.5 * u, height: 11.5 * u),
                                     xRadius: 2.6 * u, yRadius: 2.6 * u)
            outer.lineWidth = 1.5 * u
            outer.stroke()
            // Same layout as the app icon: a left half and two right quarters.
            NSBezierPath(roundedRect: NSRect(x: 3.7 * u, y: 5.2 * u, width: 4.9 * u, height: 7.6 * u),
                         xRadius: 1.1 * u, yRadius: 1.1 * u).fill()
            NSBezierPath(roundedRect: NSRect(x: 9.8 * u, y: 9.6 * u, width: 4.5 * u, height: 3.2 * u),
                         xRadius: 0.9 * u, yRadius: 0.9 * u).fill()
            NSBezierPath(roundedRect: NSRect(x: 9.8 * u, y: 5.2 * u, width: 4.5 * u, height: 3.2 * u),
                         xRadius: 0.9 * u, yRadius: 0.9 * u).fill()
            return true
        }
        img.isTemplate = true
        return img
    }
    static let image = draw(size: 18)
}

// MARK: - Command-line helpers

let args = CommandLine.arguments
if args.contains("--register-login-item") {
    do { try SMAppService.mainApp.register(); print("login item: enabled") } catch { print("login item FAILED: \(error)") }
    exit(0)
}
if args.contains("--selftest") {
    MainActor.assumeIsolated { SelfTest.run() }
    exit(0)
}
if let i = args.firstIndex(of: "--readme-image"), i + 1 < args.count {
    MainActor.assumeIsolated {
        let panel = NSHostingView(rootView: DemoDesktop())
        panel.frame.size = DemoDesktop.size
        Showcase.render(.init(
            title: "Panes",
            tagline: "Snap windows into halves, corners and thirds with one keystroke.",
            bullets: ["Halves, quarters, thirds, full screen, center",
                      "Press again to cycle width: ½ → ⅔ → ⅓",
                      "Move windows between displays",
                      "Imports your Spectacle shortcuts",
                      "Liquid Glass snap preview · native on Apple silicon"],
            colors: (NSColor(red: 0.76, green: 0.09, blue: 0.36, alpha: 1), NSColor(red: 1.0, green: 0.64, blue: 0.30, alpha: 1)),
            icon: NSImage(contentsOfFile: "Icon/icon_1024.png") ?? NSApp.applicationIconImage,
            panel: panel), to: args[i + 1])
    }
    exit(0)
}
if let i = args.firstIndex(of: "--menubar-icon"), i + 1 < args.count {
    MainActor.assumeIsolated { SelfTest.menubarIcon(to: args[i + 1]) }
    exit(0)
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

@MainActor
enum SelfTest {
    /// Window maths and shortcut parsing — no windows are touched.
    static func run() {
        var fails = 0
        func check(_ ok: Bool, _ msg: String) { print((ok ? "  ok   " : "  FAIL ") + msg); if !ok { fails += 1 } }
        let s = CGRect(x: 0, y: 0, width: 1512, height: 944) // a 14" MacBook visible frame
        let w = CGRect(x: 200, y: 200, width: 800, height: 500)
        func t(_ a: Action, _ win: CGRect = w) -> CGRect { Layout.target(a, window: win, screen: s)! }

        let left = t(.MoveToLeftHalf)
        check(left == CGRect(x: 0, y: 0, width: 756, height: 944), "left half \(left)")
        let left2 = t(.MoveToLeftHalf, left)
        check(left2 == CGRect(x: 0, y: 0, width: 1008, height: 944), "pressing again → 2/3 \(left2)")
        let left3 = t(.MoveToLeftHalf, left2)
        check(left3 == CGRect(x: 0, y: 0, width: 504, height: 944), "and again → 1/3 \(left3)")
        check(t(.MoveToLeftHalf, left3) == left, "and again → back to 1/2")
        check(t(.MoveToRightHalf) == CGRect(x: 756, y: 0, width: 756, height: 944), "right half")
        check(t(.MoveToTopHalf) == CGRect(x: 0, y: 472, width: 1512, height: 472), "top half (y up)")
        check(t(.MoveToBottomHalf) == CGRect(x: 0, y: 0, width: 1512, height: 472), "bottom half")
        check(t(.MoveToUpperRight) == CGRect(x: 756, y: 472, width: 756, height: 472), "upper right quarter")
        check(t(.MoveToLowerLeft) == CGRect(x: 0, y: 0, width: 756, height: 472), "lower left quarter")
        check(t(.MoveToFullscreen) == s, "fullscreen = visible frame")
        check(t(.MoveToCenter) == CGRect(x: 356, y: 222, width: 800, height: 500), "center keeps size")
        let third1 = t(.MoveToNextThird)
        check(third1 == CGRect(x: 0, y: 0, width: 504, height: 944) && t(.MoveToNextThird, third1).minX == 504,
              "thirds step left → middle")
        check(t(.MakeLarger).width > w.width && t(.MakeSmaller).width < w.width, "larger / smaller")
        let big = CGRect(x: 0, y: 0, width: 1512, height: 944)
        check(s.contains(t(.MakeLarger, big)), "larger never leaves the screen")

        // Second display to the right, different size.
        let s2 = CGRect(x: 1512, y: 0, width: 2560, height: 1415)
        let moved = Layout.move(left, from: s, to: s2)
        check(moved == CGRect(x: 1512, y: 0, width: 1280, height: 1415), "next display keeps the left half \(moved)")

        // Coordinates: AppKit (y up) ↔ Accessibility (y down).
        let mainH = NSScreen.screens.first?.frame.height ?? 0
        let r = CGRect(x: 10, y: 20, width: 300, height: 200)
        check(WindowMover.fromAX(WindowMover.toAX(r)) == r && WindowMover.toAX(r).minY == mainH - 220,
              "AppKit ↔ AX coordinates round-trip")

        // Your Spectacle shortcuts parse.
        for text in ["cmd+left", "alt+cmd+f", "ctrl+alt+cmd+right", "shift+cmd+left", "cmd+down"] {
            check(Shortcut(text) != nil, "parses \"\(text)\"")
        }
        check(Shortcut("left") == nil && Shortcut("cmd+bogus") == nil, "rejects no-modifier / unknown keys")
        if let data = try? Data(contentsOf: ShortcutStore.spectacleFile), let map = ShortcutStore.decode(data) {
            check(map.values.allSatisfy { Shortcut($0) != nil }, "all \(map.count) Spectacle shortcuts on this Mac are understood")
        }
        print(fails == 0 ? "PASS" : "FAIL (\(fails))")
    }

    static func menubarIcon(to path: String) {
        let big = MenuBarIcon.draw(size: 144)
        let out = NSImage(size: NSSize(width: 220, height: 176), flipped: false) { r in
            NSColor(white: 0.15, alpha: 1).setFill(); r.fill()
            for (img, rect) in [(big, NSRect(x: 16, y: 16, width: 144, height: 144)),
                                (MenuBarIcon.draw(size: 18), NSRect(x: 184, y: 16, width: 18, height: 18))] {
                let tinted = NSImage(size: img.size, flipped: false) { ir in
                    img.draw(in: ir); NSColor.white.set(); ir.fill(using: .sourceAtop); return true
                }
                tinted.draw(in: rect)
            }
            return true
        }
        if let tiff = out.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: path))
        }
    }
}
