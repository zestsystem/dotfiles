---
name: design-duel
description: Iterate a design against the best real-world example of the same thing until it wins, using a design canvas, rendered captures and rounds of fresh-context judges. Platform agnostic — marketing pages, web app screens, iOS/Android flows, onboarding, pricing, dashboards. Use when someone wants a surface to be "better than X", "best in class", "beat the competition", a redesign that needs real depth, or when one or two design passes have plateaued. Triggers on: beat competitor, better than, best in class, benchmark design, design duel, iterate until it wins, judge the design, compare against Mobbin, redesign landing page, redesign onboarding, redesign app screen.
---

# Design duel

One or two design passes produce a competent page. Depth comes from many rounds against a real opponent: put the design next to the best existing example of the same surface, have fresh judges score both blind, fix what they find, and repeat. Many rounds are normal. Each round is cheap, and repeated rounds usually go deeper than a single pass.

The loop: **requirements ledger → research (new patterns and interactions) → pick the opponent → audit → canvas → capture → judge → fix → repeat**, then hand the winning board to the build as the acceptance spec.

The opponent is a source of craft, not of scope. Copying a better-looking flow that drops a state, a rule or a pathway is a regression, however well it scores.

## 0. Requirements ledger (before any design)

Build the list of what the surface must keep, from the code, specs, tests and the owner's decisions, not from the current board:

- **Pathways**: every way into, through and out of the surface (signed in/out, first time/returning, each role, each platform, deep links, back/cancel, errors and retries).
- **States**: every state the code can render (loading, empty, partial, error, closed, sold out, pending, done) and what triggers each.
- **Rules**: product and copy rules the owner set (what may be called done, what blocks, what must never appear), each with where it lives in the code.
- **Data and edge cases**: limits, counts, permissions, locales, long names.

Each row cites its source (file:line, spec, or the owner's words). Publish it with the audit. The ledger is fixed for the duel; adding a row needs a source, and removing one needs the owner's yes.

## 0b. Research (new patterns and interactions only)

When the question is how something should behave (search, a picker, check-in, a gesture), run the `ui-research` skill before anyone draws. Skip it for fixes, copy and full-screen restyles, where the live screen teaches more than other products do.

- **Check for a redesign first.** Look up the surface on the project's board list. A newer board, a hold or another owner changes the baseline and may change who does the work. Settle that before researching.
- **Measure ours with the same script.** Run the live product through the same steps as the references: empty, first character, full query, arrow keys, Escape. The biggest problems are often ours, and a screenshot doesn't show them.
- **Label the evidence.** Each finding is *measured*, *read in source*, *documented* or *seen in a screenshot*. If a site refuses automated visits, don't work around it: use Mobbin or the maker's docs and label it.
- **Run it once, before blind arms split.** Every arm gets the same findings with their evidence. Leave the recommendation out of their brief, so they can disagree, and compare it with the winner afterwards.
- **It is input, not a verdict.** It adds no scope, drops no ledger row and never stands in for judging against Today.

## 1. Pick the opponent

The opponent is the strongest real example of the *same surface for the same buyer*, not the most famous product.

- **Search both Mobbin and Game UI Database before picking.** Mobbin (screens, flows, sections on the target platform: web, iOS, Android) covers apps; Game UI Database (gameuidatabase.com, screens from shipped games filtered by screen type such as quests, rewards or shop) covers games. Check both for every duel, whatever the surface. Shortlist 3–5 across both, always including the category leader for that surface even from an adjacent genre (a quests screen's leader may be a learning app), and pick the one a judge would call best in class. Record what each library returned, including "not there".
- **Game UI Database forbids AI and machine-learning use of its content** (site footer). An agent never reads, downloads or judges its images. The owner browses it and names candidate games; the agent then captures the opponent from the game itself (a device the owner signs in to) or from Mobbin.
- **Direct competitors**: capture their live page or app. A competitor that's winning in the market is often a better opponent than a beautiful but unrelated site.
- Capture the opponent once, at the same viewports you'll capture your design, and **never change the opponent's captures mid-duel**. Pin its hash (`theirs_sha`, required in a hold-out) and `duel_judge.py` refuses a changed opponent.

## 2. Audit

Audit your current surface and the opponent against a fixed checklist before designing anything. The checklist finds problems and steers fixes; verdicts come only from the pairwise judging in §5. A good default for marketing surfaces (weights show priority):

| Criterion | Weight |
|---|---|
| Clear positioning | 10 |
| Speaks to the buyer (the person who pays) | 10 |
| First screen | 10 |
| Proof and credibility | 15 |
| Shows the real product | 10 |
| Range of offering | 10 |
| Pricing clarity (clarity, not which fee is lower) | 10 |
| Distinct visual identity | 10 |
| Phone experience | 5 |
| Copy quality | 5 |
| Internal consistency | 5 |

The ledger is a separate pass/fail gate, never a weighted criterion: a round that drops or contradicts a ledger row fails, whatever it scores.

For app screens, swap in task-based criteria (time to first success, error recovery, density vs clarity, platform conventions, accessibility). Keep the rubric fixed for the whole duel. Publish the audit as a page the person can share, and add a row per round.

## 3. Build on a canvas

Work on a design canvas (a Claude Design artifact when available), with one artboard per platform/viewport: desktop 1440, phone 390, plus app screens at device size.

- **Capture, don't redraw.** Today is always a capture of the running product (local dev, staging, simulator or emulator), never a recreation. Proposed is a **high-fidelity drawing**, never an implementation: nothing is built until the owner approves the board. High fidelity means it is drawn from the product's real source, not from memory. Use the real token values (read the stylesheet or theme file), the real font files, the real icon set, the real component sizes from the component code, and the real copy from the locale files. Measure each element against the Today capture so the unchanged parts match it pixel for pixel. Where the page exists, a live-page composite (the real page edited in the browser, then captured) is an acceptable shortcut. If a device or simulator is busy with another session, start your own instance; don't fall back to drawing.
- **Pull Today from the project's screen library first** when it has one (check the project's agent docs or memory). Take the latest capture of that exact screen and state, label it Captured with the commit and date stamped on it, and use the measurements and copy that come with it for the unchanged parts of Proposed. Recapture through the library when the screen is stale or missing, and claim the screen there while you redesign it. Boot your own stack or simulator only when the library can't serve the screen. When the owner approves a board, file its approved artboards into the library as "Approved, not shipped" next to the live capture, with the board link and PR. The shipped capture replaces them, and they move into the library's history.
- **Label every artboard** Captured, Composite (a capture plus drawn changes) or Drawn. A Drawn artboard can't be the acceptance spec.
- **Same fidelity on both sides, always.** Judges caught planted defects in a polished drawing, but on real duels they still picked a polished drawn proposal over the real screen the owner preferred. Compare captured with captured (or composite with composite), or redraw both sides in one style. The script refuses a hold-out verdict across fidelities and marks dev rounds across them PROVISIONAL. Equal labels are a claim: check the two sides really are drawn or captured the same way.
- **Show what the build will really show.** If the change puts an old-style part inside a new frame (a legacy body under a redesigned header, say), the board shows that part as it ships, and the gap gets its own row on the audit page. Never restyle parts the build won't touch.
- **Real everything.** The product's live tokens and type, real data, real names. Placeholder content teaches the judges nothing.
- **Never build on an outside mock.** A frame traced from, or containing, a mock made outside the product (an AI image, someone's sketch) is marked `"origin": "outside-mock"`: the script refuses it in a verdict round and marks a dev round PROVISIONAL. Where a capture exists, judge the capture; a hold-out side that isn't captured must say why (`why_not_captured`).
- **Concept images, on trial (Mike, 2026-12-09).** At the start of a redesign or a new screen (never for fixes, existing components or copy), the `nano-banana` skill may make up to 10 concept images per duel to explore layouts. Prompt from the Today capture, the ledger and the references. Every concept invents things (stats, names, UI the product lacks) and its phone layouts aren't faithful, so it is a sketch: take one idea at a time, rebuild it from the product's real source with real data, and never judge, show as the proposal or ship the image. Log each image in `nb/LOG.md` with KEEP/DROP per idea, and count how many ideas reach the final board. Evidence so far: one duel where the arm using it won its hold-out by more (+0.72 vs +0.50), confounded by having more rounds; keep it on trial until a same-designer, same-round-count comparison settles it.
- **Interactive / generative pre-duel exploration (when the direction or feel isn't settled):** for discrete interactive directions, run `emil-prototype` (live switcher + sliders) before static boards; for generative visual language from a vibe, run `emil-get-creative` (researched rules + seeded canvas + knobs); when matching a visual target misses twice, run `emil-build-a-tool` instead of re-prompting.
- **Judge in place, at real sizes.** Show an asset (a video, a photo, an illustration) inside the page layout at each real viewport, never on its own. Verdict rounds list each side's `viewports` (`"390x844@3"`: size and pixel ratio; with several, `frame_viewports` names each frame's), the same on both sides, and the script refuses a frame that isn't a full viewport wide and at least one screen tall, or a declared viewport with no frame.
- Load the house design and writing skills (`emil-design-foundations`, `emil-ui-polish`, `emil-unslop-design`, `emil-unslop-writing`, plus task-matched `emil-*` skills such as `emil-marketing-pages`, `emil-typography`, `emil-surfaces`, `emil-mobile-native`) before each big change. Before final captures on a built surface, run `break-ui` against the ledger's edge cases (long names, empty, 1-item, large counts).

## 4. Capture

Judges score pixels, not markup. Render every artboard and capture it viewport by viewport:

- **Web / canvas boards**: `scripts/render-dc.mjs` turns a `.dc.html` artboard into static HTML (pass a JSON map of asset ids to local files). `scripts/scroll-shots.mjs <url> <prefix> <width> <height> [mobile]` takes one JPEG per viewport with headless Chrome (`CHROME_BIN` overrides the path).
- **Running product (preferred)**: point `scroll-shots.mjs` at the local or staging URL of the real page. Native app screens come from the simulator/emulator (`xcrun simctl io <device> screenshot`, deep links to reach the screen). Render a canvas artboard instead only for a Drawn board, and say so in the round log.
- **Capture the opponent complete.** Scroll the whole page first so lazy images and videos load, wait for them, seek each video to a real frame, then capture. Look at every frame for blank tiles before freezing it; a frame with missing media is a capture defect that hands you the round.
- Keep the frame sets in any folders: the manifest lists them, and the script copies them under neutral, shuffled names. Give each task the frames that show it on both sides; a step one side doesn't show counts as SAME, not as a win for the side that drew more. The coordinator checks that hard tasks aren't neutralised by leaving their frames out: the script can't tell a missing frame from a real tie.

## 5. Judge (pairwise, scripted)

Scores out of 100 couldn't prove anything: judges on the same captures disagreed by more than the margins being claimed, an unchanged opponent drifted across rounds and sagged as our page improved, designers iterated to the judges' complaints, and a polished mock beat a real screen the owner preferred. So judges now answer task questions pairwise, and a script enforces the rules.

`scripts/duel_judge.py prepare <manifest> <dir>`, then `run <dir>`, then `score <dir>`. The manifest (format in the script header) holds the surface and platform in neutral words, both sides' frames and fidelity, the tasks, the panel and a seed. The script:
- shuffles which side is X or Y per judge (balanced, seeded) and copies frames under neutral names;
- uses one versioned prompt, `templates/judge-pairwise.md`, and refuses if its hash differs from the manifest's `prompt_sha` (a new version needs the latest round rerun under both, as a control);
- refuses a changed opponent or changed tasks when they are pinned (`theirs_sha`, `spec_sha`; a hold-out must pin the opponent), and a task that doesn't name an existing frame on each side;
- rejects any report that cites a frame that doesn't exist, skips or repeats a task, or whose launch failed, and names it; in a verdict round a failed launch gets one automatic retry on the next `run`, never more;
- copies the frames once into the round folder, keeps the side key outside each judge's folder, and refuses to launch if a brief or frame changed after prepare;
- records the model each judge actually ran, or UNKNOWN when the launcher can't tell.

Every judge is a fresh process with no history. Ask about tasks ("a first-time user moves an item to another list; which side makes that clearer?"), never "which is better". Polish is asked separately and never counted.

**Two panels.** Dev rounds use 2 judges; their reasons are the fix list. The verdict comes only from a **hold-out round** (`"holdout": true`): 6 judges across vendors with different lenses (default: 2 Opus, 2 Codex Astra, 1 Sonnet, 1 Fable, each pinned to model and effort; Fable only with the owner's go-ahead), on hold-out tasks written at the start. The coordinator, not the designer, writes and runs hold-out rounds; the designer sees the verdict only (`score` prints nothing else for a hold-out) and never sees the hold-out tasks or reasons. The script refuses a hold-out task set it has used before, a rerun of a hold-out round, an overwritten verdict folder, and a fourth hold-out round without the owner's yes. Keep each duel's manifests in one folder per owner (the coordinator's hold-outs in the coordinator's own): that folder holds the logs, budget and losses, and moving manifests elsewhere to reset them breaks the protocol.

**Name the screens.** Put `"screens"` (the project's screen-library keys) and `"board"` (the board link) in every manifest. When the machine's local config names a `duel_log`, `prepare` and `score` append to it, so any staleness scan or auditor knows the screen was just duelled, whether the duel was scheduled or run by hand. Frames taken from the screen library are inferred when `screens` is missing.

**A/A control first.** Run one round with the same frames on both sides (`"aa": true`) before round 1. It must come back TIE with no lean to X or Y; if not, fix the setup before judging anything.

**Cover the states, show the same data.** A hold-out or post-build manifest must say which task covers each of the empty, first-run, final, error and role-variant states (task numbers, or `"skip: <why, in a sentence>"`); at least three must be judged. It must also list the data each side shows (`"data"`: counts, sizes, which sections exist), every fact for both sides. A mismatch is refused unless excused with a reason and who approved it: a side showing a smaller bracket or a missing section is judged on different content, not a different design. The script checks the form; the coordinator checks that the mapped tasks really show those states and the facts are complete.

**Before judging: rule checks, not votes.** A hold-out or post-build manifest also carries:
- `keeps`: every useful thing Today does (an entry point, a link, a prompt, a visible button), each mapped to the Proposed frame that keeps it, or `"dropped: why"` with `approved_by`. Walk Today's screens and diff them against Proposed before writing it; a redesign that quietly drops one ties at best.
- `labels`: the role names and labels on screen, each as `shown` (on screen) and `expected` (what its source sets, named in `source`). A mismatch is refused: a wrong label is fixed, not voted on. Hold-out tasks don't ask about wording; the script warns on likely ones and the coordinator rewrites them.
- `data_quality` for each side (`real`, `seed` or `placeholder`). With seed or placeholder data on screen, a TIE or LOSS reads INCONCLUSIVE (recapture with real data; it can't escalate) and a WIN carries a `data_confound` note: it is not a design win and can't approve a build until rerun on real data. A post-build round that was INCONCLUSIVE may rerun on the same build with new captures and real data on both sides.
- `tasks_by`: `"coordinator …"`, who wrote the hold-out tasks (the script refuses anything else).

The script checks that these are present and consistent. It can't see whether an origin is true, a keeps list is complete or a label's source is right: the coordinator checks those against the frames before the round.

**Losses must be answered.** `score` stores each task's votes and writes every task the opponent won, with the judges' reasons, to the round group's `open-losses.md`. The next round won't prepare until each item is ticked with what changed (`- [x] … -> what changed`) or with the owner's acceptance (`-> accepted by <owner>: why`). Hold-out losses go to the coordinator only (`coordinator-losses.md`, which also gates the next hold-out and post-build round); the coordinator passes them on in their own words. The script checks the tick has a note; the coordinator checks the note is true.

**Budget.** Every judge launch is counted per round group (the folder of a duel's manifests). `run` refuses to pass the cap (60 by default, or `budget.json`). Only the owner raises it: the new cap goes in `budget.json` with `"approved"` naming who and when, and the script refuses a raised cap without it.

**Taste panel (advisory).** Judges score task clarity, not brand fit. For voice and look, run an advisory round (`"advisory": "taste"`, with the owner's own words on the brand in `"brand"`). It may include Fable. It reports a lean (or INCOMPLETE/INSUFFICIENT when too few judges answer), never a WIN or LOSS, and never decides or blocks anything on its own.

## 6. Read the verdict honestly

- `score` turns each judge's task votes into a number from −1 (theirs) to +1 (ours) and averages them per judge. **WIN only when a 90% t-interval over the judges sits above zero, the mean is at least 0.25, and at least 4 judges are valid.** That is a fixed decision rule, not a calibrated probability: judges share blind spots, so a WIN means "clearly preferred by this panel", nothing more. Five judges for and one firmly against is a TIE. Say "tied" when it's a tie.
- A verdict across fidelities is never a win (PROVISIONAL).
- **Near-ties may escalate once (experimental).** When a complete hold-out round is a TIE leaning at least 0.20 either way (a post-build round: leaning toward Today), the coordinator may run `escalate`: one more panel of the same size on the round's frozen frames and tasks, pooled and judged at a stricter rule (95% interval, mean at least 0.33). A lean nearer zero stays a tie. It costs one extra panel, only on near-ties. `duel_judge.py simulate` shows what the whole rule does on synthetic judges, including judges who share a blind spot; read it before relying on an escalated win.
- **Shared blind spots are the main risk.** Judges look at the same screens and share biases, so a panel can agree on the wrong answer. The A/A round, matched fidelity and real-user checks guard against that; more judges don't.
- On important changes, real users break ties and confirm wins: product analytics (funnel drop-off before and after) where the numbers are big enough, and 3 to 5 real users from the product's own audience doing the tasks on the real screens. Model judges are good for finding problems and checking requirements; they are weak proof.

## Learnings (why the rules above exist)

Each rule came from a real duel, not theory:

1. **Polish bias.** A duel was voided after a polished board, partly traced from an outside AI mock, beat a design the owner judged better. Judges, old and new, prefer what looks finished. Hence: same fidelity on both sides, captures over drawings wherever a capture exists, and outside mocks flagged and refused in verdict rounds.
2. **The asset alone lies.** A hero video looked right on the board, then failed in the real page: a short band cropped it to head and shoulders, and the face sat behind the headline. Hence: judge assets in the real layout at real viewport sizes.
3. **Fake data confounds.** A round on staging tied because the screens showed seed placeholder data instead of real names and counts. Hence: declare data quality, and a tie or loss under fake data is inconclusive, not a result.
4. **Redesigns drop what works.** Every tie in one night's rounds came from Today keeping one useful element the redesign had dropped: a first-time prompt, a "see all" link, an easy-to-find entry point, a visible add button. Hence: the `keeps` diff before judging.
5. **Coordinator-written hold-outs work.** When the designer never saw the hold-out tasks, the A/A controls came back clean. Hence: the coordinator writes and runs hold-outs by default, and the script refuses designer-written ones.
6. **Judges can't settle wording.** Judges tied or flip-flopped on whether a role label was right. Correct wording is a fact to check against the source, not a preference. Hence: `labels` is a rule check, and tasks don't ask about wording.
7. **A half-loaded opponent loses for the wrong reason.** A competitor captured with a third of its media blank lost 12–0; recaptured complete, and judged by both of its buyer types, it tied. Hence: capture the opponent complete, and write tasks for every buyer the opponent serves, not only yours.

## 7. Fix, with two filters

Apply the judges' fixes in priority order, but run each through two filters:

1. **True to the product.** Catch obvious mistakes: invented features, wrong role names, miscounted numbers, unconsented quotes or photos. Claim real capabilities at full strength even when usage is thin. A truth pass that only subtracts makes the product sound smaller than it is; the goal is credible *and* appealing.
2. **The owner's judgment wins.** Judges converge on safe, generic advice ("lead with the payer", "add a money number"). Hold a decision the owner made unless the evidence clearly says otherwise, and test risky structural changes as a separate artboard rather than replacing the approved one.

Lessons that recur:
- Never name or reference the opponent on your surface.
- Only show a number if it impresses. A small money total anchors you as small and leaks revenue; usage counts with no public baseline (things done, events run) read bigger.
- Combine thin proof points (one customer's three uses beats three tiny cards).
- Candid, on-topic photos can beat polished ones; ask each quoted person for consent and their preferred photo at the same time.
- Remove a qualifier that points out concentration ("including X" when X is most of the number).
- Real counts come from the production database with test, practice and fraud rows excluded.

3. **The ledger holds.** Before applying a fix, check it against every ledger row. A fix borrowed from the opponent that removes a pathway, state or rule is rejected or redesigned to keep it. After each round, walk the ledger against the artboards and mark each row covered (with the artboard) or missing. A missing row blocks the next round.

## 8. Know when to stop

There are three exits. Only one is a win.

1. **Win.** A hold-out round says WIN on every platform, at matched fidelity, on real data, and every ledger row is covered. This is the only result that may be called a design win. A drawn or composite win is not a built win: see the post-build round in §9.
2. **Stall.** The last two dev rounds changed nothing in the votes and the judges' remaining asks need things only people can supply (quotes, consent, real data, a product feature). Stop, but don't call it done: hand the owner the list of what each blocking ask needs from them, with the latest verdict, and resume after they supply it.
3. **Cap.** 20 rounds. Stop and report the round history, where you win, where you lose and what would close the gap. The owner decides whether to continue.

A tie is a tie: say "tied", never "won". When you stop on a win, then:

## 9. Hand off to the build

Package a reference pack: the ledger with every row mapped to an artboard (and to a test in the build), the final artboards, their static renders, the captures, and every asset under a readable name. The board is the acceptance spec. Build in sections against it, compare rendered output side by side at every viewport, and keep a list of new copy for sign-off before translation. For built surfaces with motion, async loading, or mobile interactions, also run `fix-layout-shift`, `interrupt-ui`, `emil-ui-review`, and (`animate-expo` on Expo/RN or `review-animations` on web) before calling the build ready. After owner review/pins on the duel or build, run `learn-taste` in the same session to lock recurring taste rules into `DESIGN.md` or lint.

**Post-build round (required).** When the build lands on staging, judge the built screen against Today, both captured, with the hold-out panel and tasks (`"postbuild": true`, same `prompt_sha`, plus `coverage`, `data`, `keeps`, `labels`, `data_quality` and each side's `origin` and `viewports`). It points at the hold-out round that won (`"approved_holdout"`) and reuses its tasks, panel and prompt, so it can't be rephrased into a pass, names the captured build (`"build"`, a commit or build id), and names who approved the design (`"approved_by"`). Where the project has a ship hook, it starts this round itself; otherwise the coordinator runs it the same day. WIN or TIE is a PASS (on seed or placeholder data a tie or loss is INCONCLUSIVE instead: it blocks until rerun with real data, on new captures); a LOSS is a FAIL (regression), and the change doesn't go to production until a new build, captured afresh, passes (the script refuses a build id or capture it has judged before; the coordinator checks the build really changed). A near-tie leaning toward Today reports PENDING-ESCALATION until it is escalated. Tasks Today still won go to `open-losses.md`; while any loss in the group (or the hold-out's coordinator losses) is unresolved, a pass reads BLOCKED.
