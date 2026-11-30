# Sift 0.2.0 beta

**Published:** 2026-11-30 · https://github.com/ModernAmusements/sift-macos/releases/tag/v0.2.0-beta

**Download:** [Sift-0.2.0-beta.dmg](https://github.com/ModernAmusements/sift-macos/releases/download/v0.2.0-beta/Sift-0.2.0-beta.dmg)

**SHA-256:** `57d9198e9baabe02ef5990dbb2239ec62ea4cda40d7c8d3f94f78b4da70f5b21`

## What's new

- **Speicherübersicht.** A new sidebar screen measures allocated bytes for user and system areas: programmes, documents, downloads, desktop, pictures, music, movies, app data, user and system caches/logs, user and system developer data, Trash, temp data and the six largest extra home folders. Used/free, measured areas, residual and APFS overlap are shown separately.
- **From size to action.** Caches and logs open a folder-scoped cleanup; documents, pictures, developer data and system app data open **Groß & alt** with the folder prepared. **Ordner** mode there lists immediate folders with sizes so a large folder can be selected and moved to Trash as a whole. Programmes opens the app manager; Trash opens Finder. The overview itself never deletes anything.
- **Honest APFS accounting.** Temporary data is shown separately and excluded from the main measured sum because apps like Chrome create APFS clones. A test with 267 Chrome `code_sign_clone` copies showed ~389 GB logical size but only **0.12 GB** actual free space after deletion; the UI now warns about this instead of calling clone size real storage.
- **Folder-scan fix.** `/Applications`, `/Library`, `/Library/Developer`, `/Library/Caches` and `/Library/Logs` can now be scanned read-only. The volume root, `/System`, `/usr`, `/bin`, `/sbin`, `/private`, `/dev` and `/cores` remain blocked. The alert names the rejected folder.
- Includes the 0.1.5 one-folder cleanup scan, filtered select-all, persistent selection bar and animated scan progress.
- Version **0.2.0** (build **10**).

## Verification

- Universal Release build for **arm64 + x86_64**, ad-hoc signed.
- `./scripts/verify.sh` green: **42 unit tests + 6 UI tests, 0 failures**, Debug and Release builds succeeded.
- Real measurement on the owner's Mac after cleanup: **609.5 GB measured, 766.4 GB used, 156.9 GB residual, 0 GB overlap**; biggest real items include X-Plane 12 136.7 GB, Desktop 99.6 GB, Application Support 68.4 GB, System Application Support 65.7 GB, LM Studio 56.8 GB, Colima 46.4 GB and `.local` 41.0 GB.
- `hdiutil verify` passes for the published DMG.
- `codesign --verify --deep --strict` passes with an **ad-hoc** signature.
- Not exercised: deleting X-Plane, LM Studio, Colima, login content or system App Support through the app's Trash flow. Those require explicit user selection and were not run.

## Beta warning

This build is **ad-hoc signed and not notarized by Apple**. macOS may show a Gatekeeper warning on another Mac. Use disposable test folders before exercising destructive cleanup workflows. Notarized Developer ID distribution remains a separate release step.
