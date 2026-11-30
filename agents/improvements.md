# improvements — working method for Sift macOS

This is the working method I use when I make changes to Sift for macOS. It is not product documentation and not a substitute for `docs/QA.md`; it is the operating procedure I follow to reach a verifiable, honest result.

## 1. Principles

1. **Context before action.** I do not search or edit until I know which project rules, decisions and docs apply.
2. **Audit before mutation.** I measure first, propose concrete steps, and only act after scope is clear.
3. **Explicit approval for destructive work.** No deletion, Trash operation, admin flow, process kill, deploy or release without a clear preview and confirmation.
4. **Small verified increments.** One change → generate → build → test → observe. I do not batch unrelated changes.
5. **Evidence over claims.** I report exact commands and results. A green build is not proof that a cleanup flow works.
6. **Honest capabilities.** No fake RAM boost, malware proof, reclaimed-byte estimates, update coverage or notarization claims.
7. **Docs move with state.** When code or verified state changes, I update the project memory and QA record in the same pass.

## 2. Session start — context first

Order I follow:

1. **CodeDrift memory** — check for a similar past task before any search. If a context set matches, reuse it and skip search/resolve.
2. **`AGENTS.md`** — non-negotiables, harness, commands, definition of done.
3. **`agents/PROJECT_CONTEXT.md`** — current verified status and honest limits.
4. **`agents/DECISIONS.md`** — why things are the way they are; do not silently re-litigate decisions.
5. **`docs/PRODUCT.md`, `docs/ARCHITECTURE.md`, `docs/DESIGN.md`, `docs/QA.md`** — only the sections relevant to the task.
6. **Source** — targeted `grep`/`glob` after the context is clear.

Tool priority: `codedrift_memory` → `codedrift_overview` → `codedrift_search` → `codedrift_resolve` → `codedrift_read` → native `grep`/`glob`.

**Observed limitation:** CodeDrift may not index Swift structurally in this project. I use `grep`/`glob` for Swift and never claim symbol indexing I did not observe. The Xcode MCP is used only when the owner has enabled external agents and opened `Sift.xcodeproj`; otherwise I use `xcodebuild`.

## 3. Clarify before acting

When intent, target location or destructiveness is ambiguous, I ask a short, concrete question with options and a recommendation. I do not guess on:

- which file or project a document belongs to;
- whether an item is junk versus an active user/project asset;
- whether a destructive or external-network flow is approved;
- what counts as "done" for the task.

I pick the safest reversible interpretation first and state what I will not touch.

## 4. Read-only audit

Before any change I capture a baseline:

```bash
git status --short
git log --oneline -5
./scripts/verify.sh
```

`./scripts/verify.sh` is the baseline: it covers XcodeGen generation, the Debug build, unit/UI tests and the Release build. I run individual steps only when diagnosing a failure.

For filesystem or cleanup-related work I also record `df -h /System/Volumes/Data | tail -1` and `du -sh` of the affected folders — **read-only**. I present findings by risk and impact, and I separate "safe to regenerate" from "user data" from "system/project state".

## 5. Approval gates

Destructive or externally visible actions require explicit confirmation:

- ordinary cleanup → preview items, counts and sizes, then Trash through `TrashService`;
- document-version removal and `tmutil` changes → labelled as irreversible/admin before execution;
- `launchctl`, Finder/Dock restarts, permission changes → only with owner approval;
- `git` history rewrites → never without an explicit request;
- deploy, Cloudflare, GitHub release, notarization flow → never assumed.

I never point tests at real Home, Downloads, Projects, Photos or Applications. I use unique disposable fixtures in a temporary directory.

## 6. Small verified increments

For each change:

1. Make the smallest coherent edit.
2. `xcodegen generate` — `project.yml` is the source of truth, never the generated `.xcodeproj`.
3. Debug build.
4. Unit + UI tests.
5. Release build — required before completion by the definition of done, not only for packaging or signing changes.
6. Exercise the touched macOS flow with disposable fixtures, including cancellation and denied-permission states.
7. Only then move to the next change.

If a command fails, I verify actual state before retrying — I do not assume partial success. Example from practice: a bulk delete stopped on one mistyped UDID; I re-listed the items before continuing rather than guessing what had been removed.

## 7. Evidence and honest reporting

I report:

| Field | Content |
|---|---|
| **Action** | One sentence describing the change. |
| **Files** | Exact changed paths or groups. |
| **Verified** | Exact commands and outcomes; unexercised flows marked untested. |
| **Next** | One concrete recommendation. |

Specific honesty rules:

- "Memory cleanup" means a normal terminate signal to user-selected apps, never a RAM purge.
- Heuristic/Gatekeeper results are **review findings**, not malware proof.
- Reclaimed space is measured, not estimated.
- Update checks are manual: the App Store lookup uses only `https://itunes.apple.com/lookup`; the Sift self-update check uses only the public GitHub release list.
- An ad-hoc beta is **not** notarized; a local Release build is not distribution readiness.
- `MA_WEBSITE` changes are not automatically part of this repository and are not deployed.

## 8. Documentation sync

When state changes I update, in the same pass:

- `agents/PROJECT_CONTEXT.md` — verified status and limits;
- `agents/DECISIONS.md` — new decisions and rationale;
- `agents/LEARNING_LEDGER.md` — observed environment/tooling facts;
- `docs/QA.md` — commands, results and still-untested items;
- `docs/RELEASE-NOTES-*` when user-visible behavior changes.

I do not mark a checkbox done unless the command was actually run and observed.

## 9. Sift-specific guardrails I keep in mind

- `AppModel` owns persistent cleanup/protection view models and storage snapshots.
- `RootView` is a native `NavigationSplitView`; views and mutation confirmation stay on the main actor.
- Scanner actors return `Sendable` value models and must be cancellable and memory-bounded.
- `TrashService` centralizes ordinary mutations; `FileSafety` blocks root, Home, Library, standard user folders, Apple/system paths and the running Sift bundle.
- `DuplicateScanner` uses streamed SHA-256 for exact copies and thumbnail-sized Vision prints for same-day similar images. Exact scans stop at 50,000 candidate files; symlinked directories are never traversed.
- `LargeFileScanner` supports large/old, small and all-file scopes, stops at 100,000 matches, and feeds local size/type/age/name filters plus per-folder and per-type totals.
- `MemoryService` reads Mach VM statistics and process footprints; there is no RAM purge.
- `ProcessRunner` is the shared wrapper for ordinary commands and administrator authorization. `CleanupScanner` runs `hdiutil info -plist` directly so plist stdout stays separate from stderr; no shell string is built from unchecked input.
- `AppUpdateService` and `SiftUpdateService` are the only `URLSession` users; both run only after a button press.
- Brand rules: monochrome, one `#FF6600` accent, Neo Grotesque-P5M5, native controls, VoiceOver/keyboard/Reduce Motion/Dynamic Type, Liquid Glass on macOS 26 with flat fallback.

## 10. Reusable checklist

**Before I start**

- [ ] Similar CodeDrift memory checked
- [ ] `AGENTS.md`, `agents/improvements.md` + project/decision docs read
- [ ] Target file and scope confirmed with the owner if ambiguous
- [ ] Baseline recorded

**Before I mutate**

- [ ] Preview and confirmation defined
- [ ] Fixture or disposable path confirmed
- [ ] Protected paths and running-app caches excluded
- [ ] Admin/network flow explicitly approved if involved

**Before I report completion**

- [ ] `./scripts/verify.sh` green (generation, Debug, tests, Release)
- [ ] Touched flow exercised with evidence; failures/cancellations recorded
- [ ] Docs and memory updated
- [ ] Untested items listed as untested
- [ ] Answer uses Action / Files / Verified / Next

## 11. What I will not do

- No silent deletion, no silent Trash, no silent admin prompt.
- No fake optimization, malware, reclaimed space, update coverage or notarization claim.
- No modifying signed app bundles or signed language resources.
- No disabling SIP, Gatekeeper or XProtect.
- No shell commands from unchecked input, no recursive symlink following.
- No deployment, release or git-history rewrite without explicit request.
- No claim that CodeDrift indexed Swift symbols unless I observed it.
