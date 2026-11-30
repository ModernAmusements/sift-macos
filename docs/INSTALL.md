# Install Sift for macOS

## Current beta

**Public download:** https://github.com/ModernAmusements/sift-macos/releases/tag/v0.1.4-beta

- Version: **0.1.4 beta**
- Requirements: **macOS 14 or newer**
- Architectures: **Apple Silicon (arm64) and Intel (x86_64)** in one universal app
- Package: `dist/Sift-0.1.4-beta.dmg`
- SHA-256: `c53ee8069ee243e0aa742373ed46750916edca6dc948fa303be97a5763aa795e`

## Install

1. Open `Sift-0.1.4-beta.dmg`.
2. Drag **Sift** onto the **Applications** shortcut.
3. Eject the disk image.
4. Open **Sift** from `/Applications`.

On the owner's development Mac, the verified Release app is also installed at `/Applications/Sift.app`.

## Verify the download

From the folder containing the DMG:

```bash
shasum -a 256 Sift-0.1.4-beta.dmg
```

The output must exactly match the SHA-256 above. The checksum file beside the DMG contains the same value.

## Beta / Gatekeeper

The current beta is ad-hoc signed and is **not notarized by Apple**. macOS may show a security warning on another Mac. Notarized Developer ID distribution is the next public-release step. Use disposable test folders before trying cleanup workflows on personal data.

## Website

The landing page is implemented in `MA_WEBSITE` at:

- German: `/de/sift`
- English: `/en/sift`

It links the DMG and checksum from `/downloads/` and is not live until the website is deployed. The website is updated to the 0.1.4 assets with this release.
