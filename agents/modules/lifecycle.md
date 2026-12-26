# Director lifecycle, compaction, grants

Read WHEN starting a session, at every heartbeat, before holding for a wait, after a compaction, before a fresh-session handoff or shift end, and whenever Mike grants continuous or overnight work.

## Every session start and heartbeat

- `director-preflight`: checks the Claude slots, the nix shell, the container engine and `gh`. It always exits 0. On WARN, tell Mike what's degraded in your next message and keep working.
- `director-context` (or `--self <session-id>`) shows a session's size. Exit 3 means the compaction window isn't in force for that session.
- Run `leaf-sweep`, the claims sweep (`claims.md`), active QA intake threads (`qa-intake.md`), and the orphan/host sweep (`host-and-ci.md`).

## Long threads: compact, don't hand over (Mike, 2026-12-25)

Auto-compaction is the default: it runs by itself, and the watchers and helpers keep going. Keep the handover file (step 1) current as facts change, so nothing important lives only in a summary, and check it after each compaction. Restart fresh with the steps below only when the thread gets facts wrong after compacting, can't go on, or Mike asks: never in the middle of a release, a migration, a merge or a question Mike is answering.

1. **Write the handover file,** at most 2,500 words, details in files it names: what Mike approved and in which words, what needs his separate yes, holds; every running helper and job with its id and what to do when it reports; the next steps in order; his open questions and promises made to him; traps; what is not done or not certain.
2. **Make the waits survive.** Long jobs run as their own system units. List each watcher with the command that starts it again.
3. **Read it cold:** could somebody who knows nothing else act correctly on every line? Fix it, then start nothing new.
4. **Restart the SAME thread with a fresh context** (T3: `t3_thread_send` to the thread, `freshContext: true`, `mode: queue`, naming the file). Helpers, linked PRs, links and the pin stay. Another thread sends it if the thread can't send it to itself.
5. **First turn after:** read the file (nothing else until a step needs it), compare it with live state (git, PRs, helpers, jobs, Mike's last messages), start the watchers again, and tell Mike in a few lines what runs, what is next and what waits on him. Revalidate every id before a write.

- **A new thread instead** only when no helper reports to the old one, or the old one can't be restarted. The new one acknowledges the file first; then pin it and unpin the old one. One pinned director per project, never two working at once.
- **Helpers:** one task each. Give a new task to a fresh helper, not to one that is past 150K.
- **Wake less:** one watcher that reports finished runs together, not one for each run.
- Auto-compaction (`CLAUDE_CODE_AUTO_COMPACT_WINDOW`, settings.json) is the net below this, mainly for helpers. After any compaction or restart, reconcile before consequential writes: slips cluster right after resets.
- Keep the HANDOFF checkpoint (the six fields, `claims.md`) current at milestones.

## Ending a shift

- When the program has genuinely landed: post STATUS, queue or hand off the remaining watches, then terminate. Don't idle-hold: every full-context heartbeat costs real money.
- If you must hold, use a cadence of 20–30 minutes or longer, and queue long waits (`defer-verify`, scheduled re-entry) rather than babysitting them.
- Under meter pressure, run at most 2–3 Fable directors at a time and favor Opus/Sonnet execution.

## Continuous-work and overnight grants

- A grant is session-scoped and given by Mike explicitly ("keep working overnight"), never a standing default.
- **Under a grant:**
  - **Don't end the shift while claimable work exists anywhere.** Zones are defaults, not fences; pull from the global frontier.
  - **Arm the next wake at EVERY turn end.** A turn that ends with nothing scheduled has silently ended the shift.
  - **Reconcile fan-in at every wake.**
- **Declare the queue up front:** claim each item with its resume mechanism named. Unclaimed work is out of scope unless the frontier releases it.
- **Host survival is a precondition:** keep the machine awake, and remember local leaves die with the login session. Route remote if the host can't stay up.
- **Authority doesn't change:** checking each return, the money/auth/migration integration tests, and human gates, releases, deploys and anything irreversible all WAIT for Mike.
- **Only external waits left:** park them in queues and arm a scheduled re-entry in a FRESH session that re-checks the frontier. The grant survives the session.
- **Morning report:** landed / in-PR / blocked, plus a STATUS on every touched issue. A grant that ends without its report is a violation.
- **Usage limit = pause, not stop:** wait for the reset and resume.

### Parallel directors under a grant

- Peer director sessions coordinate ONLY through claims. No hierarchy.
- One director holds the release checkpoint at a time (`orchestrator-hygiene.md`).
- Each director delegates its own leaves.
- About 3–4 directors with 1–3 leaves each is the local ceiling; go wider on remote substrates.
- Native subagents are children, never persistent peers. Don't report them as peers.
- **Peer death is detected by transcript probe, not `lastActivityAt`:** queued deliveries bump it. A peer with unprocessed queued messages and no assistant turn for more than 30 minutes is DEAD.
  - Take over its claims immediately from its on-disk state.
  - Notify Mike once.
  - After a host or app restart, sweep ALL peers' claims.
- Claimable items with disjoint write-sets can run as parallel leaves when each is big enough to repay a leaf's start-up reading. Do small ones directly.
