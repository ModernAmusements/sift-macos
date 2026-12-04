# QA record

## Verified on 2026-11-29 with Xcode 26.0 / macOS 26.0 arm64

Command: `./scripts/verify.sh`

- [x] XcodeGen project generation
- [x] Debug build — **BUILD SUCCEEDED** with the shared local ad-hoc signature
- [x] Unit tests — **16 tests, 0 failures**
- [x] UI smoke tests — **2 tests, 0 failures**
- [x] Release build — **BUILD SUCCEEDED** (local ad-hoc build, not notarized distribution)
- [x] Normal app launch outside the test runner
- [x] Light and dark visual inspection — `docs/screenshots/dashboard-light.png`, `dashboard-dark.png`
- [x] Disposable-fixture exact duplicate and large-file scans (unit tests)
- [x] Protected root/Home/standard-folder checks (unit tests)

The UI tests exercise launch, sidebar navigation to Duplicates/Protection and the initial Cleanup state without destructive selection. macOS sidebar rows are queried as `.any`, not assumed to be buttons.

## 2026-11-30 — harness integration (docs only)

No app source changed. `./scripts/verify.sh` was run to re-check the baseline:

- [x] XcodeGen generation
- [x] Debug build
- [x] Unit tests — **16 tests, 0 failures**
- [x] UI smoke tests — **2 tests, 0 failures** on a rerun; two earlier attempts failed before execution with “Timed out while enabling automation mode” (host-state cause not diagnosed)
- [x] Release build — **BUILD SUCCEEDED**

Final `./scripts/verify.sh` for the harness integration passed: **18 tests (16 unit + 2 UI), 0 failures**, Debug and Release builds succeeded.

## 2026-11-30 — manual Sift self-update check

- Public endpoint check: `curl` against `https://api.github.com/repos/ModernAmusements/sift-macos/releases?per_page=20` returned one published release, `v0.1.0-beta` (`prerelease: true`, `draft: false`).
- Unit tests (injected loader, no network) cover newest-release selection, draft exclusion, tag normalization, an available update, the current beta as up to date, and HTTP 403.
- UI test `testUpdatesShowsSiftUpdateCard` verifies the card and button on **Programm-Updates**.
- Live check: a one-off UI test clicked **Nach Sift-Updates suchen** and observed **Sift 0.1.0 ist aktuell.** against the live GitHub endpoint. The temporary live test was removed; the committed suite stays offline.
- Full `./scripts/verify.sh` after implementation: **26 tests (23 unit + 3 UI), 0 failures**, Debug and Release builds succeeded.
- Not exercised: opening a newer release page from the card, because no newer version is published yet.

## Issues found and fixed

- Test sources were initially added after project generation, producing test bundles without executables; regenerated with XcodeGen.
- A completely unsigned XCTest runner was killed before bootstrap on macOS 26. Shared configuration now defaults to “Sign to Run Locally”, so Xcode Run/Test works without a team.
- The large-file fixture initially confused logical bytes with allocated disk blocks; it now tests allocated-size behavior correctly.
- Primary Liquid Glass buttons needed an explicit orange base fill in dark mode for clear contrast; light/dark screenshots were rechecked.

## Safety protocol

Never test deletion against real Home, Downloads, Projects, Photos or Applications content. Create unique fixtures under `build/Fixtures` or a test temporary directory. Verify protected paths are refused. Leave admin/password prompts to the owner and record cancellation as well as success when exercised.

## Still untested / not claimed

- [ ] Actual Trash round trip and restoration with disposable content
- [ ] Vision similar-photo quality across representative libraries
- [ ] NSFileVersion removal on a versioned document
- [ ] Application uninstall and related-file permissions
- [ ] App Store update lookup and version response variants
- [ ] launchctl enable/disable against a disposable LaunchAgent
- [ ] Periodic/DNS/tmutil admin flows — never run unattended
- [ ] Finder/Dock restarts and folder hide/show on a disposable folder
- [ ] Developer ID signature, notarization, stapling and Gatekeeper distribution

The metadata note “No AppIntents.framework dependency found” is informational: Sift does not use App Intents. No Swift compiler errors remain in the verified builds.

## Website / distribution verification

- `npm run build` in `MA_WEBSITE`: **352 static pages**, including `/de/sift` and `/en/sift`.
- `node scripts/verify-sift.mjs` against the production build on localhost:3100: German desktop 1440 px, German mobile 390 px, English desktop, no horizontal overflow; homepage section and burger-only link found.
- Rendered SEO assertions passed: production Canonical, hreflang en/de, OG image, Twitter summary card, SoftwareApplication JSON-LD and zero-price offer. Sitemap contains both Sift URLs. DMG, checksum and OG asset return 200.
- Screenshots reviewed after waiting for the site's 1.75 s preloader: `MA_WEBSITE/output/sift-qa/`.
- Public DMG mounted from `MA_WEBSITE/public/downloads/`; bit-identical with `dist/`, `codesign --verify --deep --strict` passes, `lipo` reports `x86_64 arm64`, `hdiutil verify` passes.
- At the time of the 0.1.0 check the website was local-only; it was deployed on 2026-11-30 with the 0.1.2 assets. Beta is not notarized.

## Public repository verification

- `gh repo view ModernAmusements/sift-macos --json nameWithOwner,visibility,url,defaultBranchRef` reports **PUBLIC**, branch `main`.
- Initial commit: `89e5c3a` (`Initial Sift for macOS beta`).
- Fresh `git clone --depth 1 https://github.com/ModernAmusements/sift-macos.git`, `xcodegen generate`, and Debug `xcodebuild` completed with **BUILD SUCCEEDED**. No credentials or personal signing config are needed for the default local build.

## Public beta release verification

- `gh release view v0.1.0-beta` confirms a public prerelease with `Sift-0.1.0-beta.dmg` (5,304,649 bytes) and the checksum file.
- GitHub reports the DMG digest `sha256:d9a9dcd8f664c69b8f56b534905983ac2636b599018a699d508049843374aa7c`.
- Independent public `curl -fL` download was byte-identical with `dist/Sift-0.1.0-beta.dmg`; release page returned HTTP 200.
- `security find-identity` still shows no Developer ID Application and `notarytool` has no credentials. The owner explicitly chose this **unnotarized** prerelease; do not describe it as notarized or generally available.

## 0.1.1 beta release verification (2026-11-30)

- `gh release view v0.1.1-beta --json tagName,isPrerelease,assets` confirms a public prerelease with `Sift-0.1.1-beta.dmg` (5,400,981 bytes) and the checksum file. GitHub reports the DMG digest `sha256:b65406aeb898dbc842bac0c7e0a5acb5b0cc2374c01973c73024d6bd5bc18877`.
- Independent public `curl -fL` downloads of the DMG and checksum matched the local files byte-for-byte; `hdiutil verify` passed on the public DMG.
- `./scripts/verify.sh` stayed green: **26 tests (23 unit + 3 UI), 0 failures**, Debug and Release builds succeeded. One UI navigation test failed once and passed on rerun; treat it as the known UI-automation flake, not an app failure.
- Live in-app check on 0.1.1: a temporary UI test clicked **Nach Sift-Updates suchen** and observed **Sift 0.1.1 ist aktuell.** against the published `v0.1.1-beta`. The temporary test was removed; the committed suite stays offline.
- Installed `/Applications/Sift.app` from the universal Release build: **0.1.1 (build 2)**, `x86_64 arm64`, `codesign --verify --deep --strict` passes, self-update strings present. The previous 0.1.0 app was moved to `~/.Trash/Sift-0.1.0-beta-20261130-174033.app`.
- Still ad-hoc signed, not notarized. `MA_WEBSITE` still links the 0.1.0 assets and was not deployed for 0.1.1.

## 2026-11-30 — duplicate-scan crash investigation

- Crash report `Sift-2026-11-30-175143.ips`: SIGABRT in AttributeGraph; the resource diagnostic `Sift_2026-11-30-175055_...cpu_resource.diag` shows a **21.66 GB peak footprint** and 68% CPU while `DuplicateScanner.exactDuplicates` was hashing.
- Root cause: the exact scanner accumulated every candidate file before grouping. Fix: stop at **50,000 candidates**, set `wasTruncated`, and show an exact-scan limit message; file enumeration now calls `skipDescendants()` for symlinked directories in both scan and allocated-size traversal.
- Tests: `testFileSystemSkipsSymbolicLinkDirectories` and `testDuplicateScannerTruncatesAtCandidateLimit`; full suite **28 tests (25 unit + 3 UI), 0 failures**.
- Not reproduced with a synthetic 50,000-file fixture: the cap is proven with a limit of 2. No real user folder was rescanned.

## 0.1.2 beta release verification (2026-11-30)

- Universal Release **0.1.2 (build 3)**; `codesign --verify --deep --strict` passes with an ad-hoc signature; `hdiutil verify` passes; SHA-256 `c2dec4177f94cf50a02ea2fd8c8c54393e932ad3a10cb7cb0676e0109fa195a1`.
- Full `./scripts/verify.sh`: **28 tests (25 unit + 3 UI), 0 failures**, Debug and Release builds succeeded.
- `gh release view v0.1.2-beta` confirms a public prerelease with the DMG and checksum. Public GitHub and website downloads were byte-identical with `dist/Sift-0.1.2-beta.dmg`; both checksum files match.
- Installed `/Applications/Sift.app` is **0.1.2 (build 3)**, universal, code-signature verified. The previous 0.1.1 app was moved to `~/.Trash/Sift-0.1.1-beta-20261130-180123.app`.
- Temporary live unit test: `SiftUpdateService().check(currentVersion: "0.1.1")` against the public release list returned `.available` with `0.1.2-beta`; the test was removed afterwards.
- Website `MA_WEBSITE` commit `9bf2653` deployed as worker version `d4159edd-2ab3-4681-8346-c8233f4eb4d5`. Local and production `verify-sift.mjs` passed; `/de/sift`, `/en/sift`, DMG and checksum return 200; DMG content type is `application/octet-stream`; screenshots reviewed.
- Still ad-hoc signed, not notarized. No Developer ID or notarytool evidence exists.

## 2026-11-30 — file filters and folder breakdown (0.1.4)

- **Groß & alt** supports scopes for large/old, small and all files, plus local filters for file type, size band, age and name. A clickable **Nach Ordner** card shows bytes/counts per top-level folder; a click filters the list and narrows the **Nach Dateityp** totals.
- New tests cover equal/allocated size thresholds, maximum-size filtering, candidate truncation, extension classification, combined type/size/age/name filtering, top-level folder naming and folder filtering. Full suite: **34 tests (30 unit + 4 UI), 0 failures**; Debug and Release builds succeeded.
- UI test `testLargeFilesShowsScopeAndFilters` opens the screen and finds all three scopes plus the scan button.
- One UI run flaked with a scroll hit-point error and passed on rerun; recorded as the known UI-automation instability.
- Not exercised: scanning a real 300 GB Documents folder, choosing it through `NSOpenPanel`, filtering then trashing real files. The scan reads metadata only and stops at 100,000 matches. Both the filters and folder breakdown are released in 0.1.4.
- Local Release build installed at `/Applications/Sift.app` as **0.1.4 (build 5)**; universal, code-signature verified, launched and stayed running. The previous 0.1.3 app was moved to `~/.Trash/Sift-0.1.3-beta-20261130-183537.app`.

## 0.1.3 beta release verification (2026-11-30)

- `gh release view v0.1.3-beta` confirms a public prerelease with `Sift-0.1.3-beta.dmg` (5,534,999 bytes) and the checksum file. GitHub reports `sha256:bc2670ca1b2a27dfeddeda2b3366896496d9f3b93254c705f7604998818ed0fa`.
- Independent public GitHub and website downloads were byte-identical with `dist/Sift-0.1.3-beta.dmg`; `hdiutil verify` passed on both.
- Full `./scripts/verify.sh`: **33 tests (29 unit + 4 UI), 0 failures**, Debug and Release builds succeeded.
- Installed `/Applications/Sift.app` is **0.1.3 (build 4)**, universal, code-signature verified, and stayed running after launch.
- Website commit `9614d98` deployed as worker version `e8a391b7-5e81-4d6e-862b-573c15fb5964`; local and production `verify-sift.mjs` passed, all Sift pages/downloads return 200 and the DMG is `application/octet-stream`.
- Still ad-hoc signed, not notarized. The real 300 GB Documents scan and filtering/trashing real user files were not exercised.

## 0.2.0 beta release verification (2026-11-30)

- `v0.2.0-beta` is a public prerelease with `Sift-0.2.0-beta.dmg` and checksum. DMG SHA-256 `57d9198e9baabe02ef5990dbb2239ec62ea4cda40d7c8d3f94f78b4da70f5b21`; size 6,039,054 bytes.
- Universal Release `x86_64 arm64`, **0.2.0 (build 10)**, ad-hoc signature and `hdiutil verify` pass.
- Full `./scripts/verify.sh`: **42 unit tests + 6 UI tests, 0 failures**, Debug and Release builds succeeded. One earlier UI run failed with the known automation-mode/host flake and passed on rerun.
- Installed `/Applications/Sift.app` as **0.2.0 (build 10)** and launched.
- Website updated to the build-10 DMG/checksum (5.8 MB) and deployed as worker `19819ecd-c52d-49bf-9afb-8a4fb0094b90`; local and production QA passed for both languages, downloads, checksum, sitemap, homepage section and burger link.
- Public GitHub and website downloads were byte-identical with `dist/Sift-0.2.0-beta.dmg`; `hdiutil verify` passed on the public GitHub DMG. GitHub reports digest `sha256:57d9198e9baabe02ef5990dbb2239ec62ea4cda40d7c8d3f94f78b4da70f5b21`.

## 2026-11-30 — APFS clone accounting and Chrome temp cleanup (local 0.2.0 build 10)

- Owner reported that the first storage overview left ~500 GB unaccounted.
- Read-only audit found `$TMPDIR/X/com.google.Chrome.code_sign_clone` containing **268 APFS clones of `Google Chrome.app`**, each about 1.5 GB logical, created 19:27–21:56 during the repeated Chrome/Playwright website QA runs.
- With owner approval, 267 older clones were deleted and the newest was kept. `df` before/after: available 217,107,244 KB → 217,233,488 KB, so only **126,244 KB (~0.12 GB)** was actually freed. The remaining temp folder is about 1.5 GB.
- Conclusion: the 389–421 GB Chrome number was logical clone size, not unique disk usage. The overview now excludes temporary data from the primary measured sum, displays it in a separate card, and names APFS overlap explicitly when it occurs.
- The overview now also measures system `/Library`, `/Library/Developer`, temp, and the six largest extra home entries. Real measurement after cleanup: **609.5 GB measured, 766.4 GB used, 156.9 GB residual, 0 GB overlap**. The largest real items: X-Plane 12 136.7 GB, Desktop 99.6 GB, Application Support 68.4 GB, System Application Support 65.7 GB, LM Studio 56.8 GB, Colima 46.4 GB, `.local` 41.0 GB, Pictures 31.0 GB, Developer 24.2 GB, Applications 18.1 GB.
- `FileSystem.allocatedSize(includeHidden:)` measures hidden files for the overview while cleanup scanners keep the previous hidden-skipping behavior. New test: `testAllocatedSizeCanIncludeHiddenFiles`.
- Full `./scripts/verify.sh`: **42 unit tests + 6 UI tests, 0 failures**, Debug and Release builds succeeded. Universal 0.2.0 (build 10) installed and launched.
- Not exercised: deleting X-Plane, LM Studio, Colima or system App Support through the app-to-Trash flow; those require explicit user selection.

## 2026-11-30 — Speicherübersicht (local 0.2.0)

- New sidebar screen **Speicherübersicht** measures 12 user categories, shows used/free/residual bytes, per-area bars and click-through actions.
- Measurement uses `FileSystem.allocatedSize` on `/Applications`, `~/Applications`, Documents, Downloads, Desktop, Pictures, Music, Movies, `~/Library/Application Support`, `~/Library/Caches`, `~/Library/Logs`, `~/Library/Developer` and `~/.Trash`. Protected system areas and other users are not scanned.
- Real measurement on the owner's Mac: 765.28 GB used, 229.38 GB free, 242.8 GB measured across 10 non-empty areas, 522.47 GB residual. The first run took about 44 s; the progress banner shows area count and elapsed time and can be cancelled.
- Parallel measurement of three areas was tried and took 61 s on the same data, so the sequential implementation was kept.
- New unit tests cover report arithmetic, residual clamping and category URLs/destinations. Full `./scripts/verify.sh`: **37 unit tests + 6 UI tests, 0 failures**, Debug and Release builds succeeded.
- Universal Release **0.2.0 (build 8)**, ad-hoc signed, installed at `/Applications/Sift.app` and launched. Not published.
- Not exercised: clicking a storage row through to a real cleanup or large-file scan in UI automation. The row action code is covered by types/unit tests but not a live click-through.

## 2026-11-30 — folder-scan guard fix (local 0.1.6)

- Owner report: choosing a folder produced “Systemordner werden aus Sicherheitsgründen nicht durchsucht.”
- Cause: `FileSafety.canScanFolder` blocked all of `/Applications` and `/Library`, including `/Library/Caches` and `/Library/Logs`, which are legitimate read-only scan targets.
- Fix: allow `/Applications`, `/Library/Caches`, `/Library/Logs` and `/Library/Application Support/CrashReporter`; keep `/`, `/System`, `/Library` itself, `/usr`, `/bin`, `/sbin`, `/private`, `/dev` and `/cores` blocked. The alert now includes the rejected path and allowed examples.
- Unit tests updated and green: **34 tests, 0 failures**. Full `./scripts/verify.sh` later re-ran green with **34 unit + 5 UI tests**.
- Universal Release **0.1.6 (build 7)**, ad-hoc signed, installed at `/Applications/Sift.app` and launched. Not published.
- Not exercised: clicking through `NSOpenPanel` in a live session and confirming a `/Library/Caches` scan on real data.

## 2026-11-30 — folder scan, bulk selection and scan feedback (0.1.5)

- **Speicher bereinigen** now has a segmented scan area: safe standard locations or one user-selected folder. The folder scan finds `Caches` containers, `.log/.ips/.crash/.diag` files, `.download/.crdownload/.part` older than 24 hours and unmounted `.dmg` older than 30 days. `FileSafety.canScanFolder` refuses `/`, `/System`, `/Library`, `/Applications`, `/usr`, `/bin`, `/sbin`, `/private`, `/dev` and `/cores`.
- Bulk selection is explicit in cleanup, large files, duplicates and protection. "Alle auswählen" applies to the current filter; no item is selected automatically. A persistent bottom bar shows count, bytes, Trash progress and the action.
- Scan progress is reported by `CleanupScanner`, `LargeFileScanner` and `DuplicateScanner`, and rendered by `ScanActivityBanner` with phase text, processed count, elapsed time and a Reduce-Motion-aware sweep.
- `AppModel` now owns the duplicate, large-file and document-version models, so results and selections survive sidebar navigation. `RootView` no longer resets the detail view on every selection change.
- New unit tests: `testFileSafetyAllowsUserFoldersButBlocksSystemRoots`, `testCleanupScannerFindsCandidatesInSingleFolder`, `testCleanupScannerFolderLimitTruncates`, `testCleanupScannerRefusesSystemFolder`.
- `./scripts/verify.sh` green: **34 unit tests + 5 UI tests, 0 failures**, Debug and Release builds succeeded. The UI runner initially timed out with `Timed out while enabling automation mode` on several attempts, then all five UI tests passed after the host recovered. No app code changed between the failed and passing UI runs.
- Debug and Release builds succeeded. Universal Release **0.1.5 (build 6)**, `x86_64 arm64`, ad-hoc signature verified.
- `hdiutil verify` passed for `dist/Sift-0.1.5-beta.dmg`; SHA-256 `53890004686312ea6e63bb2b3d4d3c2396ac2c4cde83426f61686e8ccfd4975a`.
- Installed `/Applications/Sift.app` is **0.1.5 (build 6)** and stayed running after launch. The previous 0.1.4 app was moved to `~/.Trash/`.
- `gh release view v0.1.5-beta` confirms a public prerelease with the DMG and checksum; GitHub reports `sha256:53890004686312ea6e63bb2b3d4d3c2396ac2c4cde83426f61686e8ccfd4975a`.
- Independent public GitHub and website downloads were byte-identical with `dist/Sift-0.1.5-beta.dmg`; `hdiutil verify` passed on both. The website commit `8b09f3e` deployed as worker version `6781eb84-3097-4d17-b78f-7cc7e4c74017`, and production QA passed for both languages, downloads, checksum, sitemap, homepage section and burger link.
- **UI tests passed:** all five, including the new `testCleanupShowsScanScopeControl`, passed in 29.6 s after the host recovered from the earlier automation-mode timeout.
- Not exercised: choosing a real folder through `NSOpenPanel` and trashing a large real selection.

## 0.1.4 beta release verification (2026-11-30)

- `gh release view v0.1.4-beta` confirms a public prerelease with `Sift-0.1.4-beta.dmg` (5,574,326 bytes) and the checksum file. GitHub reports `sha256:c53ee8069ee243e0aa742373ed46750916edca6dc948fa303be97a5763aa795e`.
- Independent public GitHub and website downloads were byte-identical with `dist/Sift-0.1.4-beta.dmg`; `hdiutil verify` passed on both.
- Full `./scripts/verify.sh`: **34 tests (30 unit + 4 UI), 0 failures**, Debug and Release builds succeeded.
- Installed `/Applications/Sift.app` is **0.1.4 (build 5)**, universal, code-signature verified, and stayed running after launch.
- Website commit `e21f2b1` deployed as worker version `2401123f-5db2-4609-adb0-8b0809a9354a`; local and production `verify-sift.mjs` passed, all Sift pages/downloads return 200 and the DMG is `application/octet-stream`.
- Still ad-hoc signed, not notarized. The real 300 GB Documents scan and filtering/trashing real user files were not exercised.

## 2026-12-04 — Groß & alt sort control (local, unreleased)

- Added an explicit **Sortierung** picker to **Groß & alt** (Größe absteigend/aufsteigend, Name, Neueste/Älteste). Default remains size descending (“biggest files” first).
- Unit test added: `testLargeFileSortOrders` in `Tests/SiftTests/SiftTests.swift`.
- [x] `xcodegen generate`
- [x] Debug build — **BUILD SUCCEEDED**
- [x] Unit tests — `xcodebuild ... test -only-testing:SiftTests` **43 tests, 0 failures** (includes the new sort test)
- [x] Release build — **BUILD SUCCEEDED** (`CODE_SIGNING_ALLOWED=YES`, local ad-hoc)
- [ ] `./scripts/verify.sh` full pass — **not green this run**. The script completed generation + Debug build but failed during the UI-test stage: all 6 UI tests failed with `No matches found for first query match sequence ... "sidebar-*"`, and a focused rerun of `testLargeFilesShowsScopeAndFilters` failed the same way. This matches host/UI-automation instability seen before; no app code was changed after the failures. Treat as unverified UI/automation state, not proof of a product regression.
- [ ] Manual disposable-folder check of the new sort picker (UI wiring/selection behavior) — not exercised.
