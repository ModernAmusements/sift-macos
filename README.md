# Sift for macOS

**Dein Mac. Aufgeräumt.** A native, local-first Mac cleaner built with SwiftUI and the ModernAmusement Sift design language.

**Repository:** [github.com/ModernAmusements/sift-macos](https://github.com/ModernAmusements/sift-macos) · **Status:** 0.2.0 beta · **Price:** free, no subscription

**Download:** [Sift 0.2.0 beta — GitHub Prerelease](https://github.com/ModernAmusements/sift-macos/releases/tag/v0.2.0-beta) · [Direct DMG](https://github.com/ModernAmusements/sift-macos/releases/download/v0.2.0-beta/Sift-0.2.0-beta.dmg) · Universal for Apple Silicon + Intel, macOS 14+

**New in 0.2.0:** a measured **Speicherübersicht** shows user and system folders, hidden home data, temp data and the largest extra home folders — with one-click access to the matching cleaner and a new whole-folder mode in **Groß & alt**. Temporary APFS clone data is shown separately and never counted as real freeable space. Includes the one-folder cleanup scan, filtered select-all, persistent action bar and animated scan progress from 0.1.5.

![Sift for macOS dashboard](docs/screenshots/dashboard-dark.png)

> The current beta is ad-hoc signed and not notarized. Use disposable test folders before exercising cleanup workflows. Developer ID signing and notarization are release tasks.

- User caches/logs, broken downloads and old unmounted DMGs
- Exact SHA-256 duplicates and local Vision similar-photo groups
- Large/old files and document versions
- Third-party app uninstall with optional user remnants
- Manual Sift self-update check and App Store update checks
- Real memory statistics and user-selected app termination
- LaunchAgents, native maintenance and Time Machine snapshot thinning
- Transparent protection findings and opt-in monitoring while Sift is open
- Folder visibility and reversible Finder/Dock customization

## Honest by design

No RAM-boost fiction, no automatic destructive selection, no tracking and no subscription. Ordinary cleanup moves items to Trash after confirmation. Heuristic security findings are not called proven malware. Moving something to Trash is not reported as reclaimed space.

Sift deliberately does not strip signed app language resources, purge memory, auto-install updates or install a background daemon. Read [PRODUCT.md](docs/PRODUCT.md) for the full capability/limit matrix.

## Build

Requirements: macOS 14+, Xcode 26 and XcodeGen.

```bash
git clone https://github.com/ModernAmusements/sift-macos.git
cd sift-macos
xcodegen generate
open Sift.xcodeproj
```

Or:

```bash
xcodebuild -project Sift.xcodeproj -scheme Sift \
  -destination 'platform=macOS' build
xcodebuild -project Sift.xcodeproj -scheme Sift \
  -destination 'platform=macOS' test
```

For a signed build, create `Config/Local.xcconfig` (ignored):

```xcconfig
DEVELOPMENT_TEAM = YOUR_TEAM_ID
CODE_SIGN_STYLE = Automatic
SIFT_SIGNING_IDENTITY = Apple Development
```

The target uses Hardened Runtime and no App Sandbox because the requested user-library and system-maintenance workflows require direct distribution. Notarization is not implied by local builds.

## Privacy

Everything is local except two manually triggered update checks: Sift reads its public GitHub release list, and the App Store lookup sends app bundle IDs to Apple's public `itunes.apple.com` endpoint. The Sift check sends no app data and only reads public release metadata. No token is needed. See [PRIVACY.md](docs/PRIVACY.md).

## Design

Black/white surfaces, one `#FF6600` highlight, Neo Grotesque-P5M5, native macOS split navigation and Liquid Glass controls on macOS 26. The font, Sift lockup, MA wordmark and icon come from the owner's `modernamusement-iphone-cleaner-iphone-12` project. Brand assets are not part of the MIT grant; application code is MIT.

## Agent harness

`AGENTS.md`, `opencode.json`, `.opencode/agents/` and `agents/` contain the project rules and live context. `agents/improvements.md` is the shared working method: context first, read-only audit, approval gates, verified increments and honest reporting. MCP servers: CodeDrift and Apple's official `xcrun mcpbridge`. Enable external agents in Xcode's Intelligence settings before using Xcode MCP. No credentials are committed.

---

ModernAmusement · Shady Nathan Tawfik · Bielefeld, DE  
[modern-amusement.dev](https://modern-amusement.dev) · [Impressum](https://modern-amusement.dev/en/impressum)
