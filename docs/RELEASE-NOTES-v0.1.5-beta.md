# Sift 0.1.5 beta

**Published:** 2026-11-30 · https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.5-beta

**Download:** [Sift-0.1.5-beta.dmg](https://github.com/ModernAmusements/sift-macos/releases/download/v0.1.5-beta/Sift-0.1.5-beta.dmg)

**SHA-256:** `53890004686312ea6e63bb2b3d4d3c2396ac2c4cde83426f61686e8ccfd4975a`

## What's new

- **One-folder cleanup scan.** In **Speicher bereinigen**, switch the scan area from the safe standard locations to one chosen folder. Sift applies the same transparent rules there: cache containers named `Caches`, protocol/crash files, partial downloads older than 24 hours and unmounted DMGs older than 30 days. System roots are refused.
- **Select all without clicking every row.** Cleanup, **Groß & alt**, Duplicates and Protection now offer **Alle auswählen** for the current filter. “All” means all filtered results, not only the rows currently on screen.
- **Persistent selection bar.** Selected count, bytes, Trash state and the Trash action stay visible at the bottom of long lists. Large-file and duplicate Trash operations report per-file progress.
- **Animated scan feedback.** Long scans show a calm accent sweep, the current phase, the processed-file count where available and elapsed time. The previous result stays visible while rescanning. Reduce Motion replaces the sweep with a static bar.
- **UI and state fixes.** The scan cards no longer overflow at the minimum window width; the filter controls are reflowed; the cleanup category border now reflects the enabled category instead of the result filter; scans and selections survive switching sidebar sections; document-version scans gained select-all.
- Version **0.1.5** (build **6**).

## Verification

- Universal Release build for **arm64 + x86_64**.
- `./scripts/verify.sh` green: **34 unit tests + 5 UI tests, 0 failures**, Debug and Release builds succeeded. The UI runner initially timed out enabling macOS automation mode, then passed all five tests after the host recovered; no code change was made for that rerun.
- The new UI test `testCleanupShowsScanScopeControl` verifies the segmented scope control and both options.
- `codesign --verify --deep --strict` passes with an **ad-hoc** signature.
- `hdiutil verify` passes for the published DMG.
- Disposable-fixture tests cover the new one-folder cleanup scan, its 20,000-candidate limit, system-folder refusal and the existing file-safety boundaries.
- Not exercised: choosing a real folder through `NSOpenPanel`, selecting and trashing 40,000 real files, or a real one-folder cleanup on user data.

## Beta warning

This build is **ad-hoc signed and not notarized by Apple**. macOS may show a Gatekeeper warning on another Mac. Use disposable test folders before exercising destructive cleanup workflows. Notarized Developer ID distribution remains a separate release step.
