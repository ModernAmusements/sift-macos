# Learning ledger

## 2026-11-29

- Xcode 26.0 and macOS 26.0 are installed; XcodeGen is available at `/opt/homebrew/bin/xcodegen`.
- Apple's official Xcode MCP bridge is `xcrun mcpbridge`; it requires the owner to allow external agents in Xcode Intelligence settings and an open project.
- The iPhone template has no stored API token. Its only configured MCP was CodeDrift. Sift macOS adds Apple's Xcode MCP and keeps CodeDrift.
- `import libproc` is unavailable in this macOS SDK Swift build; Darwin exposes `proc_pid_rusage`, with `rusage_info_t?` as the rebound pointer type and `vm_size_t` for host page size.
- XcodeGen must be rerun after adding test source files; otherwise Xcode produces an `.xctest` bundle containing only Info.plist and reports that its executable is missing.
- On macOS 26 the copied XCTest runner is killed before bootstrap when `CODE_SIGNING_ALLOWED=NO`. Local UI tests require ad-hoc signing (`CODE_SIGN_IDENTITY=-` / “Sign to Run Locally”). This is now the shared default so Xcode Run/Test works without a team.
- macOS UI-test sidebar rows are exposed through `.any`, not necessarily `.button`.
- `FileSystem.allocatedSize` intentionally measures allocated blocks; tests must not equate logical byte count with on-disk size.
- `MA_WEBSITE` shows a 1.75 s preloader even after `networkidle`; visual QA must wait for its `[role=status]` overlay to detach before screenshots. `scripts/verify-sift.mjs` now handles this.
- Next.js local metadata still correctly uses production `SITE_URL`; QA asserts production Canonicals rather than localhost while testing layout/status locally.
- Universal Release packaging was mounted from the actual website asset path and verified with lipo/codesign/cmp, not inferred from a successful DMG create.
- Public repository publication used `gh repo create sift-macos --public --source=. --remote=origin --push` after scanning for credentials and reviewing staged files. Visibility is PUBLIC on `ModernAmusements/sift-macos`.
- A fresh public clone must regenerate `Sift.xcodeproj` because generated projects are intentionally ignored. This exact clone-and-build path passed on 2026-11-29.
- Universal/ad-hoc packaging is not notarization. `notarytool` requires credentials and public Developer ID distribution needs a `Developer ID Application` identity. The visible Personal Team supports local development only; it cannot supply Developer ID notarization.
- The owner chose a public beta despite those limits. `gh release create v0.1.0-beta --prerelease` uploaded the universal DMG/checksum; GitHub's asset digest and an independent public `curl -fL` download both match `d9a9dcd8f664c69b8f56b534905983ac2636b599018a699d508049843374aa7c`. Never turn this into a notarized-release claim.

## 2026-11-30

- Agent instructions are duplicated in `opencode.json` prompts and `.opencode/agents/*.md`; both must be updated when the shared working method or reading list changes.
- `agents/improvements.md` is the single working-method source; verify references with `grep -rn "improvements.md" AGENTS.md opencode.json .opencode/agents agents docs`.
- On 2026-11-30 the UI test runner timed out twice with “Timed out while enabling automation mode” while the console was unlocked, then passed 2/2 on a later run without any code change. Treat UI testing as host-state-dependent and record the failure rather than assuming a code regression.
- GitHub's `/releases/latest` endpoint excludes prereleases; `/repos/ModernAmusements/sift-macos/releases` returned `v0.1.0-beta` with `prerelease: true`, so Sift parses the release list instead.
- The 0.1.1 crash on 2026-11-30 was an out-of-memory/AttributeGraph abort during an exact duplicate scan: the diagnostic showed a 21.66 GB peak footprint while `DuplicateScanner.exactDuplicates` was hashing. The scanner stored every candidate file before grouping. Cap candidate files and skip symlinked directories rather than treating the SwiftUI abort as the root cause.
- `scripts/verify-sift.mjs` needs Playwright's Chromium; the cache was empty, so `npx playwright install chromium` was required before the QA run.
- The 0.1.2 website deploy uploaded 175 changed assets and produced worker version `d4159edd-2ab3-4681-8346-c8233f4eb4d5`; production `SIFT_QA_BASE=https://modern-amusement.dev node scripts/verify-sift.mjs` passed.
- `LargeFileScanner` is metadata-only and now supports small/all-file scopes; 100,000 matches is a safe memory bound for the filter list. File-type classification is extension-first, with `UTType` as a fallback.
- The 0.1.3 website deploy produced worker version `e8a391b7-5e81-4d6e-862b-573c15fb5964`; production QA and the 0.1.3 DMG download matched the local artifact byte-for-byte.
- The 0.1.4 website deploy produced worker version `2401123f-5db2-4609-adb0-8b0809a9354a`; production QA and the 0.1.4 DMG download matched the local artifact byte-for-byte.
- On the 0.1.5 pass the UI runner first failed before bootstrap with `Timed out while enabling automation mode`, including after quitting a manually launched Sift and relaunching. A later identical run passed all 5 UI tests without a code change. Treat this as host-state behavior, not a code regression or a permanent limitation.
- A typed callback from an actor (`@Sendable` phase/processed updates) is a clean way to drive SwiftUI scan banners without moving traversal to the main actor. Keep the callbacks throttled and ignore stale updates with a scan UUID.
- Folder-scoped cleanup must reject system roots before enumeration; `FileSafety.canTrash` alone is not enough because scanning and trashing are different boundaries.
- The 0.1.5 website deploy uploaded 173 changed assets and produced worker version `6781eb84-3097-4d17-b78f-7cc7e4c74017`; local and production `verify-sift.mjs` passed, and both GitHub and website DMG downloads matched the local artifact byte-for-byte.
- APFS clones break `du`-style accounting: 267 Chrome `code_sign_clone` directories reported ~389 GB logical, but deleting them freed only 0.12 GB (`df` before/after). Never present summed per-file allocated sizes as unique disk usage; keep clone-prone temp data separate and always verify with `df` before/after any deletion.
- Repeated Chrome/Playwright QA launches can leave hundreds of `code_sign_clone` directories in `$TMPDIR/X`; clean them up after website QA and quit Chrome before measuring.
- The 0.2.0 website deploy produced worker version `19819ecd-c52d-49bf-9afb-8a4fb0094b90`; the Sift landing page moved to Playwright Chromium `chromium_headless_shell-1228`, which required `npx playwright install chromium` before local QA. Public GitHub and website DMGs matched `dist/Sift-0.2.0-beta.dmg` byte-for-byte (`57d9198e9baabe02ef5990dbb2239ec62ea4cda40d7c8d3f94f78b4da70f5b21`).
