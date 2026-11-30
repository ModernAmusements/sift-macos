# Architecture

## Application

- `SiftApp` registers Neo Grotesque and injects `AppModel`.
- `RootView` uses a grouped native `NavigationSplitView`; section models are value enums.
- `AppModel` owns storage and the storage-overview, cleanup, protection, duplicate, large-file and document-version models so scan results and selections survive sidebar navigation.
- Feature views own task-local models where state need not survive navigation.

## Scanning

Scanners are actors so directory traversal and hashing do not block the main actor. Results cross back as Sendable structs. File enumeration skips hidden files, symlinks and package descendants where appropriate. Exact duplicate hashing reads at most 1 MiB per chunk; an exact scan stops after 50,000 candidate files and reports truncation. Similar image analysis uses 256-pixel thumbnails and caps Vision input at 400 images, reporting truncation.

`CleanupScanner` treats immediate cache/log children as single Trash targets, avoiding parent/child double selection. Running app bundle identifiers are excluded. Broken downloads must be at least 24 hours old. DMGs must be at least 30 days old and absent from `hdiutil info -plist`. A second mode scans one user-selected folder: it lists cache containers named `Caches`, log/ips/crash/diag files, partial downloads and eligible DMGs, stops at 20,000 candidates and refuses system roots through `FileSafety.canScanFolder`.

Scanners report typed phase and count callbacks; the UI renders a Reduce-Motion-aware sweep banner with elapsed time and keeps the previous result visible during a rescan. Results can be selected in bulk, but nothing is selected automatically.

`LargeFileScanner` uses allocated file size and access/modification dates. It supports three bounded scopes: large-or-old, small files up to a chosen maximum, and all files. Results stop at 100,000 matches and report truncation. The view filters the returned entries locally by file-type category, size band, age and name, and shows per-type counts and bytes; clicking a top-level folder filters the list and narrows the type totals to that folder. File classification uses common extension sets first, then `UTType`. `DocumentVersionsService` uses only NSFileVersion, never direct access to `/.DocumentRevisions-V100`.

`StorageOverviewService` measures readable locations sequentially with `FileSystem.allocatedSize(includeHidden:)`: user folders, `/Applications`, user and system `/Library` caches/logs/app data/developer data, `/Library/Developer`, Trash, and the six largest extra home entries (including hidden folders such as `.lmstudio`, `.colima` and `.local`). It reports per-category bytes, readability, extras and the residual between measured bytes and the volume's used capacity. **Temporary data** is measured but kept out of the primary sum and shown separately, because Chrome and other apps create APFS clones whose logical sizes exceed unique blocks. The residual is explicitly labelled as not individually captured; protected system areas and other users are not silently estimated. Measurements include hidden files for the overview; cleanup scanners keep their own safe options. No files are written.

## Mutation boundary

`TrashService` is the only normal file-deletion service. `FileSafety` rejects:

- `/`, system roots, `/Applications`, `/Library`, `/Users`
- Home and standard top-level user folders
- Sift's own running bundle and any parent containing it

Every caller supplies explicit selected URL/byte pairs. Results separate moved URLs, moved bytes and per-item errors. UI removes only confirmed moved URLs from its model.

Exceptions:

- `NSFileVersion.remove()` permanently removes old versions after a separate irreversible warning.
- `tmutil` changes snapshots only after a confirmation and macOS admin prompt.
- `defaults`, visibility flags and `launchctl` change settings rather than deleting files, each with dedicated UI and a revert path.

## System services

- `MemoryService`: Mach `host_statistics64`, host page size and per-process physical footprints; NSRunningApplication is resolved again before terminate to guard against PID reuse.
- `LoginItemsService`: property-list parsing + launchctl print-disabled/enable/disable in the current GUI domain. No plists are rewritten.
- `ProcessRunner`: direct Process arguments for normal commands. Admin commands are fully single-quoted before embedding in AppleScript's `do shell script … with administrator privileges`. `CleanupScanner` runs `hdiutil info -plist` directly so plist stdout stays separate from stderr.
- `TimeMachineService`: wraps only list/delete/thin snapshot operations; no backup destination mutation.
- `ProtectionScanner`: transparent launch-agent heuristics and Gatekeeper assessment of Downloads apps/packages. It returns review findings, not virus names.

## Networking

`SiftUpdateService` and `AppUpdateService` are the only URLSession users. Both use ephemeral sessions and run only after a user action. `SiftUpdateService` reads the public GitHub release list for Sift itself and opens the release page; `AppUpdateService` queries Apple's lookup API for at most 50 App Store-receipt apps. Updates are links, not installer operations. No tokens or credentials exist.

## UI and accessibility

`Theme.swift` and `ScanComponents.swift` own colors, type, scan banners and the persistent selection action bar. Light/dark use dynamic NSColor. Liquid Glass is availability-gated to macOS 26 and has a flat fallback. All mutable lists use explicit toggles and native alerts/sheets. Reduce Motion affects ring, press and scan-bar animation.

## Testing

Pure rules (version ordering, disabled-state parsing, protected paths, tips, storage) are unit-tested. File algorithms use unique disposable directories and never real user data. UI tests smoke-test sidebar/navigation only; destructive flows need disposable fixtures and manual QA evidence before being called verified.
