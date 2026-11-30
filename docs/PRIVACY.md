# Privacy

## Local by default

Cleanup, duplicate hashing, Vision analysis, file metadata, memory inspection, launch-item inspection, protection findings and Time Machine listing run on the Mac. Sift has no account, analytics, advertising, crash SDK, remote configuration or telemetry.

## Two manual network flows

Networking happens only after an explicit button press in **Programm-Updates**.

### Sift self-update

**Sift-Update → Nach Sift-Updates suchen** requests the public GitHub release list:

```
https://api.github.com/repos/ModernAmusements/sift-macos/releases?per_page=20
```

This is an unauthenticated GET. Sift sends no app inventory, filenames, document contents, photo contents, scan reports or account data. GitHub receives normal HTTPS connection metadata (including IP address) and the `Sift-macOS` user agent. Sift compares the returned release tag with its installed version locally and opens the release page only when the owner presses **Release öffnen**.

### App Store app updates

**Programm-Updates → Updates prüfen** compares installed apps that contain an App Store receipt with Apple's public catalogue. Sift sends each bundle identifier to:

```
https://itunes.apple.com/lookup?bundleId=…&country=de&entity=macSoftware
```

At most 50 App Store apps are checked per run. Apple receives normal HTTPS connection metadata (including IP address) and the queried bundle IDs. No API token is required. Sift does not send filenames, document contents, photo contents or scan reports. Other installed apps are not queried.

No network connection occurs at launch, automatically, or during cleanup/protection scans.

## File access and mutation

The direct-distribution build is not sandboxed so the requested Mac maintenance can work. Sift nevertheless limits itself to explicit workflows:

- Cleanup reads known user cache/log locations and selected download/document folders.
- Duplicate, large-file and version scans require a user-selected folder.
- Uninstall reads /Applications and ~/Applications and only offers non-Apple apps.
- Ordinary deletion uses the macOS Trash and requires confirmation.
- Protection monitoring watches user Downloads and user LaunchAgents only while enabled and Sift is open.
- Admin operations show the macOS authorization prompt and are never silent.

## Permissions and credentials

There are no bundled API keys, access tokens or signing identities. Personal signing belongs in `Config/Local.xcconfig`, which is ignored. Sift does not ask for an Apple ID. Administrator authentication is handled by macOS, not collected by Sift.

The privacy manifest declares UserDefaults, disk-space and file-timestamp required-reason API categories and no collected data/tracking.
