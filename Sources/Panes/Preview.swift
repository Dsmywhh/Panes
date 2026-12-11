import AppKit
import SwiftUI

/// A brief Liquid Glass flash over the spot a window just snapped to. Click-through, never takes focus.
@MainActor
final class SnapPreview {
    private let panel: NSPanel
    private var generation = 0
    static var enabled: Bool {
        get { !UserDefaults.standard.bool(forKey: "previewOff") }
        set { UserDefaults.standard.set(!newValue, forKey: "previewOff") }
    }

    init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: PreviewShape())
    }

    func flash(_ frame: CGRect) {
        guard Self.enabled else { return }
        generation += 1
        let g = generation
        panel.setFrame(frame.insetBy(dx: -6, dy: -6), display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.08
            panel.animator().alphaValue = 1
        }, completionHandler: {
            MainActor.assumeIsolated {
                guard g == self.generation else { return }
                NSAnimationContext.runAnimationGroup({ ctx in
                    ctx.duration = 0.35
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                    self.panel.animator().alphaValue = 0
                }, completionHandler: {
                    MainActor.assumeIsolated { if g == self.generation { self.panel.orderOut(nil) } }
                })
            }
        })
    }
}

private struct PreviewShape: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        Group {
            if #available(macOS 26, *) {
                // A clear glass rim around the window: the window shows through, the edge refracts.
                shape.fill(Color.clear)
                    .glassEffect(.clear.tint(.accentColor.opacity(0.18)), in: shape)
                    .overlay(shape.strokeBorder(Color.accentColor.opacity(0.55), lineWidth: 2))
            } else {
                shape.fill(Color.accentColor.opacity(0.12))
                    .overlay(shape.strokeBorder(Color.accentColor.opacity(0.7), lineWidth: 2))
            }
        }
        .padding(2)
    }
}
