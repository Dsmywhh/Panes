import CoreGraphics
import Foundation

/// Every window action. Raw values match Spectacle's `shortcut_name`s, so its Shortcuts.json imports as-is.
enum Action: String, CaseIterable, Codable {
    case MoveToLeftHalf, MoveToRightHalf, MoveToTopHalf, MoveToBottomHalf
    case MoveToUpperLeft, MoveToUpperRight, MoveToLowerLeft, MoveToLowerRight
    case MoveToFullscreen, MoveToCenter
    case MoveToNextThird, MoveToPreviousThird
    case MoveToNextDisplay, MoveToPreviousDisplay
    case MakeLarger, MakeSmaller
    case UndoLastMove, RedoLastMove

    var title: String {
        switch self {
        case .MoveToLeftHalf: return "左半屏"
        case .MoveToRightHalf: return "右半屏"
        case .MoveToTopHalf: return "上半屏"
        case .MoveToBottomHalf: return "下半屏"
        case .MoveToUpperLeft: return "左上角"
        case .MoveToUpperRight: return "右上角"
        case .MoveToLowerLeft: return "左下角"
        case .MoveToLowerRight: return "右下角"
        case .MoveToFullscreen: return "铺满屏幕"
        case .MoveToCenter: return "居中"
        case .MoveToNextThird: return "下一个三分之一"
        case .MoveToPreviousThird: return "上一个三分之一"
        case .MoveToNextDisplay: return "移到下一个显示器"
        case .MoveToPreviousDisplay: return "移到上一个显示器"
        case .MakeLarger: return "放大"
        case .MakeSmaller: return "缩小"
        case .UndoLastMove: return "撤销"
        case .RedoLastMove: return "重做"
        }
    }

    /// Menu grouping.
    static let groups: [[Action]] = [
        [.MoveToLeftHalf, .MoveToRightHalf, .MoveToTopHalf, .MoveToBottomHalf],
        [.MoveToUpperLeft, .MoveToUpperRight, .MoveToLowerLeft, .MoveToLowerRight],
        [.MoveToFullscreen, .MoveToCenter, .MoveToNextThird, .MoveToPreviousThird],
        [.MoveToNextDisplay, .MoveToPreviousDisplay],
        [.MakeLarger, .MakeSmaller],
        [.UndoLastMove, .RedoLastMove],
    ]
}

/// Pure window geometry. All rects are in one coordinate space with y growing upward (AppKit screen
/// coordinates); `screen` is the usable area (menu bar and Dock excluded).
enum Layout {
    /// Pressing a half / corner again cycles its width (or height): 1/2 → 2/3 → 1/3 → 1/2, like Spectacle.
    static let cycle: [CGFloat] = [1.0 / 2, 2.0 / 3, 1.0 / 3]
    static let tolerance: CGFloat = 8

    static func close(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= tolerance && abs(a.minY - b.minY) <= tolerance
            && abs(a.width - b.width) <= tolerance && abs(a.height - b.height) <= tolerance
    }

    /// Next fraction in the cycle, given which candidate rect (if any) the window already matches.
    private static func cycled(_ window: CGRect, _ rect: (CGFloat) -> CGRect) -> CGRect {
        if let i = cycle.firstIndex(where: { close(window, rect($0)) }) {
            return rect(cycle[(i + 1) % cycle.count])
        }
        return rect(cycle[0])
    }

    static func target(_ action: Action, window: CGRect, screen s: CGRect) -> CGRect? {
        let r: CGRect?
        switch action {
        case .MoveToLeftHalf:
            r = cycled(window) { f in CGRect(x: s.minX, y: s.minY, width: s.width * f, height: s.height) }
        case .MoveToRightHalf:
            r = cycled(window) { f in CGRect(x: s.maxX - s.width * f, y: s.minY, width: s.width * f, height: s.height) }
        case .MoveToTopHalf:
            r = cycled(window) { f in CGRect(x: s.minX, y: s.maxY - s.height * f, width: s.width, height: s.height * f) }
        case .MoveToBottomHalf:
            r = cycled(window) { f in CGRect(x: s.minX, y: s.minY, width: s.width, height: s.height * f) }
        case .MoveToUpperLeft:
            r = cycled(window) { f in CGRect(x: s.minX, y: s.midY, width: s.width * f, height: s.height / 2) }
        case .MoveToUpperRight:
            r = cycled(window) { f in CGRect(x: s.maxX - s.width * f, y: s.midY, width: s.width * f, height: s.height / 2) }
        case .MoveToLowerLeft:
            r = cycled(window) { f in CGRect(x: s.minX, y: s.minY, width: s.width * f, height: s.height / 2) }
        case .MoveToLowerRight:
            r = cycled(window) { f in CGRect(x: s.maxX - s.width * f, y: s.minY, width: s.width * f, height: s.height / 2) }
        case .MoveToFullscreen:
            r = s
        case .MoveToCenter:
            let w = min(window.width, s.width), h = min(window.height, s.height)
            r = CGRect(x: s.midX - w / 2, y: s.midY - h / 2, width: w, height: h)
        case .MoveToNextThird, .MoveToPreviousThird:
            let thirds = (0..<3).map { i in CGRect(x: s.minX + s.width * CGFloat(i) / 3, y: s.minY, width: s.width / 3, height: s.height) }
            let step = action == .MoveToNextThird ? 1 : 2
            if let i = thirds.firstIndex(where: { close(window, $0) }) {
                r = thirds[(i + step) % 3]
            } else {
                r = thirds[action == .MoveToNextThird ? 0 : 2]
            }
        case .MakeLarger:
            r = window.insetBy(dx: -s.width * 0.03, dy: -s.height * 0.03).intersection(s)
        case .MakeSmaller:
            let smaller = window.insetBy(dx: s.width * 0.03, dy: s.height * 0.03)
            r = smaller.width >= 240 && smaller.height >= 160 ? smaller : window
        case .MoveToNextDisplay, .MoveToPreviousDisplay, .UndoLastMove, .RedoLastMove:
            r = nil // handled by WindowMover (needs the list of screens / history)
        }
        return r.map(rounded)
    }

    /// Keep the window's place relative to its screen when moving it to another screen.
    static func move(_ window: CGRect, from a: CGRect, to b: CGRect) -> CGRect {
        let sx = b.width / a.width, sy = b.height / a.height
        var r = CGRect(x: b.minX + (window.minX - a.minX) * sx, y: b.minY + (window.minY - a.minY) * sy,
                       width: window.width * sx, height: window.height * sy)
        r = r.intersection(b).isNull ? CGRect(origin: b.origin, size: r.size) : r
        return rounded(r)
    }

    static func rounded(_ r: CGRect) -> CGRect {
        CGRect(x: r.minX.rounded(), y: r.minY.rounded(), width: r.width.rounded(), height: r.height.rounded())
    }
}
