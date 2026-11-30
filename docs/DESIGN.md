# Sift macOS design system

Sift is quiet. The content is the interface. The iPhone template's black, white and orange language moves to a native Mac window rather than an enlarged phone layout.

## Principles

1. One clear job per section, grouped in a native `NavigationSplitView`.
2. Numbers are the hero: storage, findings and selected bytes use tabular figures.
3. Black, white and one `#FF6600` accent. No second brand color, decorative gradients or shadows.
4. Neo Grotesque-P5M5 throughout; hierarchy comes from size, spacing and color.
5. Native macOS controls: sidebar, toggles, sliders, sheets, alerts, keyboard focus and standard menu commands.
6. Liquid Glass only on primary/secondary capsule controls in macOS 26; content cards remain opaque. Older macOS gets flat fills/outlines.
7. Destructive choices are never preselected and always explain reversibility.

## Color

| Token | Light | Dark |
| --- | --- | --- |
| background | `#F5F5F7` | `#000000` |
| sidebar | `#EEEEF0` | `#111111` |
| card | `#FFFFFF` | `#1C1C1E` |
| raised | `#FFFFFF` | `#2C2C2E` |
| ink | `#0A0A0A` | `#FFFFFF` |
| secondary | `#626267` | `#A1A1A6` |
| tertiary | `#77777C` | `#8E8E93` |
| separator | `#D9D9DE` | `#38383A` |
| accent | `#FF6600` | `#FF6600` |

Orange button labels are near-black for contrast. Orange is also the success/highlight color; no green “all clean” theater.

## Type and layout

- Large title 36 pt, title 30, section 19, body 14, caption 11/10; custom font scales relative to text styles.
- Window minimum 980×680, default 1220×820; sidebar ideal 255 pt.
- Desktop margins 28; cards 22 padding and 22 continuous radius; rows 14–20 padding.
- Primary capsule height 42, secondary 40. These are macOS-sized equivalents of the iPhone's 54 pt controls.
- Spacing scale: 4, 8, 12, 16, 20, 24, 28, 38.
- Sift lockup is leading-aligned in the sidebar. ModernAmusement credit uses the owner's landscape wordmark artwork.

## Motion

- Storage ring eases to the measured value over 0.7 s.
- Pressed controls scale subtly with a snappy 0.16–0.18 s response.
- Long scans show a calm 1.25 s accent sweep, phase text, processed-file count and elapsed time. The previous result stays visible.
- Selected findings use a persistent bottom action bar with count, bytes and the Trash action, so bulk selection does not require scrolling.
- The storage overview uses one orange bar per measured area and a gray bar for the explicitly unmeasured residual. Sizes are allocated bytes; the residual is never presented as a precise system-data measurement. Temporary data is a separate card because Chrome-style APFS clones can show hundreds of GB logical size while sharing almost all blocks.
- Numeric text uses numeric-content transitions where supported.
- Reduce Motion removes the ring, scale and sweep motion; content remains immediately understandable.

## Accessibility

- Every checkbox labels the exact file/object it selects.
- Icon-only controls need a VoiceOver label; decorative app icons are hidden from accessibility.
- All actions are reachable by keyboard; native focus rings remain visible.
- Text wraps rather than clipping explanations, especially safety and privacy copy.
- Verify light/dark and increased text sizes after visual changes.

## Copy

German, sentence case, concrete verbs, no exclamation marks and no emoji. Say “in den Papierkorb bewegt”, not “Speicher freigegeben”, until a later disk measurement proves it. Say “Prüfhinweis”, not “Virus”, for heuristic findings.
