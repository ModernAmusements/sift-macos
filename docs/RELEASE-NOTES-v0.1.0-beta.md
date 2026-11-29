# Sift 0.1.0 beta

The first public beta of **Sift for macOS** — a free, local-first Mac cleaner built with SwiftUI.

## Download

- **Sift-0.1.0-beta.dmg** — universal app for **Apple Silicon (arm64) and Intel (x86_64)**
- Requires **macOS 14 or newer**
- Free, no account, no advertising and no subscription
- SHA-256: `d9a9dcd8f664c69b8f56b534905983ac2636b599018a699d508049843374aa7c`

Verify before installing:

```bash
shasum -a 256 Sift-0.1.0-beta.dmg
```

## Install

1. Open the DMG.
2. Drag **Sift** onto the **Applications** shortcut.
3. Eject the image and open Sift from `/Applications`.

## Important: beta is not notarized

This beta is **ad-hoc signed and is not notarized by Apple**. macOS Gatekeeper may show a security warning. It is intended for beta testing. Start with disposable test folders and review every selection. Do not use untested administrator or destructive workflows on important data.

## Included

- User caches, logs, broken downloads and old unmounted DMG cleanup
- Exact duplicates with streamed SHA-256 and similar photos with local Vision
- Large/old files and document versions
- Third-party app uninstall with optional user remnants
- Manual App Store update checks
- Real process memory values and user-selected normal app termination
- LaunchAgents, native maintenance and Time Machine snapshots
- Local protection findings and opt-in monitoring while Sift is open
- Folder visibility and reversible Finder/Dock customization

## Honest limits

- Protection findings are local heuristics/Gatekeeper results, not certified antivirus detections.
- Monitoring stops when Sift quits; no background daemon is installed.
- Only App Store apps are checked for updates; no automatic installation.
- Moving files to Trash is not reported as verified reclaimed space.
- Several destructive, administrator and network flows still need manual QA. See `docs/QA.md`.

## Verified

- Debug and Release builds succeed.
- **16 unit tests + 2 macOS UI tests pass.**
- Fresh public clone + XcodeGen + Debug build succeeds.
- Universal binary verified with `lipo`: `x86_64 arm64`.
- DMG passes `hdiutil verify`; app passes `codesign --verify --deep --strict`.
- Light/dark UI and bilingual website landing pages reviewed.

Source and documentation: https://github.com/ModernAmusements/sift-macos
