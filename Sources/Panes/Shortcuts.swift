import AppKit
import Carbon

/// A key combination in Spectacle's text form, e.g. "ctrl+alt+cmd+right" or "alt+cmd+f".
struct Shortcut: Equatable {
    let keyCode: UInt32
    let carbonModifiers: UInt32
    let modifierFlags: NSEvent.ModifierFlags
    let keyEquivalent: String   // for showing it in the menu
    let text: String

    private static let keys: [String: (code: Int, equivalent: String)] = {
        var k: [String: (Int, String)] = [
            "left": (kVK_LeftArrow, String(UnicodeScalar(NSLeftArrowFunctionKey)!)),
            "right": (kVK_RightArrow, String(UnicodeScalar(NSRightArrowFunctionKey)!)),
            "up": (kVK_UpArrow, String(UnicodeScalar(NSUpArrowFunctionKey)!)),
            "down": (kVK_DownArrow, String(UnicodeScalar(NSDownArrowFunctionKey)!)),
            "space": (kVK_Space, " "), "return": (kVK_Return, "\r"), "enter": (kVK_Return, "\r"),
            "tab": (kVK_Tab, "\t"), "delete": (kVK_Delete, "\u{8}"), "escape": (kVK_Escape, "\u{1b}"),
            "-": (kVK_ANSI_Minus, "-"), "=": (kVK_ANSI_Equal, "="), "[": (kVK_ANSI_LeftBracket, "["),
            "]": (kVK_ANSI_RightBracket, "]"), ",": (kVK_ANSI_Comma, ","), ".": (kVK_ANSI_Period, "."),
            "/": (kVK_ANSI_Slash, "/"), ";": (kVK_ANSI_Semicolon, ";"), "'": (kVK_ANSI_Quote, "'"),
        ]
        let letters: [(String, Int)] = [("a", kVK_ANSI_A), ("b", kVK_ANSI_B), ("c", kVK_ANSI_C), ("d", kVK_ANSI_D),
            ("e", kVK_ANSI_E), ("f", kVK_ANSI_F), ("g", kVK_ANSI_G), ("h", kVK_ANSI_H), ("i", kVK_ANSI_I),
            ("j", kVK_ANSI_J), ("k", kVK_ANSI_K), ("l", kVK_ANSI_L), ("m", kVK_ANSI_M), ("n", kVK_ANSI_N),
            ("o", kVK_ANSI_O), ("p", kVK_ANSI_P), ("q", kVK_ANSI_Q), ("r", kVK_ANSI_R), ("s", kVK_ANSI_S),
            ("t", kVK_ANSI_T), ("u", kVK_ANSI_U), ("v", kVK_ANSI_V), ("w", kVK_ANSI_W), ("x", kVK_ANSI_X),
            ("y", kVK_ANSI_Y), ("z", kVK_ANSI_Z), ("0", kVK_ANSI_0), ("1", kVK_ANSI_1), ("2", kVK_ANSI_2),
            ("3", kVK_ANSI_3), ("4", kVK_ANSI_4), ("5", kVK_ANSI_5), ("6", kVK_ANSI_6), ("7", kVK_ANSI_7),
            ("8", kVK_ANSI_8), ("9", kVK_ANSI_9)]
        for (s, c) in letters { k[s] = (c, s) }
        return k
    }()

    init?(_ text: String) {
        var carbon: UInt32 = 0
        var flags: NSEvent.ModifierFlags = []
        var key: (code: Int, equivalent: String)?
        for part in text.lowercased().split(separator: "+").map(String.init) {
            switch part {
            case "cmd", "command": carbon |= UInt32(cmdKey); flags.insert(.command)
            case "alt", "option", "opt": carbon |= UInt32(optionKey); flags.insert(.option)
            case "ctrl", "control": carbon |= UInt32(controlKey); flags.insert(.control)
            case "shift": carbon |= UInt32(shiftKey); flags.insert(.shift)
            default:
                guard key == nil, let k = Self.keys[part] else { return nil }
                key = k
            }
        }
        guard let key, carbon != 0 else { return nil } // a global shortcut needs at least one modifier
        self.keyCode = UInt32(key.code)
        self.carbonModifiers = carbon
        self.modifierFlags = flags
        self.keyEquivalent = key.equivalent
        self.text = text
    }
}

/// Reads / writes the shortcut file (same JSON format as Spectacle), importing Spectacle's on first run.
enum ShortcutStore {
    struct Entry: Codable {
        var shortcut_key_binding: String?
        var shortcut_name: String
    }

    static let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Panes", isDirectory: true)
    static var file: URL { dir.appendingPathComponent("Shortcuts.json") }
    static let spectacleFile = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Spectacle/Shortcuts.json")

    /// Spectacle's own defaults, used when there's nothing to import.
    static let defaults: [Action: String] = [
        .MoveToLeftHalf: "alt+cmd+left", .MoveToRightHalf: "alt+cmd+right",
        .MoveToTopHalf: "alt+cmd+up", .MoveToBottomHalf: "alt+cmd+down",
        .MoveToUpperLeft: "ctrl+cmd+left", .MoveToLowerLeft: "ctrl+shift+cmd+left",
        .MoveToUpperRight: "ctrl+cmd+right", .MoveToLowerRight: "ctrl+shift+cmd+right",
        .MoveToFullscreen: "alt+cmd+f", .MoveToCenter: "alt+cmd+c",
        .MoveToNextDisplay: "ctrl+alt+cmd+right", .MoveToPreviousDisplay: "ctrl+alt+cmd+left",
        .MoveToNextThird: "ctrl+alt+right", .MoveToPreviousThird: "ctrl+alt+left",
        .MakeLarger: "ctrl+alt+shift+right", .MakeSmaller: "ctrl+alt+shift+left",
        .UndoLastMove: "alt+cmd+z", .RedoLastMove: "alt+shift+cmd+z",
    ]

    static func decode(_ data: Data) -> [Action: String]? {
        guard let entries = try? JSONDecoder().decode([Entry].self, from: data) else { return nil }
        var map: [Action: String] = [:]
        for e in entries { if let a = Action(rawValue: e.shortcut_name), let b = e.shortcut_key_binding { map[a] = b } }
        return map
    }

    /// (bindings, where they came from)
    static func load() -> ([Action: String], String) {
        if let data = try? Data(contentsOf: file), let map = decode(data) { return (map, "saved") }
        if let data = try? Data(contentsOf: spectacleFile), let map = decode(data) {
            save(map)
            return (map, "imported from Spectacle")
        }
        save(defaults)
        return (defaults, "defaults")
    }

    static func save(_ map: [Action: String]) {
        let entries = Action.allCases.map { Entry(shortcut_key_binding: map[$0], shortcut_name: $0.rawValue) }
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? enc.encode(entries) { try? data.write(to: file, options: .atomic) }
    }
}

/// Global hot keys via Carbon — they work without Accessibility or Input Monitoring permission.
final class HotKeyCenter {
    nonisolated(unsafe) private static var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef] = []
    private var installed = false

    /// Returns false if the combination is already taken by another app.
    func register(id: UInt32, _ s: Shortcut, action: @escaping () -> Void) -> Bool {
        if !installed {
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
                var hk = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                  nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
                let id = hk.id
                DispatchQueue.main.async { HotKeyCenter.handlers[id]?() }
                return noErr
            }, 1, &spec, nil, nil)
            installed = true
        }
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(s.keyCode, s.carbonModifiers, EventHotKeyID(signature: OSType(0x5041_4E45), id: id),
                                         GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return false }
        refs.append(ref)
        Self.handlers[id] = action
        return true
    }

    func removeAll() {
        refs.forEach { UnregisterEventHotKey($0) }
        refs.removeAll()
        Self.handlers.removeAll()
    }
}
