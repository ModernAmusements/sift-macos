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
