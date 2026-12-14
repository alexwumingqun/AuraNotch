# Changelog

All notable changes to **AuraNotch** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.1.0] - 2026-12-14

### Added
- **Developer & AI Agent Live Activity Bridge (`auranotch://` + `Scripts/auranotch-cli`)**: Scriptable URL scheme (`notify`, `progress`, `clear-progress`, `pomodoro`, `ask`) and zero-dependency CLI wrapper (`auranotch-cli run --title ... -- <cmd>`) that streams real-time task progress bars and pass/fail banners into the MacBook Notch for builds, test suites, and AI coding agents like Codex CLI (#4).
- **macOS Keychain Secret Storage (`KeychainSecretStore`)**: Native `Security.framework` storage for AI API keys with automatic legacy plaintext migration and JSON scrubbing on startup (#3).
- **Real Multimodal Vision, Multi-Turn Context & SSE Streaming AI**: Resized JPEG base64 `image_url` payloads, 10-turn conversation history, incremental `URLSession.bytes` SSE streaming, transparent HTTP error reporting, and model-emitted structured `auranotch-action` proposals (#3).
- **Isolated Motion State & Real-Time Audio RMS Metering**: Extracted 180ms spectrum/pet updates into dedicated `NotchMotionState` to eliminate full-store SwiftUI redraws, and added real per-buffer RMS + frequency-weighted energy metering in `AmbientAudioSynthesizer` (#4).
- **Direct vs. App Store Entitlements Split**: Added `Resources/AuraNotch-Direct.entitlements` for GitHub Releases while preserving sandboxed `Resources/AuraNotch.entitlements` with runtime `isRunningInAppSandbox` graceful degradation (#3).
- Expanded `AuraNotchCoreTests` from 9 to 15 automated unit test suites.

### Changed
- Moved all `NSAppleScript` polling and playback controls in `MusicNowPlayingService` off `@MainActor` onto a dedicated background serial queue with re-entrancy protection (#4).
- Fixed LRCLIB `User-Agent` header in `MusicNowPlayingService` and enabled Markdown rendering in `FloatingAICapsuleView` (#3).

## [1.0.1] - 2026-12-14

### Added
- GitHub Actions CI workflow (`.github/workflows/ci.yml`) running `swift test` and `.app` bundle verification on macOS 15.
- Automated macOS DMG & ZIP release workflow (`.github/workflows/release.yml`) with `SHA256SUMS.txt` generation.
- Open-source community governance files (`CONTRIBUTING.md`, `CODE_OF_CONDUCT.md`, `SECURITY.md`, Issue & PR templates).
- Bilingual documentation (English primary `README.md` + Chinese `README_CN.md`) with Retina UI screenshots.

### Fixed
- Fixed `LRCParser.parse` dropping repeated chorus lines when an LRC line contains multiple leading timestamps (e.g. `[00:10.50][01:02.00] [Chorus] Hello`), while preserving bracketed lyric markers and ignoring metadata/empty cues (#1, thanks @DartsManTei).
- Fixed single-line wrapping glitches on the Cockpit calendar month header and compact notch left-wing badges (`NotchCockpitTabView`, `NotchCompactBarView`).

### Changed
- `Scripts/build_app.sh` and `Scripts/package_for_github.sh` now respect the `AURA_VERSION` environment variable for reproducible versioned builds.

## [1.0.0] - 2026-11-11

### Added
- Initial open-source release of **AuraNotch** (`v1.0.0`).
- Physical MacBook camera notch hardware avoidance (`ScreenNotchGeometry`) and multi-monitor floating capsule support.
- 5 visual material styles: Pure Black OLED, Liquid Glass, Ultra-Thin Blur, Aurora Glow, and Transparent HUD.
- Flow Pomodoro timer linked with Todo management, live status transitions, and top-notch notification banners.
- Real-time Now Playing bridge for Apple Music & Spotify, LRCLIB synced lyrics, desktop lyric danmaku, and 4 synthesized ambient soundscapes.
- Cockpit dashboard with numbered day/week/month check-in calendar, weather forecast, and 6-theme quick scratchpad.
- Drag-and-drop File Shelf with batch image conversion (`JPEG`/`PNG`/`TIFF`) and sandboxed ZIP archiving.
- Floating AI Intelligence Capsule (`Option + 1`) supporting DeepSeek, Qwen, Claude, and custom OpenAI-compatible endpoints.
- Native `AuraNotchCoreTests` unit test suite.
