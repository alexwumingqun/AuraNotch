<div align="center">

# AuraNotch

**Native macOS Notch Dynamic Island & Flow Productivity Workstation**

[![CI](https://github.com/wushaonan/AuraNotch/actions/workflows/ci.yml/badge.svg)](https://github.com/wushaonan/AuraNotch/actions/workflows/ci.yml)
[![macOS 14.0+](https://img.shields.io/badge/macOS-14.0%2B-blue?logo=apple&style=flat-square)](https://apple.com/macos)
[![Swift 6](https://img.shields.io/badge/Swift-6.0-F05138?logo=swift&style=flat-square)](https://swift.org)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg?style=flat-square)](LICENSE)
[![Release](https://img.shields.io/github/v/release/wushaonan/AuraNotch?style=flat-square&color=orange)](https://github.com/wushaonan/AuraNotch/releases)

English | [简体中文](README_CN.md)

*Turn your MacBook physical notch (or external display menu bar) into an unobtrusive, zero-occlusion native SwiftUI + AppKit command center — uniting Flow Pomodoro, synced lyrics, quick notes, file staging, and a floating AI capsule.*

<br />

<img src="docs/screenshots/01-notch-cockpit.png" alt="AuraNotch Expanded Cockpit" width="900" />

</div>

---

## Screenshots

<table>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/02-todo-pomodoro.png" alt="Flow Pomodoro & Todo Linkage" />
      <p align="center"><b>Flow Pomodoro &amp; Todo Linkage</b><br />Lock a task to a focus session with live countdown &amp; status transitions</p>
    </td>
    <td width="50%">
      <img src="docs/screenshots/03-music-lyrics.png" alt="Real-time Music & Synced Lyrics" />
      <p align="center"><b>Real-Time Music &amp; Synced Lyrics</b><br />Apple Music / Spotify bridge, LRC sync, and 4 built-in ambient soundscapes</p>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/04-ai-capsule.png" alt="Floating AI Intelligence Capsule" />
      <p align="center"><b>Floating AI Capsule (<code>Option + 1</code>)</b><br />Instant prompt overlay supporting DeepSeek, Qwen, Claude &amp; custom endpoints</p>
    </td>
    <td width="50%">
      <img src="docs/screenshots/05-studio-console.png" alt="AuraNotch Studio Control Center" />
      <p align="center"><b>AuraNotch Studio Control Center</b><br />Customize notch morphology, liquid glass materials, multi-monitor layout &amp; alerts</p>
    </td>
  </tr>
</table>

---

## Key Features

### 1. Hardware-Aware Physical Notch Avoidance & Multi-Monitor Geometry
- **Zero Camera Occlusion**: `ScreenNotchGeometry` calculates exact safe areas around the 14"/16" MacBook Pro camera housing (~188pt), placing wing indicators on both flanks and the tab dock cleanly beneath.
- **External Display Native**: Automatically adapts to non-notch monitors with a floating capsule or minimal top strip that never pierces below the system menu bar.
- **5 Surface Materials**: Pure Black OLED stealth, Liquid Glass, Ultra-Thin Blur, Aurora Glow, and Transparent HUD.

### 2. Flow Pomodoro & Todo Workspace
- **Task-Linked Focus**: Lock any todo item into a 25-minute focus sprint with glowing task highlight, flame countdown pill, and automatic status progression.
- **Live Notch Banners**: Non-intrusive top-island banners notify you when focus sprints start, complete, or transition to breaks.

### 3. Real-Time Audio & Synced LRC Lyrics
- **Multi-Source Playback**: Seamless status reading for Apple Music, Spotify, and browser media.
- **Multi-Timestamp LRC Parser**: Supports standard and repeated-chorus multi-timestamp LRC cues (e.g., `[00:10.50][01:02.00]`), compact right-wing lyric ticker, and optional desktop lyric danmaku.
- **4 Synthesized Ambient Soundscapes**: Offline-ready *Midnight Rain*, *Cyber Focus 432Hz*, *Deep Ocean Waves*, and *Warm Vinyl Drone*.

### 4. Cockpit Dashboard & Numbered Check-In Calendar
- **Focus Heatmap Calendar**: Day / Week / Month views with explicit dates and daily focus intensity.
- **Quick Scratchpad**: High-contrast note pad with 6 color themes and instant copy/edit.

### 5. Drag-and-Drop File Shelf
- Drop files or images onto the notch to stage them temporarily.
- Built-in batch image format conversion (`JPEG` / `PNG` / `TIFF`) and sandboxed `NSFileCoordinator` ZIP archiving.

### 6. Floating AI Intelligence Capsule (`Option + 1`)
- Summon a global floating AI prompt from anywhere on macOS with **real multi-turn context** and **SSE streaming**.
- **True Multimodal Vision**: Drag-and-drop images are resized, JPEG-compressed, and sent as standard base64 `image_url` payloads to OpenAI-compatible Vision endpoints (DeepSeek, Qwen, GLM, Doubao, OpenAI, or custom gateways).
- **Model-Driven Agent Proposals**: When asked to plan tasks, capture notes, or start a sprint, the model emits structured `auranotch-action` proposals rendered as one-click approval cards.
- **Keychain-Backed Security**: API keys are stored exclusively in **macOS Keychain** (`Security.framework`) and never written to JSON on disk.

### 7. Developer & AI Agent Live Activity Bridge (`auranotch://` + `auranotch-cli`)
What sets AuraNotch apart from consumer notch utilities is a **scriptable, zero-dependency Live Activity protocol** built for developers, build pipelines, and AI coding agents (such as **Codex CLI**, Claude Code, or Git hooks):

```bash
# Wrap any build, test suite, or AI agent command with live progress & pass/fail Notch banners
./Scripts/auranotch-cli run --title "Swift Test Suite" -- swift test --disable-sandbox

# Stream live task progress (0-100% or indeterminate LIVE) directly into the MacBook Notch
./Scripts/auranotch-cli progress codex "Codex Agent Refactor" 65 "Updating unit tests..." running

# Trigger a custom Notch notification or linked Focus sprint from terminal / Raycast / Shortcuts
./Scripts/auranotch-cli notify "Deploy Complete" "v1.1.0 live on GitHub Releases" "#10B981" "checkmark.seal.fill"
./Scripts/auranotch-cli pomodoro start 25 "Review PR #4"
```

---

## Global Shortcuts

| Shortcut | Action |
| :--- | :--- |
| **`Option + ~`** | Expand or collapse the top Notch Island |
| **`Option + 1`** | Toggle the floating AI Intelligence Capsule |
| **Hover over Notch** | Smoothly expand the island (configurable debounce) |

---

## Download & Install

Download the latest release from [GitHub Releases](https://github.com/wushaonan/AuraNotch/releases/latest):

- **DMG Installer (Recommended)**: Open `AuraNotch-v*.dmg` and drag **AuraNotch** into **Applications**.
- **ZIP Archive**: Unzip `AuraNotch-v*-macOS.zip` and move `AuraNotch.app` to **Applications**.
- **Checksum Verification**: Every release includes `SHA256SUMS.txt`.

> **First Launch Gatekeeper Note**
> AuraNotch is free and open-source software and is not currently notarized via a paid Apple Developer subscription. If macOS displays *"cannot be opened because the developer cannot be verified"*:
> 1. **Finder**: Right-click (or `Control`-click) `AuraNotch.app` in **Applications** → **Open** → **Open**.
> 2. **Terminal**: Run `xattr -cr /Applications/AuraNotch.app`.

---

## Build from Source

**Requirements**: macOS 14.0+ (Sonoma / Sequoia), Xcode 16+ / Swift 5.10+ (Swift 6 recommended).

```bash
# 1. Clone the repository
git clone https://github.com/wushaonan/AuraNotch.git
cd AuraNotch

# 2. Run the unit test suite (AuraNotchCoreTests)
swift test --disable-sandbox

# 3. Build and package the native .app bundle
./Scripts/build_app.sh

# 4. Launch AuraNotch
open build/AuraNotch.app
```

---

## Architecture

AuraNotch separates pure domain logic from macOS UI so core behaviors are fast, deterministic, and unit-testable:

- **`Sources/AuraNotchCore`**: Pure Swift models & services (`ScreenNotchGeometry`, `LRCParser`, `NotchURLCommandParser`, `NotchMotionState`, `KeychainSecretStore`, `AuraNotchStore`, `FileShelfService`, `MusicNowPlayingService` with off-main-thread async AppleScript, `AmbientAudioSynthesizer` with real-time RMS audio metering, `WeatherService`, `AIAssistantService` with Vision base64 + SSE streaming).
- **`Sources/AuraNotchApp`**: Native SwiftUI + AppKit views, non-activating `NSPanel` notch host, Live Activity progress strip, floating AI capsule, lyric danmaku overlay, and Studio Control Center.
- **`Tests/AuraNotchCoreTests`**: Automated XCTest suite (15 tests) covering Keychain redaction/migration, Vision & SSE AI parsing, `auranotch://` Live Activity commands, motion isolation, notch geometry, LRC expansion, calendar grids, file shelf conversion/archiving, hotkey matching, and persistence.

---

## Roadmap

- [x] Native macOS 14+ Notch Island with 5 visual materials & multi-monitor geometry
- [x] GitHub Actions CI (`swift test` + `.app` bundle verification) & automated DMG/ZIP releases
- [x] Multi-timestamp LRC lyric expansion (#1)
- [x] macOS Keychain API key storage, real Vision base64 + SSE streaming AI & Direct/AppStore entitlements split (#3)
- [x] Scriptable Developer & AI Agent Live Activity Bridge (`auranotch://` + `auranotch-cli`), isolated `NotchMotionState`, real RMS audio metering & off-main-thread AppleScript (#4)
- [ ] Homebrew Cask distribution (`brew install --cask auranotch`)
- [ ] Full English & Simplified Chinese in-app localization (`Localizable.xcstrings`)
- [ ] Expanded media player integrations & plugin-friendly Cockpit widget API

---

## Contributing & Community

Contributions, bug reports, and feature ideas are warmly welcome!

- Read [CONTRIBUTING.md](CONTRIBUTING.md) for local setup, commit style, and PR guidelines.
- Join [GitHub Discussions](https://github.com/wushaonan/AuraNotch/discussions) for questions and ideas.
- Review [SECURITY.md](SECURITY.md) to report security vulnerabilities privately.
- See [CHANGELOG.md](CHANGELOG.md) for release history.

---

## License

AuraNotch is released under the [MIT License](LICENSE).
