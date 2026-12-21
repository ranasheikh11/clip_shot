# ClipShot

Capture anything on your screen, read the text out of it, mark it up, and keep it — on **macOS, Windows, Linux and the web**.

Everything happens on your device. No accounts, no analytics, no uploads.

---

## What it does

| | |
|---|---|
| **Capture** | Area, full screen or a single window (desktop) · share-a-screen picker (web) · from the clipboard · from an image file |
| **Read text** | On-device OCR. Text appears next to the picture, editable, and is copied for you automatically (can be turned off) |
| **Smart finds** | Links, emails and phone numbers in the text become one-tap chips |
| **Tidy up** | Join wrapped lines, drop blank lines, trim spaces, change case |
| **Mark up** | Arrow, rectangle, circle, line, pen, highlighter, text, numbered steps, **blur** (hide private info), **crop** · undo / redo · 8 colours · 4 thicknesses |
| **Share** | Copy the picture to the clipboard, or *Save…* as PNG |
| **History** | Searchable by the words inside, grouped by day, favourites, undo-able delete, auto-trim |
| **Languages** | English, Spanish, French, German, Italian, Portuguese, Russian, Chinese, Japanese, Korean, Arabic, Hindi, Bengali (availability depends on the engine, see below) |
| **Desktop extras** | Global shortcut (`⌃⇧S` / `Ctrl+Shift+S`), tray / menu-bar icon, light & dark themes |

### Keyboard shortcuts (in the editor)

| Action | macOS | Windows / Linux |
|---|---|---|
| Undo / Redo | `⌘Z` / `⇧⌘Z` | `Ctrl+Z` / `Ctrl+Shift+Z` |
| Copy text | `⇧⌘C` | `Ctrl+Shift+C` |
| Save picture… | `⌘S` | `Ctrl+S` |
| Save & go back | `Esc` | `Esc` |

---

## Platforms & OCR engines

| Platform | Capture | OCR engine | Notes |
|---|---|---|---|
| macOS 12+ | `screencapture` via `screen_capturer` | **Apple Vision** (native, offline) | Needs *Screen Recording* permission. Bengali/Hindi aren't supported by Vision. |
| Windows 10 1803+ | `screen_capturer` | **Windows.Media.Ocr** (native, offline) | Needs the OCR language pack for the language you read. |
| Linux | `screen_capturer` (needs `gnome-screenshot`, KDE `spectacle` or `deepin-screen-recorder`) | **Tesseract** CLI | `sudo apt install tesseract-ocr` (+ `tesseract-ocr-ben`, … for other languages) |
| Web | Browser *Share screen* picker → crop | **Tesseract.js** | Loaded from jsDelivr on first use (pinned version + SRI hash). Pictures never leave the tab. History keeps the text; pictures live only for the session. |

---

## Run it

```bash
flutter pub get

flutter run -d macos     # or: windows, linux, chrome
flutter test             # unit tests
```

Release builds:

```bash
flutter build macos
flutter build windows
flutter build linux
flutter build web --release
```

### macOS permissions

On first capture macOS asks for **Screen Recording**. If you dismissed it: *System Settings → Privacy & Security → Screen Recording → ClipShot*. ClipShot shows a banner on Home until it's granted. If the global shortcut doesn't fire, also allow **Accessibility**.

### Windows

Requires Visual Studio 2022 with the *Desktop development with C++* workload and a Windows SDK 10.0.19041+. OCR uses C++/WinRT (`windows/runner/ocr_channel.cpp`).

### Linux

```bash
sudo apt install libgtk-3-dev libkeybinder-3.0-dev libayatana-appindicator3-dev tesseract-ocr gnome-screenshot
```

---

## Automatic builds, downloads & website

Everything is driven by GitHub Actions (`.github/workflows/`):

| Workflow | When | What |
|---|---|---|
| `ci.yml` | pull requests, branches other than `main` | `flutter analyze` + `flutter test` |
| `release.yml` | every push to `main` (except docs/site-only changes), or run by hand | Builds **macOS** (`.dmg`), **Windows** (installer `.exe` + portable `.zip`) and **Linux** (`.deb` + `.tar.gz`), moves the rolling `latest` tag and replaces the files on the **latest release**, then redeploys the website |
| `pages.yml` | after each release, and when `site/` changes | Builds the web app and publishes `site/` (landing page) with the app at `/app/` to GitHub Pages |

The download buttons on the site point at `…/releases/latest/download/<fixed file name>`, and the page also asks the
GitHub API which build is newest. So a push to `main` is all it takes: a few minutes later anyone who downloads gets the new build.

### One-time setup

1. Make the repository **public** (private repos can't serve release downloads to visitors).
2. **Settings → Pages → Build and deployment → Source: GitHub Actions.**
3. **Settings → Actions → General → Workflow permissions:** allow *Read and write* (the release job needs `contents: write`).
4. Push to `main`. The site appears at `https://<user>.github.io/<repo>/`.

Landing page source: `site/` (plain HTML/CSS/JS, no build step). Preview it with `python3 -m http.server -d site`.

### About unsigned builds

The builds aren't signed with paid developer certificates, so macOS (Gatekeeper) and Windows (SmartScreen) ask the user
to confirm the first launch. The website explains how. If you later get an Apple Developer ID / Windows code-signing
certificate, add the signing step to `release.yml`.

---

## Project layout

```
lib/
├── main.dart                 # bootstrap: DB, settings, window, tray
├── app.dart                  # MaterialApp + providers
├── theme/app_theme.dart      # colours, radii, component themes (light + dark)
├── models/capture_item.dart
├── state/
│   ├── app_controller.dart   # hotkey, tray, capture flow, opening the editor
│   └── history_store.dart    # history list (+ undo-able delete)
├── services/
│   ├── ocr_service.dart      # Vision / Windows OCR / Tesseract / Tesseract.js
│   ├── ocr_languages.dart    # one language → each engine's tag
│   ├── screenshot_service.dart
│   ├── clipboard_service.dart# text + image, read & write
│   ├── history_repository.dart  # SQLite+files (desktop) · memory+prefs (web)
│   ├── settings_service.dart
│   ├── db_bootstrap*.dart    # FFI SQLite on desktop, no-op on web
│   └── web_bridge*.dart      # JS interop (web only)
├── screens/                  # app_shell, home, history, settings, capture_editor
├── widgets/                  # annotation_painter, text_panel, common
└── utils/                    # formatters, text_insights, platform_info
macos/Runner/OcrHandler.swift       # Apple Vision
windows/runner/ocr_channel.cpp      # Windows.Media.Ocr
web/index.html                      # capture / OCR / download helpers
test/                               # unit tests
```

Annotations are stored in **image pixels**, so they stay put when the window is resized and export is pixel-exact at the capture's native resolution.

---

## Troubleshooting

**macOS – the capture is only my wallpaper.** Screen Recording isn't granted yet (see above).

**Windows – OCR returns nothing.** Install the language pack: *Settings → Time & Language → Language & region → Add a language*.

**Linux – "Tesseract isn't installed".** `sudo apt install tesseract-ocr`.

**Web – "Couldn't load the text engine".** The first read downloads the OCR engine; check the connection and retry.

**Blur isn't a guarantee.** It's a strong Gaussian blur, but for truly sensitive data use **Crop** to remove those pixels entirely. Also remember the recognised *text* is read from the original picture, so it still contains whatever was blurred — delete it from the text panel too.

---

## License

MIT — see LICENSE file.
