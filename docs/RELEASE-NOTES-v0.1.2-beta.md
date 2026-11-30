# Sift 0.1.2 beta

**Published:** 2026-11-30 · https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.2-beta

**Download:** [Sift-0.1.2-beta.dmg](https://github.com/ModernAmusements/sift-macos/releases/download/v0.1.2-beta/Sift-0.1.2-beta.dmg)

**SHA-256:** `c2dec4177f94cf50a02ea2fd8c8c54393e932ad3a10cb7cb0676e0109fa195a1`

## What's new

- **Fixes a crash during very large exact-duplicate scans.** Sift previously accumulated every candidate file, and a crash report showed a 21.66 GB peak footprint before an AttributeGraph abort. Exact scans now stop after **50,000 candidate files** and clearly report the limit.
- File enumeration now skips symlinked directories instead of descending into them, in both scan and allocated-size traversal.
- Includes the **manual Sift self-update check** introduced in 0.1.1. Sift 0.1.1 can detect this release through **Programm-Updates → Nach Sift-Updates suchen**.
- Version **0.1.2** (build **3**).

## Verification

- Universal Release build for **arm64 + x86_64**.
- 28 tests passed: 25 unit tests and 3 UI tests.
- `codesign --verify --deep --strict` passes with an **ad-hoc** signature.
- `hdiutil verify` passes for the published DMG.
- Public GitHub and website downloads matched the local artifact byte-for-byte; production website QA passed in German and English.

## Beta warning

This build is **ad-hoc signed and not notarized by Apple**. macOS may show a Gatekeeper warning on another Mac. Use disposable test folders before exercising destructive cleanup workflows. Notarized Developer ID distribution remains a separate release step.
