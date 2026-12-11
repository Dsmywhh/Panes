# Panes

![Panes](docs/panes.png)

A tiny menu-bar app that snaps the front window into halves, corners and thirds with keyboard shortcuts — a native Apple silicon replacement for the discontinued, Intel-only Spectacle.

## Features

- **Halves, quarters, thirds, full screen and center**
- **Press the same shortcut again to cycle the width** (or height): ½ → ⅔ → ⅓ → ½
- **Move a window to the next / previous display**, keeping its relative place and size
- **Make larger / smaller**, **undo / redo** the last moves
- **Imports your Spectacle shortcuts** on first launch (same `Shortcuts.json` format), so muscle memory carries over
- **Liquid Glass snap preview** on macOS 26+: a glass outline flashes where the window landed (can be turned off)
- Global shortcuts via Carbon hot keys; window moves via the Accessibility API
- Native on Apple silicon

## Default shortcuts

Used when there is no Spectacle configuration to import (they match Spectacle's defaults):

| Action | Shortcut |
| --- | --- |
| Left / right half | ⌥⌘← / ⌥⌘→ |
| Top / bottom half | ⌥⌘↑ / ⌥⌘↓ |
| Upper left / upper right | ⌃⌘← / ⌃⌘→ |
| Lower left / lower right | ⌃⇧⌘← / ⌃⇧⌘→ |
| Full screen / center | ⌥⌘F / ⌥⌘C |
| Next / previous third | ⌃⌥→ / ⌃⌥← |
| Next / previous display | ⌃⌥⌘→ / ⌃⌥⌘← |
| Larger / smaller | ⌃⌥⇧→ / ⌃⌥⇧← |
| Undo / redo | ⌥⌘Z / ⌥⇧⌘Z |

To change them, choose **编辑快捷键… (Edit Shortcuts…)** in the menu, edit `~/Library/Application Support/Panes/Shortcuts.json` (e.g. `"ctrl+alt+cmd+right"`), then **重新载入快捷键 (Reload Shortcuts)**.

## Requirements

- macOS 15 or later (built and tested on macOS 27, Apple silicon)
- **Accessibility** permission (System Settings → Privacy & Security → Accessibility) — required by macOS to move other apps' windows

## Build

Needs Xcode (or the Xcode command-line tools) with Swift 6.

```bash
./build.sh
cp -R build/Panes.app /Applications/
build/Panes.app/Contents/MacOS/Panes --selftest   # window maths + shortcut parsing, no windows touched
```

| File | What it does |
| --- | --- |
| `Sources/Panes/Layout.swift` | Actions and the pure window geometry (halves, cycling, thirds, displays) |
| `Sources/Panes/WindowMover.swift` | Focused window via Accessibility, coordinate conversion, undo / redo |
| `Sources/Panes/Shortcuts.swift` | Parsing Spectacle-style shortcuts, the shortcut file, Carbon hot keys |
| `Sources/Panes/Preview.swift` | The Liquid Glass snap preview |
| `Sources/Panes/main.swift` | Menu-bar icon and menu, self-test |
| `Icon/make_icon.swift` | Draws the app icon |

## Notes

- The menu is currently in Chinese.

## Contact

Questions or ideas? Open an issue, or email wanghuihao1999@gmail.com.

## License

MIT — see [LICENSE](LICENSE).
