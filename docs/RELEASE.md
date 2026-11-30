# Release notes — 0.2.0 beta

Public source: https://github.com/ModernAmusements/sift-macos

## Verified application artifacts

Universal Release build:

```bash
xcodebuild -project Sift.xcodeproj -scheme Sift -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build/UniversalData \
  ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO build
```

Verified with:

```bash
lipo -info build/UniversalData/Build/Products/Release/Sift.app/Contents/MacOS/Sift
# Architectures: x86_64 arm64
codesign --verify --deep --strict build/UniversalData/Build/Products/Release/Sift.app
hdiutil verify dist/Sift-0.2.0-beta.dmg
```

The DMG contains `Sift.app` and an `/Applications` shortcut. It is ad-hoc signed, not Developer ID signed or notarized. SHA-256: `57d9198e9baabe02ef5990dbb2239ec62ea4cda40d7c8d3f94f78b4da70f5b21`.

## Website assets

The landing page uses the 0.2.0 build-10 assets and was deployed on 2026-11-30 as worker version `19819ecd-c52d-49bf-9afb-8a4fb0094b90`. Production verification passed for both languages, downloads, checksum, sitemap, homepage section and burger link.

- `/downloads/Sift-0.2.0-beta.dmg`
- `/downloads/Sift-0.2.0-beta.dmg.sha256`
- `/images/sift/dashboard-light.png`
- `/images/sift/dashboard-dark.png`
- `/images/sift/app-icon.png`
- `/images/sift/og.png` (1200×630)

SEO includes per-language title/description, canonical + hreflang, Open Graph, Twitter card, SoftwareApplication JSON-LD and `/en/sift` + `/de/sift` sitemap entries.

## Before a general public release

- Exercise the open destructive/admin/network QA flows in `docs/QA.md`.
- Sign the app and DMG with the appropriate Developer ID identities.
- Submit with `xcrun notarytool`, wait for acceptance and staple the notarization ticket.
- Rebuild the published checksum after every artifact change.
- Deploy the website once, then verify both landing pages, homepage section, burger link, DMG response and checksum live.

## Local website QA

```bash
# From SiftMacOS, with MA_WEBSITE as a sibling directory:
cd ../MA_WEBSITE
npm run build
npm run start -- --port 3100
# second shell:
node scripts/verify-sift.mjs
```

The QA script waits for the shared website preloader, checks desktop/mobile overflow, homepage section, burger link, Canonical/hreflang/OG/Twitter/JSON-LD, sitemap, DMG/checksum and saves screenshots to `output/sift-qa/`.

Production check:

```bash
cd ../MA_WEBSITE
SIFT_QA_BASE=https://modern-amusement.dev node scripts/verify-sift.mjs
```

No notarization is claimed. The website was deployed separately on 2026-11-30 with the 0.1.2 assets.

## Public beta release (2026-11-30) — 0.2.0

**Published:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.2.0-beta

The 0.2.0 beta adds the measured Speicherübersicht, whole-folder selection in **Groß & alt**, system `/Library`/temp/extra-home measurement and APFS-clone-aware accounting. DMG SHA-256: `57d9198e9baabe02ef5990dbb2239ec62ea4cda40d7c8d3f94f78b4da70f5b21`. Universal build installed as 0.2.0 (build 10); ad-hoc signed and unnotarized. `./scripts/verify.sh` is green with 42 unit + 6 UI tests; one UI run flaked with the known automation-mode timeout and passed on rerun. Website commit and worker version `19819ecd-c52d-49bf-9afb-8a4fb0094b90`; production QA passed.

## Public beta release (2026-11-30) — 0.1.5

**Published:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.5-beta

The 0.1.5 beta adds one-folder cleanup scans, filtered select-all, a persistent selection/action bar, typed scan progress with an animated banner and navigation-persistent scan models. DMG SHA-256: `53890004686312ea6e63bb2b3d4d3c2396ac2c4cde83426f61686e8ccfd4975a`. Public GitHub and website downloads matched the local artifact byte-for-byte; the universal build is installed as 0.1.5 (build 6). It remains ad-hoc signed and unnotarized. `./scripts/verify.sh` is green with 34 unit + 5 UI tests; the UI runner initially timed out enabling automation mode and passed after the host recovered.

## Public beta release (2026-11-30) — 0.1.4

**Published:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.4-beta

The 0.1.4 beta adds the top-level folder breakdown and click-to-filter in Groß & alt, on top of the 0.1.3 file filters. DMG SHA-256: `c53ee8069ee243e0aa742373ed46750916edca6dc948fa303be97a5763aa795e`. Public GitHub and website downloads matched the local artifact byte-for-byte; the universal build is installed as 0.1.4 (build 5). It remains ad-hoc signed and unnotarized.

## Public beta release (2026-11-30) — 0.1.3

**Published:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.3-beta

The 0.1.3 beta adds large/small/all-file scopes, file-type/size/age/name filters and a per-type storage breakdown. It includes the duplicate-scan memory fix and self-update check. DMG SHA-256: `bc2670ca1b2a27dfeddeda2b3366896496d9f3b93254c705f7604998818ed0fa`. Public GitHub and website downloads matched the local artifact byte-for-byte; the universal build is installed as 0.1.3 (build 4). It remains ad-hoc signed and unnotarized.

## Public beta release (2026-11-30) — 0.1.2 hotfix

**Published:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.2-beta

The 0.1.2 beta fixes a 21.66 GB duplicate-scan memory blow-up by capping exact candidates at 50,000 and skipping symlinked directories. It includes the manual self-update check. DMG SHA-256: `c2dec4177f94cf50a02ea2fd8c8c54393e932ad3a10cb7cb0676e0109fa195a1`. Public GitHub and website downloads matched the local artifact byte-for-byte; the universal build is installed as 0.1.2 (build 3). It remains ad-hoc signed and unnotarized.

## Public beta release (2026-11-30) — 0.1.1

**Published:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.1-beta

The owner chose to install the new build and publish an unnotarized 0.1.1 prerelease so the manual self-update check has a newer release to find. The release includes the universal DMG and checksum, states that it is ad-hoc signed and not notarized, and recommends disposable test folders. DMG SHA-256: `b65406aeb898dbc842bac0c7e0a5acb5b0cc2374c01973c73024d6bd5bc18877`. Public download matched the local artifact byte-for-byte and `hdiutil verify` passed.

## Public beta release (2026-11-29)

**Published:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.0-beta

The owner explicitly selected an unnotarized public prerelease. The release includes the universal DMG and checksum and clearly states that it is ad-hoc signed, not notarized and intended for testing with disposable folders. An independent public download matched the artifact byte-for-byte.

For a future notarized release, provide:

1. A valid **Developer ID Application** certificate/private key in the keychain.
2. Either App Store Connect API credentials (`--key`, `--key-id`, `--issuer`) or an Apple-ID app-specific password plus Team ID for `notarytool`.
3. Keep those secrets in `Config/Local.xcconfig`, a keychain profile or environment variables — never in git or website assets.

After signing with Developer ID, submit the exact DMG, wait for notarization acceptance, staple and re-verify it, then publish a new version with an updated SHA-256.
