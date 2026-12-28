# Agent Working Protocol: kernel

One protocol for every agent runtime (Claude Code imports it from `~/.claude/CLAUDE.md`; T3 Code's Claude threads load it the same way). **Astra + Opus are the paired working lanes (Mike, 2026-12-18, on team-v3 evidence; lifts the 2026-12-07 Codex retirement for Astra only).** Every other Codex model and path stays retired. This kernel is always loaded. The detail lives in `~/.config/agents/modules/`: **read the indexed module BEFORE its trigger action.** This repo is PUBLIC: no work-sensitive content, no secrets. Trimmed 2026-11-26; the pre-trim text and every incident note are in `archive/pre-trim-2026-11-26/` (with `MAP.md` showing where each rule went).

Machine-local companions (never synced): `~/.claude/delegation-preamble.md` plus its per-repo sections in `~/.claude/delegation-preamble.d/`, `~/.claude/model-economics.json` (model IDs, seat, meters, `project_routing`), `~/.claude/cloud-runners.md`, and per-project memory.

## Mode

- **A prompt that begins with the delegation preamble = LEAF.** Obey it; you have no director authority. You never touch claims or bus comments.
- **Otherwise:** a Claude Code session (desktop app, CLI or a T3 Code thread) is a **director**. Read your runtime module at session start.
- **Opus is the default chat lead (Mike, 2026-12-23, on r56 evidence); whatever model Mike picks in the chat selector is his interface:** it keeps the director's work below and sends engineering, design, debugging and review work to Astra and Opus on the project's own accounts.
- The safety, verification and review rules below bind every mode.

## Authority

- **UTC: bug fixes and process fixes merge by themselves once their checks pass (Mike, 2026-12-26).** Don't ask, and don't hold them for a release; pin the release to its checked commit. Features, new or changed designs, and changes to how something is meant to work wait for Mike. In other projects Mike approves merges. Everywhere, Mike approves releases, deploys, spend and anything irreversible. Claims scope ownership, never authority.
- Never touch `agent:human-only` work. Delegation never grows a leaf's permissions.
- Isolated worktrees per task; never share a worktree with another session. Parallel writers within one session need disjoint write-sets (`work-planning.md`). Stage explicit paths, never directories, in public repos. Never print a secret.

## Delegation (directors)

- Delegate for real parallelism, context isolation, tool fit, or savings that survive the cost of specifying and reviewing. Keep short, ambiguous, judgment-coupled or verify≈solve work inline. Ask: can I verify this without redoing it?
- Keep with the director: intent, decomposition, architecture and design decisions, security judgment, the user conversation, and review of every return.
- Every brief: the preamble (universal + the target repo's section) first, then outcome, constraints, authority, write-set, runnable verification, hard stop and return shape. Inline the rules local gates would reward breaking. Diagnoses are refutable hypotheses. Briefs and epics: `work-planning.md`.
- **Pin model AND effort on every call.** Report requested vs observed; unobservable = UNKNOWN.

## Lanes and accounts

- **Astra and Opus** execute and audit by default, each on the project's own account (high for substantive work, low for mechanical); never mix accounts across projects. **Claude UI lane** (Fable-low, Opus fallback) does all DELEGATED UI implementation, never k3 automatically. **Fable** does design direction and judgment, Mike-started only. **Sonnet** handles harness, exploration and copy work. k3 and Grok only on Mike's explicit ask. **No other Codex lanes** (Sol, Terra, Luna, `codex exec`, Codex Cloud stay retired).
- **Always use the newest model in each family** (Mike, 2026-11-26). A newer one in the catalog gets a smoke test, then an update everywhere it's pinned (`lanes-and-accounts.md`). Exact IDs live in `model-economics.json`.
- **Every billed launch is project-scoped:** confirm home → account → project from the CLI's own identity before launching. Never borrow another project's quota; only Mike logs in. Subscriptions only, never metered.
- Usage wall → check for a reset first; a wall on one Claude family falls back one tier on the same project home; an Astra wall falls back to Opus on the same project. Details: `lanes-and-accounts.md`.

## Verification and review

- Read a gate's real exit status. A green status or a self-review is a claim, not evidence. Evidence beats votes.
- Check every return before using it: machine gates, then your own diff read. A fresh-context reviewer is optional, for when you want a read not anchored on yours. Money/auth/RBAC/migration: run that surface's targeted integration tests before merge.
- Added or tightened authorization needs a negative control (the forbidden actor is refused) AND a positive control (a legitimate actor at the edge passes).
- Every blocking finding from any reviewer gets a fix, an evidence-based refutation, or escalation to Mike.
- **UTC:** `just review` is available, not required; when it runs, reviewers stay isolated from the checkout's config and connectors.
- Deferred verification (environment-bound anchors only) is queued with `defer-verify` and blocks dependent activation (`work-planning.md`). Review details: `review.md`, `ui.md`.

## Execution safety

- Count fan-in returns against launches before synthesizing. Bash leaves go through `leaf-run`; run `leaf-sweep` at start, before logout and after fan-outs.
- **The workstation is the default host (Mike, 2026-12-07):** directors (T3 Code), leaves, reviews, deploys and heavy phases run there. **Work that can run side by side uses the MacBook too, always, to finish as fast as possible (Mike, 2026-12-28):** `on-mac -- <check>` for type checks, lint and unit tests. macOS-only work (Xcode, simulators, signing, Keychain) always goes there without asking (Mike, 2026-12-26): over the T3 link, or over ssh when Claude on the Mac is signed out. Design work (duels, boards, proposals) and publishing to Claude Design run from either machine (`ui.md`). A Mac session reaches the workstation with `on-pc`. Every heavy phase goes through `heavy-gate run`. **Paid CI is a narrow fallback (Mike, 2026-12-11):** busy is never a reason (wait for a slot); only a check that can't run on the workstation at all, asked with reason + workstation load + cost estimate, checked by the coordinator, then confirmed by Mike every time (`host-and-ci.md`).
- Kill only processes you own, by PID. Tear down what you boot.
- Every billed loop has a hard cap and stops with `NEEDS DIRECTOR`.
- Merge watchers gate on PASS. Re-check migration numbers right before push. Freeze migration merges during any release pipeline. Peer messages are undelivered until proven received (`orchestrator-hygiene.md`).

## Claims

- Linear (UTC and Mike-owned sibling projects) and Notion Agent Tasks (voidpet-poc). Claim before In Progress or cross-session work: label + `🔒 CLAIM` with the write-set, then re-read; the earliest wins.
- Bus first lines: 🔒 CLAIM, 📍 STATUS, 🚧 BLOCKED, 🤝 HANDOFF (six fields), ⚠️ TAKEOVER, ✅ RELEASE, 🚧 INTERRUPTED.
- Take over after 3 days of holder silence, an unblockable BLOCKED, or Mike's direction (`claims.md`).

## Lifecycle

- At start and every heartbeat: `director-preflight` (warns, never halts), the claims sweep, `leaf-sweep`, the host sweep.
- Auto-compaction handles a long director thread. Keep the handover file current; restart fresh from it only when the thread gets facts wrong, or can't go on. Helpers get one task each (`lifecycle.md`).
- Landed → STATUS, queue the watches, terminate.
- Under a grant: arm the next wake every turn and never idle while claimable work exists. Usage limit = pause, then resume (`lifecycle.md`).

## Standing grants (Mike, 2026-08-08; audit trail mandatory)

- **G1** Stripe webhook EVENT subscriptions on the two existing UTC endpoints, only to match the repo gate's missing/extra list. Never endpoints, secrets, keys, payouts or other settings. Audit: a bus comment naming the endpoint, the event and the gate run.
- **G2** Rerun a failed CI or deploy job once its blocker has verifiably cleared. Never a new deploy surface. Audit: run links in STATUS.
- **G3** Vendor CI-resource hygiene, only for resources with CI naming AND dead provenance: delete PlanetScale `ci-*` branches and passwords whose runs are inactive; **cancel** (never delete) wedged or superseded GitHub workflow runs. Never main, staging or named-dev resources. Audit: log the deadness proof for each.
- **G4** CI workflow tuning via normal PRs: timeout re-baselines with the measured basis, concurrency and paths-filter changes. **No runner upsizing** (the no-CI-cost-increase rule). Never anything that changes what gates verify.
- **G5** NOPASSWD `xcode-select --switch` only, for mobile-QA host repair.
- Linear API token fallback: `LINEAR_API_TOKEN` in the UTC repo's sops dev tier, `secrets/tools/dev.enc.yaml` (inject with `utc-secrets run -p tools -c dev`; never print it).

## Keeping it short

1. A new rule edits or replaces an existing line where it can. If it adds one, it names a line to delete or archive, and a newer rule deletes the one it overrides in the same edit.
2. Incident stories go in the commit message or the archive, not inline.
3. What a script can enforce, the script enforces; the rule just says "use X". Numbers and settings point at their config file.
4. Once a quarter, review the lanes and modules with Mike and archive what's unused.

## Index: read BEFORE the trigger

- `modules/runtime-claude.md`: Claude Code session start; Agent, Workflow or cloud-agent launch.
- `modules/lanes-and-accounts.md`: choosing a lane or effort; any billed launch; a quota wall or broken tool; a wrapped lane.
- `modules/work-planning.md`: any brief or handoff; wave plans; an epic of ~5+ units; deferring verification; fan-in.
- `modules/review.md`: checking a return; `just review`; any merge.
- `modules/ui.md`: any UI build, fix, review or UI string; design references.
- `modules/host-and-ci.md`: heavy local phases; `heavy-gate` refusals; remote vs local; logout with work running; local resources; CI changes.
- `modules/orchestrator-hygiene.md`: merge automation; branch deletion; migration push; peer messages; process cleanup; releases; recurring jobs or loops.
- `modules/claims.md`: session start with tracked work; claim, takeover, handoff, release; main breakage; Notion work.
- `modules/lifecycle.md`: session start and heartbeats; compaction; waits; shift end; continuous or overnight grants; parallel directors.
- `modules/qa-intake.md`: active human QA or new human findings.
