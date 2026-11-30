# Sift 0.1.1 beta

**Published:** 2026-11-30 · https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.1-beta

**Download:** [Sift-0.1.1-beta.dmg](https://github.com/ModernAmusements/sift-macos/releases/download/v0.1.1-beta/Sift-0.1.1-beta.dmg)

**SHA-256:** `b65406aeb898dbc842bac0c7e0a5acb5b0cc2374c01973c73024d6bd5bc18877`

## What's new

- **Manual Sift self-update check** in **Programm-Updates**. It reads the public GitHub release list only after **Nach Sift-Updates suchen** is pressed, compares versions locally and opens the release page. It never downloads or installs an update automatically.
- Current version and build are shown dynamically in **Einstellungen** and the update card.
- Version **0.1.1** (build **2**).

## Verification

- Universal Release build for **arm64 + x86_64**.
- 26 tests passed: 23 unit tests and 3 UI tests.
- `codesign --verify --deep --strict` passes with an **ad-hoc** signature.
- `hdiutil verify` passes for the published DMG.
- An independent public `curl -fL` download matched the local artifact byte-for-byte.

## Beta warning

This build is **ad-hoc signed and not notarized by Apple**. macOS may show a Gatekeeper warning on another Mac. Use disposable test folders before exercising destructive cleanup workflows. Notarized Developer ID distribution remains a separate release step.

The public website still links the 0.1.0 assets; it was not deployed for this release.
