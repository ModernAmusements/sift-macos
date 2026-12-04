# Sift macOS — project context

**Status:** **Public 0.2.0 (build 10)** with the folder-scan guard fix, Speicherübersicht and complete home/temp/system measurement; installed at `/Applications/Sift.app`. Native implementation with verified Xcode Debug/Release and universal Release builds, **42 unit tests + 6 UI tests passing**. `./scripts/verify.sh` is green on 2026-11-30 (48 tests); the UI runner initially timed out enabling macOS automation mode and passed after the host recovered. Normal launch verified. Destructive/admin/network flows not listed as exercised in `docs/QA.md` remain unverified; do not infer production or notarization readiness.

## Product

Sift is a German-language, local-first macOS cleaner based visually on the owner's Sift iPhone app. It provides a storage overview with measured user-folder sizes and click-through cleanup actions, user cleanup in safe standard locations or one chosen folder, exact/similar duplicates, large/old files with size/type/age/name filters plus folder and type breakdowns, document versions, app uninstall, App Store update checks, a manual Sift self-update check, real process memory and normal app termination, user LaunchAgents, native maintenance, local protection findings, Time Machine snapshots, folder visibility, Finder/Dock customization and privacy settings. Cleanup, file, duplicate and protection results support explicit filtered select-all and a persistent selection/action bar.

## Architecture

- `AppModel` owns persistent cleanup/protection/duplicate/large-file/document-version view models and storage snapshots, so scans survive sidebar navigation.
- `RootView` is a native `NavigationSplitView` with grouped sidebar sections.
- Scanner actors return Sendable value models and typed progress callbacks. Views and mutation confirmation remain on the main actor.
- `TrashService` centralizes ordinary mutations with progress callbacks; `FileSafety` blocks root, Home, Library, standard user folders, Apple/system paths and the running Sift bundle, and refuses system roots for folder scans.
- `CleanupScanner` supports safe standard locations and one user-selected folder (Caches containers, logs/crash reports, partial downloads, old unmounted DMGs) with a 20,000-candidate limit.
- `DuplicateScanner` uses streamed SHA-256 for exact copies and thumbnail-sized Vision prints for same-day similar images. Exact scans stop at 50,000 candidate files and symlinked directories are never traversed.
- `LargeFileScanner` supports large/old, small and all-file scopes, stops at 100,000 matches and feeds local type/size/age/name filters plus per-folder and per-type totals.
- `MemoryService` reads Mach VM statistics and process footprints; no RAM purge exists.
- `ProcessRunner` is the shared wrapper for ordinary commands and admin authorization; `CleanupScanner` runs `hdiutil info -plist` directly so plist stdout stays separate from stderr. Admin operations use macOS authorization via `osascript` with individually shell-quoted arguments.
- `AppUpdateService` and `SiftUpdateService` are the only `URLSession` users; both run only after a button press.

## Current constraints / honest limits

- No language-resource stripping: changing signed app bundles is intentionally excluded.
- No Moonlock engine or cloud malware signatures. Findings are heuristic/Gatekeeper review hints only.
- Background/adware monitoring works only while Sift runs; there is no launch daemon.
- App updates support App Store receipts only and open Apple's store page; other update mechanisms are not checked.
- Sift's self-update check reads only the public GitHub release list, compares versions locally and opens the release page. It never downloads or installs an update automatically.
- Deleting document versions is irreversible and clearly labelled. Time Machine changes require admin authorization.
- DMG candidates are older than 30 days and excluded when `hdiutil` reports them mounted; “unused” remains a user decision.
- Caches of currently running apps are excluded. Other apps may recreate cleaned caches.

## Distribution / website

- Verified Release app installed at `/Applications/Sift.app` as 0.1.5 (build 6).
- Universal Release (`x86_64 arm64`) built and signature-verified. `dist/Sift-0.1.5-beta.dmg` passes `hdiutil verify`; SHA-256 `53890004686312ea6e63bb2b3d4d3c2396ac2c4cde83426f61686e8ccfd4975a`.
- Beta is ad-hoc signed, not notarized. Website copy states this explicitly.
- `MA_WEBSITE` contains a bilingual `/[lang]/sift` Next.js landing page, download/checksum assets, 1200×630 OG image, metadata/JSON-LD/sitemap entries, homepage `SiftHomeSection`, and a burger-menu-only Sift link. `npm run build` succeeded; `node scripts/verify-sift.mjs` passed local and production responsive/SEO/download checks. The 0.2.0 landing assets were deployed on 2026-11-30; production worker version `19819ecd-c52d-49bf-9afb-8a4fb0094b90`. See `docs/INSTALL.md` and `docs/RELEASE.md`.

## Public repository

- **https://github.com/ModernAmusements/sift-macos** — `PUBLIC`, default branch `main`, initial commit `89e5c3a` (`Initial Sift for macOS beta`). A following documentation commit records session completion.
- Pre-publication check: no API tokens, Local.xcconfig or Developer identities. Generated `build/`, `dist/`, `Sift.xcodeproj` and CodeDrift index are ignored.
- A fresh `git clone --depth 1` of the public URL passed `xcodegen generate` and an arm64 Debug `xcodebuild` on 2026-11-29. The temporary clone and its DerivedData were removed.
- `MA_WEBSITE` changes remain in the separate website repository; the Sift landing page and download assets were updated and deployed on 2026-11-30.
- **Public beta release published 2026-11-29:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.0-beta is a prerelease with the universal DMG and `.sha256`. The owner explicitly chose an unnotarized public beta after confirming Personal Team/local development. Release copy states **ad-hoc signed, not notarized** and recommends disposable test folders. Public `curl -fL` download matched the local artifact byte-for-byte; SHA-256 `d9a9dcd8f664c69b8f56b534905983ac2636b599018a699d508049843374aa7c`. No notarization or paid Developer ID is claimed. A future notarized release still requires Developer ID Application + notarytool credentials.
- **Public beta 0.1.1 published 2026-11-30:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.1-beta adds the manual Sift self-update check. DMG SHA-256 `b65406aeb898dbc842bac0c7e0a5acb5b0cc2374c01973c73024d6bd5bc18877`. Public `curl -fL` download matched the local artifact byte-for-byte; the universal Release app is installed at `/Applications/Sift.app` as 0.1.1 (build 2). Still ad-hoc signed, not notarized; the website still links the 0.1.0 assets until updated separately.
- **Public beta 0.1.2 published 2026-11-30:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.2-beta is the duplicate-scan memory-bound hotfix. DMG SHA-256 `c2dec4177f94cf50a02ea2fd8c8c54393e932ad3a10cb7cb0676e0109fa195a1`. Public GitHub and website downloads matched the local artifact byte-for-byte; the universal build is installed at `/Applications/Sift.app` as 0.1.2 (build 3). Still ad-hoc signed, not notarized.
- **Public beta 0.1.3 published 2026-11-30:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.3-beta adds the file filters. DMG SHA-256 `bc2670ca1b2a27dfeddeda2b3366896496d9f3b93254c705f7604998818ed0fa`. Public GitHub and website downloads matched the local artifact byte-for-byte; installed at `/Applications/Sift.app` as 0.1.3 (build 4). Still ad-hoc signed, not notarized.
- **Public beta 0.1.4 published 2026-11-30:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.4-beta adds the top-level folder breakdown. DMG SHA-256 `c53ee8069ee243e0aa742373ed46750916edca6dc948fa303be97a5763aa795e`. Public GitHub and website downloads matched the local artifact byte-for-byte; installed at `/Applications/Sift.app` as 0.1.4 (build 5). Still ad-hoc signed, not notarized.
- **Public beta 0.2.0 published 2026-11-30:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.2.0-beta adds the measured Speicherübersicht, whole-folder mode, system `/Library`/temp/extra-home accounting and APFS-clone-aware temp handling. DMG SHA-256 `57d9198e9baabe02ef5990dbb2239ec62ea4cda40d7c8d3f94f78b4da70f5b21`. Installed at `/Applications/Sift.app` as 0.2.0 (build 10). Website worker `19819ecd-c52d-49bf-9afb-8a4fb0094b90`; production QA passed. Still ad-hoc signed, not notarized.
- **Public beta 0.1.5 published 2026-11-30:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.5-beta adds one-folder cleanup scans, filtered select-all, a persistent selection/action bar and animated scan progress. DMG SHA-256 `53890004686312ea6e63bb2b3d4d3c2396ac2c4cde83426f61686e8ccfd4975a`. Public GitHub and website downloads matched the local artifact byte-for-byte; installed at `/Applications/Sift.app` as 0.1.5 (build 6). Website commit `8b09f3e` deployed as worker version `6781eb84-3097-4d17-b78f-7cc7e4c74017`. Still ad-hoc signed, not notarized.

## Latest session — 2026-12-04

- Added an explicit **Sortierung** picker in **Groß & alt** for biggest-file workflows: Größe absteigend (default), Größe aufsteigend, Name, Neueste zuerst, Älteste zuerst. Sorting is applied after local filters; “Alle auswählen” still applies to visible filtered results.
- Added `testLargeFileSortOrders` in `Tests/SiftTests/SiftTests.swift`.
- Verified: `xcodegen generate`, Debug build, `xcodebuild ... test -only-testing:SiftTests` (**43 tests, 0 failures**), Release build. `./scripts/verify.sh` was **not green**: UI stage failed with the known automation/sidebar lookup flake (`sidebar-*` not found), and a focused rerun of `testLargeFilesShowsScopeAndFilters` failed the same way. No app code changed after those failures.
- Not exercised: manual disposable-folder check of the new sort picker in the running app, and full green UI/verify run.

## Previous session — 2026-11-30

- Fixed the folder-scan rejection: `/Applications`, `/Library/Caches`, `/Library/Logs` and `/Library/Application Support/CrashReporter` are now allowed for read-only scans, while `/Library`, `/System`, `/usr`, `/bin`, `/sbin`, `/private`, `/dev`, `/cores` and the volume root remain blocked. The alert now names the rejected path and suggests allowed locations.
- Added **Speicherübersicht** with measured allocated bytes, per-area bars and click-through actions: caches/logs open a folder-scoped cleanup, documents/pictures/developer data open Groß & alt, programmes open the app manager, Trash opens Finder. The measurement is explicit, sequential, cancellable and read-only.
- Expanded the overview to system `/Library`, `/Library/Developer`, temp data and the largest six extra home folders (X-Plane, LM Studio, Colima, `.local`, …), and added the folder-scope in Groß & alt for deleting whole directories.
- Root-caused the missing ~500 GB: the 12-category overview skipped home-root/hidden folders, system `/Library` and temp data. The Chrome temp folder held 268 APFS clones of `Google Chrome.app`; deleting 267 clones freed only **0.12 GB** because the blocks were shared. Temp data is now shown separately and excluded from the primary measured sum.
- Current real measurement: **609.5 GB measured, 766.4 GB used, 156.9 GB residual, 0 GB overlap** after deleting the clone copies. The remaining residual includes system volumes, snapshots and files the app does not enumerate.
- Published `v0.2.0-beta`, installed 0.2.0 (build 10) and deployed the website as worker `19819ecd-c52d-49bf-9afb-8a4fb0094b90`; local, GitHub and website DMGs must match SHA-256 `57d9198e9baabe02ef5990dbb2239ec62ea4cda40d7c8d3f94f78b4da70f5b21`.
- Added one-folder cleanup scans, filtered select-all across the scan screens, a persistent selection/action bar, typed scan progress with an animated Reduce-Motion-aware banner, responsive scan/filter layouts and navigation-persistent scan models (0.1.5).
- `./scripts/verify.sh` green: 34 unit + 5 UI tests pass; Debug, Release and universal Release builds succeeded. The UI runner initially timed out enabling macOS automation mode, then all five passed after the host recovered.
- Published `v0.1.5-beta` with the universal DMG/checksum, installed 0.1.5 locally and deployed the updated website; GitHub and website downloads were byte-identical with SHA-256 `53890004686312ea6e63bb2b3d4d3c2396ac2c4cde83426f61686e8ccfd4975a`.
- Added the manual Sift self-update check (0.1.1).
- Fixed a 21.66 GB exact-duplicate scan crash by capping candidates at 50,000 and skipping symlinked directories (0.1.2).
- Added large/small/all-file scopes, file-type/size/age/name filters and per-type totals (0.1.3).
- Added the top-level folder breakdown with click-to-filter and folder-scoped type totals (0.1.4).
- Published 0.1.1–0.1.4 as ad-hoc, unnotarized GitHub prereleases, installed 0.1.4 and deployed the website. Public GitHub and website downloads were verified byte-identical.
- 34 tests pass (30 unit + 4 UI). Dev ports 3000/3100/3199 are free and no Next/Wrangler processes remain.

## Build

```bash
xcodegen generate
xcodebuild -project Sift.xcodeproj -scheme Sift -destination 'platform=macOS' build
xcodebuild -project Sift.xcodeproj -scheme Sift -destination 'platform=macOS' test
```

The shared default is ad-hoc “Sign to Run Locally” so Xcode Run and the macOS XCTest runner work without a team. Distribution signing belongs in gitignored `Config/Local.xcconfig` (`DEVELOPMENT_TEAM`, `SIFT_SIGNING_IDENTITY`). Do not copy personal identities from the iPhone project. Debug-only launch arguments `-siftLight` and `-siftDark` pin appearance for screenshots.

## Next

- Next session: review the real space hogs with the owner (X-Plane 12 136.7 GB, Desktop 99.6 GB, Application Support 68.4 GB, System Application Support 65.7 GB, LM Studio 56.8 GB, Colima 46.4 GB, `.local` 41.0 GB, Pictures 31.0 GB). Do not delete any of them without an explicit per-folder confirmation.
- Still open: the app moves folders to Trash but does not empty Trash; add/verify an explicit Trash-empty flow only if requested. The system `/Library/Developer` measurement (10.1 GB) undercounts the `du` result (51 GB); investigate symlinks/hidden/allocated-size differences.
- Refresh dashboard/website screenshots (still from 0.1.4/0.1.5) and keep the known UI-automation flake recorded.
- Candidate other steps: scan report export (CSV/JSON), Quick Look preview, keep the folder-mode deletion flow in UI tests.
