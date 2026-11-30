# Decisions

## 2026-11-29 — Native direct-distribution macOS app

- SwiftUI + AppKit, macOS 14+, Swift 5 language mode, XcodeGen. No third-party app dependencies.
- Bundle ID `dev.modernamusement.sift.macos` avoids colliding with the iPhone template.
- App Sandbox is disabled because user-selected Home cleanup, launchctl and system maintenance cannot provide the requested workflows in a sandbox. Hardened Runtime remains enabled. This is not represented as App Store compatible.

## 2026-11-29 — Safety and product truth

- Trash is the ordinary mutation boundary. No automatic emptying of Trash.
- Duplicate suggestions keep the oldest item but are not selected until the user asks for suggested copies.
- Exact duplicates require equal size and full SHA-256, not a perceptual hash.
- Similar images use local Vision feature prints, conservative distance `< 8`, same-day constraint and at most 400 images per scan; truncation is visible.
- RAM cleanup only terminates selected user apps normally. No purge command or synthetic memory pressure.
- Protection is a local heuristic/Gatekeeper review surface, not a replacement for XProtect or a commercial signature engine.
- Background and real-time protection operate only while Sift is running and are opt-in.
- Native periodic, DNS, launchctl and tmutil operations use direct Process arguments or AppleScript administrator authorization with robust shell quoting.

## 2026-11-29 — Privacy and updates

- Everything is local except manually triggered update checks. App Store bundle IDs go to `itunes.apple.com`; no credentials are needed or stored. The manual Sift GitHub release check was added on 2026-11-30.
- Sift does not auto-install updates and does not claim to update non-App-Store software.

## 2026-11-29 — Brand

- The owner's Neo Grotesque-P5M5 font, Sift lockup, MA wordmark and icon were reused from the explicitly named iPhone template.
- macOS keeps native split navigation and compact controls rather than copying iPhone tab/push layouts literally. The same monochrome/orange tokens, typography, cards and motion apply.
- Primary macOS 26 glass buttons retain an explicit orange base fill because tint-only glass was visually too dark in the first dark-mode screenshot.

## 2026-11-29 — Local Xcode signing

- Shared signing defaults to `-` (ad-hoc / Sign to Run Locally). macOS 26 kills an entirely unsigned copied XCTest runner before bootstrap, and the owner should be able to use ordinary Xcode Run/Test without command-line overrides.
- `Config/Local.xcconfig` remains the override for a team and distribution identity. Local ad-hoc Release success is not Developer ID/notarization evidence.

## 2026-11-29 — Public source repository

- The owner explicitly requested `git init` and public GitHub publication. Repository: `ModernAmusements/sift-macos`, branch `main`.
- Publish source, tests, agent harness, docs and owner-approved brand assets. Keep DMGs/build output, generated Xcode project, CodeDrift state and personal signing out of git.
- Website work remains in the separate existing `MA_WEBSITE` repository and is not deployed by the app-repository publication.
- Verify public usability with a fresh depth-one clone + XcodeGen + Debug build, not just remote HTTP status.
- The owner explicitly selected a public prerelease without notarization. `v0.1.0-beta` is therefore published with a prominent ad-hoc/not-notarized warning, test-folder guidance and SHA-256. A future generally available notarized release remains a separate Developer ID step.

## 2026-11-30 — Shared working method

- `agents/improvements.md` is the canonical operating procedure for non-trivial changes; `AGENTS.md`, `opencode.json` and every `.opencode/agents/*.md` reference it.
- The definition of done stays strict: `./scripts/verify.sh` covers XcodeGen generation, Debug, unit/UI tests and Release before completion.
- Architecture wording was corrected: `ProcessRunner` is the shared command wrapper, while `CleanupScanner` runs `hdiutil info -plist` directly to keep plist stdout separate from stderr.

## 2026-11-30 — Manual Sift self-update check

- The owner explicitly approved a second user-triggered network flow: Sift reads the public GitHub release list to compare its installed version.
- The check uses `https://api.github.com/repos/ModernAmusements/sift-macos/releases?per_page=20`, not `/releases/latest`, because the current beta is a prerelease and `latest` excludes prereleases.
- The request is unauthenticated, sends no inventory and uses the `Sift-macOS` user agent. It runs only after **Nach Sift-Updates suchen** and never auto-installs; **Release öffnen** hands off to the browser.
- Version comparison ignores prerelease suffixes through `VersionComparator`, so installed 0.1.0 treats published `v0.1.0-beta` as current rather than newer.

## 2026-11-30 — 0.1.1 beta release

- The owner chose to install the new build and publish an unnotarized 0.1.1 prerelease so the self-update check has a real newer release to find.
- Version 0.1.1, build 2, universal arm64 + x86_64, ad-hoc signed. No Developer ID signature or notarization is claimed.
- `MA_WEBSITE` was not updated or deployed for 0.1.1; the public site still serves the 0.1.0 download assets.

## 2026-11-30 — Duplicate-scan memory bound

- A 0.1.1 crash report showed a 21.66 GB peak footprint and an AttributeGraph/SIGABRT abort while an exact duplicate scan was running.
- Exact duplicate scans now stop at 50,000 candidate files and set `wasTruncated`; the Duplicates view explains the limit instead of showing the Vision-only truncation copy.
- File enumeration now calls `skipDescendants()` for symlinked directories in both scan and allocated-size traversal. A fixture test proves a linked directory’s file is visited once and the link itself is not scanned.
- 25 unit tests and 3 UI tests pass after the fix.

## 2026-11-30 — 0.1.2 beta hotfix

- The owner chose a public 0.1.2 hotfix after the 0.1.1 duplicate-scan crash, rather than silently replacing the 0.1.1 asset.
- Version 0.1.2, build 3, universal arm64 + x86_64, ad-hoc signed. No Developer ID signature or notarization is claimed.
- The website was updated to the 0.1.2 DMG/checksum, committed as `9bf2653`, and deployed on 2026-11-30 as worker version `d4159edd-2ab3-4681-8346-c8233f4eb4d5`.

## 2026-11-30 — File filters in Groß & alt

- The existing Groß & alt screen was extended instead of adding a separate filter screen.
- Scopes: large/old (existing behavior), small files up to a chosen maximum, and all files.
- Results filter locally by file-type category, size band, age and name; a clickable type breakdown shows count and bytes per type.
- The scanner reads metadata only, stops at 100,000 matches and reports truncation. The feature is released in 0.1.3.

## 2026-11-30 — Folder breakdown

- **Groß & alt** aggregates scanned files by their first path component relative to the selected root; direct files use “Direkt im Ordner”.
- Clicking a folder row filters the file list and narrows the type totals to that folder. “Alle Ordner” clears it.
- 30 unit tests and 4 UI tests pass. Released in 0.1.4 (build 5).

## 2026-11-30 — 0.1.4 beta release

- The owner approved publishing the folder-breakdown build.
- Version 0.1.4, build 5, universal arm64 + x86_64, ad-hoc signed. No Developer ID signature or notarization is claimed.
- The website was updated to the 0.1.4 DMG/checksum, committed as `e21f2b1`, and deployed on 2026-11-30 as worker version `2401123f-5db2-4609-adb0-8b0809a9354a`.

## 2026-11-30 — Folder-scoped cleanup and bulk selection (0.1.5)

- **Speicher bereinigen** gained an explicit scope switch: safe standard locations or one user-selected folder. The folder scan applies the same transparent categories (Caches containers, logs, partial downloads, old DMGs), stops at 20,000 candidates and refuses system roots through `FileSafety.canScanFolder`. It never selects anything automatically.
- Every result list now has an explicit **Alle auswählen** for the current filter: cleanup findings, large files, duplicate suggestions and protection findings. “All” means all filtered rows, not only rendered rows.
- A persistent bottom action bar keeps selected count, bytes, progress and the Trash action visible for long lists. Large-file and duplicate trash operations report per-item progress.
- Scan feedback is now a shared Reduce-Motion-aware banner with phase text and elapsed time. The previous result stays visible during a rescan.
- `DuplicatesViewModel`, `LargeFilesViewModel` and `DocumentVersionsViewModel` moved into `AppModel`, so scans and selections survive sidebar navigation.
- Version 0.1.5, build 6.

## 2026-11-30 — 0.2.0 beta release

- The owner requested a session-end release of the current version; version 0.2.0, build 10, universal arm64 + x86_64, ad-hoc signed. No Developer ID signature or notarization is claimed.
- `v0.2.0-beta` is a public prerelease with the universal DMG and checksum; DMG SHA-256 `57d9198e9baabe02ef5990dbb2239ec62ea4cda40d7c8d3f94f78b4da70f5b21`, size 6,039,054 bytes.
- Public GitHub and website downloads matched the local artifact byte-for-byte; the website was deployed as worker `19819ecd-c52d-49bf-9afb-8a4fb0094b90` and production QA passed.
- Full `./scripts/verify.sh` is green: 42 unit + 6 UI tests, 0 failures. Installed `/Applications/Sift.app` is 0.2.0 (build 10).

## 2026-11-30 — APFS clone accounting (local 0.2.0 build 10)

- The first 12-category overview omitted home-root/hidden folders, system `/Library` and temp data, leaving roughly 500 GB unexplained.
- The audit found 268 Chrome `code_sign_clone` directories, each a 1.5 GB logical APFS clone. Deleting 267 of them freed only 0.12 GB; the reported 389–421 GB was shared-block logical size. This is now a documented example, not a claim that the folder held 389 GB of unique data.
- Temporary data is measured but excluded from the primary “Gemessene Bereiche” sum and shown in a separate card. The overview names APFS overlap when measured bytes exceed the volume used.
- The overview now measures system `/Library` app/cache/log/developer areas and the six largest extra home entries. `FileSystem.allocatedSize(includeHidden:)` is used for the overview; cleanup scanners keep hidden-file skipping.
- The Chrome temp copies were created by our own repeated Chrome/Playwright QA runs. The 267 old copies were deleted with the owner's approval; the newest copy was kept.
- Version 0.2.0, build 10. Published as `v0.2.0-beta`; installed locally. Website worker `19819ecd-c52d-49bf-9afb-8a4fb0094b90`. Still ad-hoc signed, not notarized.

## 2026-11-30 — Speicherübersicht (local 0.2.0)

- The overview measures allocated bytes for a fixed list of readable user locations: `/Applications` + `~/Applications`, Documents, Downloads, Desktop, Pictures, Music, Movies, Application Support, Caches, Logs, Developer and `~/.Trash`.
- It does not scan protected system areas or other users and does not present a guessed “System Data” figure. The gray residual is explicitly “Nicht einzeln erfasst” and equals used capacity minus measured bytes, clamped at zero.
- Measurement runs sequentially and is cancellable; parallel measurement was tried and made the real 242 GB pass slower (61 s vs 44 s), so the sequential service stayed.
- Rows are actions, not selections: Caches/Logs open a folder-scoped cleanup, other user folders open Groß & alt, Programme opens the app manager, Trash opens Finder. Nothing is deleted from the overview.
- Version 0.2.0, build 8. Installed locally; not published until approved.

## 2026-11-30 — Folder-scan guard relaxed (0.1.6 local hotfix)

- The initial 0.1.5 folder guard rejected the whole of `/Applications` and `/Library`, including the cache/log folders a Mac cleaner user is likely to choose. The owner reported the resulting “Systemordner” alert.
- Read-only scans are now allowed in `/Applications`, `/Library/Caches`, `/Library/Logs` and `/Library/Application Support/CrashReporter`. `/`, `/System`, `/Library` itself, `/usr`, `/bin`, `/sbin`, `/private`, `/dev` and `/cores` remain blocked. `FileSafety.canTrash` remains the mutation boundary.
- The rejection alert includes the selected path and names allowed locations instead of a generic message.
- Version 0.1.6, build 7. Installed locally; not published until the owner confirms the folder flow.

## 2026-11-30 — 0.1.5 beta release

- The owner approved a full deploy after the folder-scan/bulk-selection pass.
- Version 0.1.5, build 6, universal arm64 + x86_64, ad-hoc signed. No Developer ID signature or notarization is claimed.
- `v0.1.5-beta` is a public prerelease with the universal DMG and checksum; GitHub and website downloads are byte-identical (`53890004686312ea6e63bb2b3d4d3c2396ac2c4cde83426f61686e8ccfd4975a`).
- The website was updated to the 0.1.5 DMG/checksum, committed as `8b09f3e`, and deployed on 2026-11-30 as worker version `6781eb84-3097-4d17-b78f-7cc7e4c74017`.
- `./scripts/verify.sh` is green: 34 unit tests + 5 UI tests, 0 failures. The UI runner initially timed out enabling automation mode, then passed all five after the host recovered without a code change.

## 2026-11-30 — 0.1.3 beta release

- The owner approved publishing the file-filter build after testing the local 0.1.3.
- Version 0.1.3, build 4, universal arm64 + x86_64, ad-hoc signed. No Developer ID signature or notarization is claimed.
- The website was updated to the 0.1.3 DMG/checksum, committed as `9614d98`, and deployed on 2026-11-30 as worker version `e8a391b7-5e81-4d6e-862b-573c15fb5964`.
