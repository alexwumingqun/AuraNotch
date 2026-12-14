# Contributing to AuraNotch

Thank you for considering contributing to **AuraNotch**! Whether you are reporting a bug, improving documentation, adding unit tests, or shipping a new macOS productivity module, every contribution helps make AuraNotch better for the community.

---

## Development Requirements

- **macOS 14.0+ (Sonoma or Sequoia)**
- **Xcode 16+ / Swift 5.10+** (Swift 6 toolchain recommended)
- **Git**

---

## Project Architecture

```text
AuraNotch/
├── Sources/
│   ├── AuraNotchCore/        # Pure Swift domain models, LRC parser, notch geometry, persistence & services
│   │   ├── Models/
│   │   └── Services/
│   └── AuraNotchApp/         # Native SwiftUI + AppKit UI, NSPanel notch host & Studio window
│       ├── Views/
│       └── Windows/
├── Tests/
│   └── AuraNotchCoreTests/   # XCTest unit & regression suites for AuraNotchCore
├── Scripts/                  # Local build, icon generation & GitHub/App Store packaging scripts
└── Resources/                # App icon, entitlements & Apple Privacy Manifest
```

Keeping business logic in `AuraNotchCore` makes it fast and reliable to test without launching GUI windows.

---

## Local Workflow

1. **Fork and clone the repository**
   ```bash
   git clone https://github.com/<your-username>/AuraNotch.git
   cd AuraNotch
   ```

2. **Create a descriptive branch from `main`**
   ```bash
   git switch -c fix/lrc-multi-timestamp
   # or
   git switch -c feat/custom-soundscape
   ```

3. **Run the test suite**
   ```bash
   swift test --disable-sandbox
   ```

4. **Build and run the native `.app` bundle**
   ```bash
   ./Scripts/build_app.sh
   open build/AuraNotch.app
   ```

5. **Commit cleanly & open a Pull Request**
   - Follow [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `docs:`, `test:`, `chore:`, `refactor:`).
   - Add regression tests in `Tests/AuraNotchCoreTests` whenever fixing a bug or changing `AuraNotchCore` logic.
   - Include before/after screenshots or screen recordings for UI changes.
   - Ensure GitHub Actions CI (`Build & Test`) passes cleanly.

---

## Reporting Bugs & Requesting Features

- **Bugs**: Open an issue using the [Bug Report template](.github/ISSUE_TEMPLATE/bug_report.yml) and include your macOS version, Mac model/display setup, and reproduction steps.
- **Feature Requests**: Use the [Feature Request template](.github/ISSUE_TEMPLATE/feature_request.yml) or start a thread in [GitHub Discussions](https://github.com/wushaonan/AuraNotch/discussions).
- **Security Issues**: Please **do not** open a public issue. Follow [SECURITY.md](SECURITY.md) instead.

---

## Code of Conduct

All contributors and maintainers are expected to uphold our [Code of Conduct](CODE_OF_CONDUCT.md).
