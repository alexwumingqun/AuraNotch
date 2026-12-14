# Security Policy

## Supported Versions

AuraNotch is actively maintained on the latest `main` branch and latest minor/patch release.

| Version | Supported |
| :--- | :---: |
| `1.x` (latest) | :white_check_mark: |
| `< 1.0` | :x: |

---

## Reporting a Vulnerability

AuraNotch interacts with local macOS APIs (AppleScript media bridge, local file shelf, optional AI provider API keys, and optional camera mirror). We take security and user privacy seriously.

**Please do not report security vulnerabilities through public GitHub issues.**

Instead, please report them privately via one of the following channels:

1. **GitHub Private Vulnerability Reporting** (Preferred): Use the **"Report a vulnerability"** button in the repository's **Security** tab (`https://github.com/wushaonan/AuraNotch/security/advisories/new`).
2. **Direct Maintainer Email**: Send details to `545328326@qq.com` with the subject `[AuraNotch Security] <short summary>`.

Please include:
- A clear description of the vulnerability and potential impact
- Steps to reproduce or a minimal proof of concept
- Affected AuraNotch version and macOS version

### Response Timeline

- **Acknowledgment**: Within 72 hours
- **Initial triage & severity assessment**: Within 7 days
- **Fix & coordinated disclosure**: As soon as a verified patch is ready, credited to the reporter (unless anonymity is requested)

---

## Privacy & Security Architecture Notes

- **Local-First State**: Todos, Pomodoro sessions, and notes are stored locally in `~/Library/Application Support/AuraNotch/auranotch_state_v1.json`.
- **Keychain-Backed Secrets**: AI provider API keys are stored exclusively in **macOS Keychain** (`Security.framework`, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`) via `KeychainSecretStore` and are excluded from disk JSON serialization (legacy plaintext keys are automatically migrated and scrubbed on startup).
- **Direct vs. App Store Entitlements**: Direct GitHub builds use `Resources/AuraNotch-Direct.entitlements` (non-sandboxed, enabling local developer quick actions and `auranotch://` workflows), while Mac App Store builds use `Resources/AuraNotch.entitlements` (`app-sandbox = true`) with runtime sandbox graceful degradation.
- **Zero Telemetry**: AuraNotch collects no analytics, crash telemetry, or user tracking data.
- **Explicit Permissions**: Camera Mirror, Apple Music/Spotify AppleEvents, and external AI API calls are strictly opt-in and documented in [Resources/PrivacyInfo.xcprivacy](Resources/PrivacyInfo.xcprivacy).
