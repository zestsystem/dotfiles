# Checking work and merging

Read WHEN checking a delegated return, running `just review`, or merging anything.

## Checking a return

1. **Machine checks:** typecheck, lint, tests and rendered output, with their real exit codes.
2. **Your own diff read:** read the diff or deliverable, never the transcript. Check that it meets the brief's completion criteria; send specific failures back, with a bounded number of retries.

- Self-reviews, green claims and cited precedents are claims; check the ones the result depends on against source.
- **Evidence beats votes.** One executable counterexample or checkable source argument settles a disagreement.
- Quality is part of correctness: over-abstraction, dead code, comment noise, reinvented helpers and generic AI patterns are findings. Apply the repo's `/review-standards` where one exists, `emil-unslop-code` on agent-written code diffs, and `emil-ui-review` (+ `review-animations` for motion) on UI diffs.
- **Money, auth/RBAC, migrations:** run that surface's targeted integration tests before merge. Added or tightened authorization needs a negative control (the forbidden actor is refused) and a positive control (a legitimate actor at the rule's edge still passes).
- A fresh-context reviewer (diff + spec, never the transcript) is optional, for when you want a read that isn't anchored on yours. Any blocking finding it raises gets a fix, an evidence-based refutation, or escalation to Mike.

## UTC: `just review`

- `just review <pr>` runs read-only fresh-context reviewers on subscription slots. It's available, not required; merges don't wait on it. Operator guide: `docs/agents/review-gate.md`.
- When it runs, reviewer isolation is a requirement: a reviewer runs in the PR's checkout, so it must never load that checkout's config or reach connectors. Claude reviewers run with `--restricted --strict-mcp-config --disable-slash-commands`, Read/Grep/Glob only, and no shell. Read provider failures only from structured error events: stderr echoes the prompt, so PR content can forge it.
- Bug and process fixes merge without Mike once their checks pass; features wait for Mike (kernel, Authority).

## Turning repeats into tools

- **Scar-to-gate:** a defect class that escapes twice, or a check a script could decide, becomes a repo gate (CI, lint, pre-merge script), not another prose rule. After human UI or Canvas pin feedback, run `learn-taste` in the same session to promote repeated design corrections into `DESIGN.md` or a lint rule.
- **Green-to-skill:** a multi-step flow driven by hand for the 2nd–3rd time becomes a skill or recipe. Its contract covers when to use it, inputs and access, the exact sequence, validation, what it returns, and what needs approval.
- **Surgical e2e:** a PR that changes a test id, copy or component anatomy updates every spec that references it in the same PR. Spec hunks touch selectors, copy and anatomy only; a removed assertion, an added skip, or a widened timeout or matcher needs a `spec-lint: <spec> — <why>` line. The direct-impact set must show `rc=0` before merge.
