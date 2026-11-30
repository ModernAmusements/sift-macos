# Sift 0.1.3 beta

**Published:** 2026-11-30 · https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.3-beta

**Download:** [Sift-0.1.3-beta.dmg](https://github.com/ModernAmusements/sift-macos/releases/download/v0.1.3-beta/Sift-0.1.3-beta.dmg)

**SHA-256:** `bc2670ca1b2a27dfeddeda2b3366896496d9f3b93254c705f7604998818ed0fa`

## What's new

- **File filters in Groß & alt.** Choose **Groß & alt**, **Kleine Dateien** or **Alle Dateien**, then filter results by file type, size band, age and name.
- **Per-type breakdown.** A clickable **Nach Dateityp** card shows how many files and how many bytes each category takes — useful for a large Documents folder.
- Scans read metadata only, never file contents, and stop at **100,000 matches** with a visible truncation warning.
- Includes the 0.1.2 duplicate-scan memory fix and the 0.1.1 manual self-update check.
- Version **0.1.3** (build **4**).

## Verification

- Universal Release build for **arm64 + x86_64**.
- 33 tests passed: 29 unit tests and 4 UI tests.
- `codesign --verify --deep --strict` passes with an **ad-hoc** signature.
- `hdiutil verify` passes for the published DMG.
- Public GitHub and website downloads matched the local artifact byte-for-byte; production website QA passed in German and English.

## Beta warning

This build is **ad-hoc signed and not notarized by Apple**. macOS may show a Gatekeeper warning on another Mac. Use disposable test folders before exercising destructive cleanup workflows. Notarized Developer ID distribution remains a separate release step.
