# Host, substrates, CI

Read WHEN choosing where work runs, starting any heavy local phase, handling a `heavy-gate` refusal, logging out with work running, booting local resources, or touching CI.

## Cost rule (Mike, 2026-11-16 and 11-18)

- **Local first, always.** Verification, CI-shaped jobs and deploys run locally first, through `heavy-gate`. A local `rc=0 @<sha>` line is first-class evidence.
- **Which local host (Mike, 2026-12-06; widened 2026-12-07):** the NixOS workstation (Ryzen 9 9950X, 128 GB, always on) is the default host for all work, not only heavy phases: start directors there (T3 Code), and run leaves, `just review`, staging deploys and every Linux phase there. From a Mac session: from the Mac, `on-pc -- heavy-gate run --label "<unit> <what>" -- <cmd>` (`on-pc --help`; `--back` brings artifacts home). **Spread checks over both machines (Mike, 2026-12-28):** with two or more to run, or the workstation busy, start type checks, lint and unit tests with `on-mac -- <cmd>` from the worktree, each as its own run at the same time. It uses the MacBook when that is awake, on mains power and has room, otherwise it runs here through `heavy-gate`, so don't wrap it in `heavy-gate` yourself. A failure there counts once the failing part fails here too. Database, browser, Android, deploy and Linux-only work stays on the workstation. macOS-only work (Xcode, iOS simulators, signing, Keychain) always goes to the Mac. Workstation unreachable → the Mac, as before.
- **Paid CI is a narrow fallback (Mike, 2026-12-11).** Run on the workstation; if `heavy-gate` refuses, wait for a slot (it is rarely busy). Busy or slow is never a reason. Only a check that can't run on the workstation at all may ask for paid CI, and the ask names the exact reason, the current `heavy-gate status`, and a cost estimate. The coordinator verifies both before relaying; a weak ask never reaches Mike. Every paid CI run needs Mike's explicit yes, each time: no standing approval, never inferred from an earlier yes. The repo's existing PR and release checks are unchanged.
- **Never increase CI cost** without Mike: no bigger runner tiers, no extra shards, no new paid services.
- Never add a dispatch loop, per-item fan-out or `workflow_run` chain without showing Mike a runs-per-day and minutes estimate.
- Cut runner-minutes; don't add them. Project-specific runner facts (self-hosted pools, which project owns them) live in machine-local memory.

## Heavy local phases: `heavy-gate`

- **Every heavy phase goes through `heavy-gate run --label "<unit> <what>" -- <cmd>`,** by any director or leaf, in any project. That covers DB or browser suites, full typecheck or build, e2e and docker stacks, and simulators.
  - Wrap the phase, not the whole leaf.
  - It admits only when the gauge passes (memory, load per core, disk) and a lease slot is free. Runs that have just started count as memory already used, so a burst starts a few at a time. If memory runs out, a gated run is stopped before the desktop or an agent.
  - Slot count and limits live in `agents/heavy-gate.conf`, with per-host overrides in `agents/heavy-gate.<host>.conf`; don't restate them.
  - `check` is advisory only. Exit 75 plus a `HEAVY_GATE=` line means it was gated: the command never started.
- A detached resource (`docker compose up -d`, a booted simulator) outlives the lease. Run it through a foreground command that also tears it down.
- **Gated: never busy-wait.** The director routes the phase off the host, in this order:
  0. **The other local machine** when it can run the phase (gated on the Mac → `on-pc`; on the workstation `heavy-gate run` offers the command to `on-mac` by itself, and only a pass there counts).
  1. **Claude cloud agent:** the project's template routine via `RemoteTrigger` (`runtime-claude.md`). Use it for node/pnpm repo work. It has no secrets, docker or DB, and the nix devshell won't build there.
  2. **CI,** within the cost rule above: the pinned toolchain, real DB or browser infrastructure, macOS simulators the project already defines.

  A leaf never dispatches. It returns `GATED: <phase> <reason> <exact command>`.
- **No cloud path** (simulators, local stacks, Keychain, a rendered local preview): `defer-verify` with `--run` wrapping `heavy-gate run`. `drain-verify` refuses ungated heavy anchors. Keep working on other units meanwhile.
- **Free your own first:** before concluding the host is full, tear down your own dead stacks and booted devices whose worktree or claim is gone.
- The machine-local inventory of runners and local-only workflows is `~/.claude/cloud-runners.md`.

## Substrates

- **Local is the default.** Remote cloud (Claude cloud agents) and the self-hosted box are the alternatives. A substrate changes machine economics, not the meter: remote isn't a new quota pool.
- **Route remote** for repo-plus-toolchain-only work that is heavy, would exceed a local ceiling, or must survive the laptop sleeping.
- **Never remote:** simulators and emulators, KVM, Keychain, env-scoped local stacks, warm pools, or anything whose `verify:` anchors need this machine.
- **Fingerprint every "remote" run inside the leaf** (uname, hostname, pwd, whoami). An OK round-trip proves nothing about where it ran. The Agent tool's `isolation: "remote"` has silently run locally in the desktop app.
- **Remote briefs** state the required environment. Gates whose deliverable is "gates pass" run under the repo's pinned toolchain, remotely via the flake or re-verified locally or in CI.
- **Logout kills local leaves:** before logging out, run `leaf-sweep` and wait, or accept the kill and post 🚧 INTERRUPTED.

## Local resources

- Whoever boots a heavy resource (emulator, simulator, dev stack, watcher) tears it down.
- QA-created devices follow create-implies-delete (named shared pools excepted; those are age-swept).
- Sweep orphans at session start: kill by PID only, and exclude human-terminal stacks.
- **Container engine health:** time a bare `docker info`. More than about 10 seconds means hung. Don't wrap it in `timeout`: macOS has no `timeout`, and the "command not found" reads as a false hang. Restart a hung engine before queueing DB-locked runs.
