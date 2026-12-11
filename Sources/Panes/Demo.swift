import AppKit
import SwiftUI

/// README illustration: a mini desktop with three windows snapped by Panes, each tagged with its shortcut.
/// Only generic sample content — nothing from this Mac.
struct DemoDesktop: View {
    static let size = CGSize(width: 520, height: 360)

    var body: some View {
        let w = Self.size.width, h = Self.size.height
        let bar: CGFloat = 22, pad: CGFloat = 8, gap: CGFloat = 8
        let top = bar + pad, usableH = h - top - pad, usableW = w - 2 * pad
        let halfW = (usableW - gap) / 2, quarterH = (usableH - gap) / 2
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(red: 0.98, green: 0.62, blue: 0.47), Color(red: 0.80, green: 0.30, blue: 0.52)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            // Menu bar.
            HStack(spacing: 14) {
                Image(systemName: "apple.logo").font(.system(size: 11, weight: .semibold))
                Text("Finder").font(.system(size: 11, weight: .bold))
                Text("File").font(.system(size: 11)); Text("Edit").font(.system(size: 11)); Text("View").font(.system(size: 11))
                Spacer()
                Image(nsImage: MenuBarIcon.draw(size: 15)).renderingMode(.template)
                Text("9:41").font(.system(size: 11, weight: .medium))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(width: w, height: bar)
            .background(Color.black.opacity(0.18))

            MockWindow(title: "Notes", shortcut: "⌘ ←", lines: 9, accent: Color(red: 0.98, green: 0.78, blue: 0.25))
                .frame(width: halfW, height: usableH)
                .offset(x: pad, y: top)
            MockWindow(title: "Mail", shortcut: "⌥⌘ →", lines: 4, accent: Color(red: 0.25, green: 0.56, blue: 0.98))
                .frame(width: halfW, height: quarterH)
                .offset(x: pad + halfW + gap, y: top)
            MockWindow(title: "Music", shortcut: "⌃⌥⌘ →", lines: 4, accent: Color(red: 0.98, green: 0.30, blue: 0.40))
                .frame(width: halfW, height: quarterH)
                .offset(x: pad + halfW + gap, y: top + quarterH + gap)
            // The glass snap preview, drawn around the window that just moved.
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.9), lineWidth: 2.5)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.12)))
                .frame(width: halfW + 10, height: quarterH + 10)
                .offset(x: pad + halfW + gap - 5, y: top + quarterH + gap - 5)
        }
        .frame(width: w, height: h)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct MockWindow: View {
    let title: String
    let shortcut: String
    let lines: Int
    let accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                ForEach([Color(red: 1, green: 0.37, blue: 0.34), Color(red: 1, green: 0.74, blue: 0.18),
                         Color(red: 0.16, green: 0.78, blue: 0.25)], id: \.self) { Circle().fill($0).frame(width: 8, height: 8) }
                Text(title).font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary).padding(.leading, 6)
                Spacer()
            }
            .padding(.horizontal, 9).frame(height: 22)
            VStack(alignment: .leading, spacing: 7) {
                RoundedRectangle(cornerRadius: 3).fill(accent.opacity(0.85)).frame(width: 70, height: 8)
                ForEach(0..<lines, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3).fill(Color.black.opacity(0.08))
                        .frame(maxWidth: i % 3 == 2 ? 120 : .infinity).frame(height: 6)
                }
            }
            .padding(.horizontal, 12).padding(.top, 6)
            Spacer(minLength: 0)
        }
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white))
        .overlay(alignment: .bottomTrailing) {
            Text(shortcut)
                .font(.system(size: 14, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(Color.black.opacity(0.72)))
                .padding(10)
        }
        .shadow(color: .black.opacity(0.18), radius: 6, y: 3)
    }
}
