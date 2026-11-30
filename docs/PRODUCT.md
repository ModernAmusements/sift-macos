# Product

Sift helps a Mac owner understand what can go, what is using resources and what deserves a security review — without making the cleanup a gamble.

## Feature map

| Requested capability | Sift implementation |
| --- | --- |
| Space overview | Measured allocated bytes for user, system `/Library`, developer, temp and the largest extra home folders; user and system caches/logs, media, app data and Trash; separate APFS-clone-aware temp card; residual “not individually captured” bytes; click-through to the matching cleaner or folder list |
| Space cleanup | User caches/logs, crash reports, broken downloads, old unmounted DMGs; optional scan of one chosen folder; selected items move to Trash |
| Bulk selection | Select all filtered findings in cleanup, large-file, duplicate and protection scans without clicking every row; a persistent action bar keeps count/bytes and the Trash action visible |
| Personalized cleanup tips | Dashboard rules use measured free space, largest cleanup category and latest protection result |
| Search & filter files | User-selected folder; scopes for large/old, small, or all files; size, file-type, age and name filters; per-folder and per-type totals; scans capped at 100,000 matches with visible truncation |
| Duplicate finder | Equal-size + streamed full SHA-256 groups; oldest keeper suggested, no automatic selection; exact scans stop at 50,000 candidates with visible truncation |
| Similar photo cleanup | Local Vision feature prints, same-day restriction, conservative threshold, visible 400-image bound |
| Document versions cleanup | NSFileVersion lists/removes prior versions in selected folders; irreversible warning |
| Application uninstaller | Third-party apps in /Applications and ~/Applications plus optional exact-bundle user remnants |
| Application Updater | Manual App Store catalog comparison, then user opens App Store; no automatic installs |
| Sift self-update | Manual check of the public GitHub release list; shows a newer version and opens the release page; no automatic install |
| Mac optimization | Real VM/process memory values and normal termination of selected apps |
| Maintenance scripts | Native periodic daily/weekly/monthly and DNS cache action with administrator authorization |
| Login/background items | User LaunchAgents listed and enabled/disabled using launchctl for future logins |
| Malware removal | Local persistence/Gatekeeper findings can be reviewed and moved to Trash; no unproven infection labels |
| Background malware scan | Opt-in local scan every 30 minutes while Sift is open |
| Real-time adware monitoring | Opt-in Downloads/LaunchAgents filesystem monitoring while Sift is open |
| Time Machine thinning | List local snapshots, delete a selected snapshot or thin a chosen byte target using tmutil |
| Manage folder visibility | User-selected subfolders hidden/unhidden through URL resource values |
| macOS customization | Reversible Finder extensions/hidden files/path/status and Dock auto-hide settings |
| Unused DMG deletion | Older than 30 days, hdiutil-mounted images excluded, still user-reviewed |

## Deliberate exclusions

- Stripping language files from signed app bundles would break signatures/notarization assumptions and is excluded.
- `purge`, synthetic memory pressure and “one-click faster” claims are excluded. RAM is reclaimed by macOS after selected apps actually quit.
- Sift does not ship Moonlock or a fake equivalent signature cloud. Protection is a transparent local heuristic/Gatekeeper review surface, not certified antivirus.
- Non-App-Store updaters (Sparkle, Homebrew, Setapp, vendor daemons) are not claimed as covered.
- Sift does not install its own updates. The manual check links to the public GitHub release; there is no Sparkle, background updater or silent install.
- No launch daemon is installed. Monitoring stops when Sift quits.
- No automatic Trash emptying and no guarantee that moving bytes immediately frees the same number of bytes.

## Experience

The main window answers “how full is the disk, what should I look at next?” Three local tips lead to concrete tools. Every list has empty/loading/error states; long scans show an animated progress banner with elapsed time, phase copy and a cancel action. Every destructive choice shows the selected count/bytes, and all copy distinguishes Trash moves from measured reclaimed space. Bulk selection is explicit, filtered and never automatic.

## Requirements

- macOS 14 or newer; macOS 26 enables Liquid Glass controls.
- Xcode 26 and XcodeGen for development.
- Direct distribution: hardened runtime, no App Sandbox. Notarization/signing are release tasks, not implied by a debug build.
