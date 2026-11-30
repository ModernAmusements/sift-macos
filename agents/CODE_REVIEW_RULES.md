# macOS code review rules

## Blockers

- Direct permanent deletion when Trash or a native reversible API is available.
- Destructive action without explicit selection, visible item count/size and confirmation.
- Root/home/standard-folder deletion, symlink traversal or unchecked shell interpolation.
- Fake RAM boost, fake malware detection, guaranteed speed gain or unmeasured reclaimed space.
- Network traffic outside the two manual update checks (Sift GitHub releases, App Store lookup), or a hard-coded credential.
- Preselected duplicates or destructive cleanup items.
- Disabling Gatekeeper, XProtect, SIP or macOS signing protections.

## Major

- A scan cannot be cancelled or buffers whole large files/images without a bound.
- Background activity described as running after Sift quits when no daemon exists.
- System/Apple apps offered for uninstall, running apps uninstalled without a warning, or unsigned app resources modified.
- Heuristic/Gatekeeper finding labelled as a certain infection.
- Trash move described as space already freed.
- Missing error, empty or access-denied state.
- Icon-only control without accessibility label, or action unreachable by keyboard.

## Minor

- Palette/type/spacing differs from `docs/DESIGN.md`; decorative gradients, shadows or emoji.
- A network destination or update behavior not reflected in privacy docs.
- Dead code, commented experiments, vague German copy, magic thresholds without rationale.

## Review protocol

1. Read the diff and every touched flow.
2. Regenerate, build Debug and Release, run tests.
3. Exercise mutations only in a generated temporary fixture and verify Trash output.
4. Verify light/dark, keyboard and VoiceOver labels for UI changes.
5. Report BLOCKER / MAJOR / MINOR / NIT with file:line and exact commands. Unexercised means untested.
