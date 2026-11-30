# Sift 0.1.4 beta

**Published:** 2026-11-30 · https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.4-beta

**Download:** [Sift-0.1.4-beta.dmg](https://github.com/ModernAmusements/sift-macos/releases/download/v0.1.4-beta/Sift-0.1.4-beta.dmg)

**SHA-256:** `c53ee8069ee243e0aa742373ed46750916edca6dc948fa303be97a5763aa795e`

## What's new

- **Folder breakdown in Groß & alt.** A clickable **Nach Ordner** card shows bytes and file counts per top-level folder in the scanned root. Selecting a folder filters the list and narrows the type totals to that folder.
- Direct files are grouped under **Direkt im Ordner**.
- Includes the 0.1.3 file filters, 0.1.2 duplicate-scan memory fix and 0.1.1 manual self-update check.
- Version **0.1.4** (build **5**).

## Verification

- Universal Release build for **arm64 + x86_64**.
- 34 tests passed: 30 unit tests and 4 UI tests.
- `codesign --verify --deep --strict` passes with an **ad-hoc** signature.
- `hdiutil verify` passes for the published DMG.
- Public GitHub and website downloads matched the local artifact byte-for-byte; production website QA passed in German and English.

## Beta warning

This build is **ad-hoc signed and not notarized by Apple**. macOS may show a Gatekeeper warning on another Mac. Use disposable test folders before exercising destructive cleanup workflows. Notarized Developer ID distribution remains a separate release step.
