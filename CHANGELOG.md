# Changelog

All notable changes to **AuraNotch** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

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
