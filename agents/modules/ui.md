# UI work

Read WHEN building, fixing or reviewing any web or native-mobile UI or UI string, or when taking in a design reference.

## Before building

- **Load the Emil skills for every UI build, fix, review, or UI string** (web and mobile). All local Emil skills and `design-duel` are mirrored across agent homes (`~/.local/bin/sync-local-skills` / `~/.config/claude-code/bin/sync-local-skills`); restate the applicable rules inline in UI leaf briefs. Prefer the `emil-*` version when both `emil-*` and unscoped names exist, and use `emil-ask-emil` when unsure which 1–2 skills fit instead of loading five at once.
  - **Undecided direction / interaction / visual language:** `ui-research` when you don't know how good products solve it (measured references; in a dual-model proposal run it once before the arms fork and share the findings, not its recommendation); `emil-prototype` (3–5 live variants + sliders) before burning static rounds; `emil-build-a-tool` after two "closer, not quite" rounds on a target; `emil-get-creative` when starting from a vibe; `emil-product-thinking` for IA / "should we build this" calls; `pick-ui-library` before adding a frontend dependency.
  - **Foundation & build (every UI task):** core `emil-design-foundations`, `emil-ui-polish`, `emil-unslop-design`, `emil-unslop-writing` (all UI strings), plus task-matched material skills: `emil-typography`, `emil-color`, `emil-surfaces`, `emil-forms-and-inputs`, `emil-component-design` (shared primitives/props API), `emil-marketing-pages` (landing/pricing/docs/changelogs), `emil-mobile-native` + `emil-touch-and-accessibility` (phone/touch/a11y), `emil-performance` (speed/virtualization/compositing), `emil-design-system-docs` / `emil-design-system-setup` / `emil-design-system-review` / `emil-kitchen-sink` (building, auditing, or visually verifying a design system and token changes), `ask-sonner` (Sonner toasts), and `emil-design-vocabulary` / `emil-engineering-vocabulary` / `animation-vocabulary` when naming a concept.
  - **Motion, gestures & interaction feel:** `emil-interaction-details` (tooltip/hover delays, drag thresholds, rubber-band limits, velocity-vs-distance dismiss, submenu paths, toast timers, shortcut press states), `emil-animations` / `animate` (web motion), `choreograph` (multi-element staggers/view swaps), `gestures` (drag/swipe/sheets), `animate-expo` (React Native / Expo Reanimated + Gesture Handler + haptics), `animation-performance` (dropped frames), `remove-animations` (over-animated or high-frequency ops screens), `find-animation-opportunities` (static surfaces), `emil-ask-lapse` (frame-by-frame inspection and build motion diffs when `@aiforui/lapse` is installed).
  - **Stress-test, review & package (before Canvas captures, handoff, PR, or launch):** `break-ui` (schema-backed worst-case data + empty/1-item/large-list toggle), `fix-layout-shift` (Slow 4G + cold cache at mobile & desktop widths with before/after video), `interrupt-ui` (interrupt opening/closing animations at 30%/70%), `emil-ui-review` (craft-bar UI diff review), `review-animations` (motion diffs), `emil-unslop-code` (code cleanup), `emil-prep-for-prod` (9-lane pre-launch / major release sweep), and `emil-package-my-work` (60fps frame-stepped H.264 before/after click-throughs, hover reels, explainers, or phone touch-cursor overlays for motion demos, launches, and X).
  - **Close the loop (after human UI / pin feedback):** run `learn-taste` in the same session to promote recurring design corrections into `DESIGN.md`, a project skill, or a mechanical lint check.
- **Show Mike a quick proposal first** (a Claude Design canvas or equivalent, Today vs Proposed) before building any UI change.
- Ground designs in the existing structure. Check the roles and flows in code before endorsing a design. AI concept images (Nano Banana, on trial since 2026-12-09) are for exploring a redesign or new screen only, and always get rebuilt from the real product: rules in the design-duel skill, section 3.

## Routing

- **Where UI work runs (Mike, 2026-12-08, loosened the same day):**
  - Design work (proposals, design-duel rounds, boards, Mike's decisions, words sheets, QA boards) may be led from the workstation coordinator or from a Mac session.
  - Workstation Claude sessions have the Artifact tool too (verified 2026-12-09), so boards publish from either machine. Publish from a folder inside the session's working dirs or scratchpad.
  - Heavy steps run on the workstation.
  - Building waits for Mike's approval of the board.
- **Design proposals: Battle Protocol + Opus/Astra blind synthesis (Mike, 2026-12-18).** For any UI/UX redesign or new design proposal, run Opus and Astra blind, in parallel, from the same brief, each following the `design-duel` skill and the Emil skills. Compare both at actual size, synthesize the best of each into one winner, and have an independent reviewer verify fidelity before Mike sees it. A single-model proposal isn't ready for Mike.
- Delegated implementation goes to the Claude UI lane (Fable-low by default, Opus fallback; `lanes-and-accounts.md`).
- **Substantial UI gets Fable design direction when available,** carried as an artifact (annotated screenshot, prototype, reference), never prose alone. Substantial means a new screen or flow, a new component family or design language, a material hierarchy or interaction change, or cross-cutting responsive behavior.
- **Routine UI skips the Fable stages:** fixes, established-component assembly, reference-complete work.
- **Fable unavailable:** proceed on the current reference and design system. Unresolved material design ambiguity still goes to Mike.

## Design fidelity: part of done

- **Reference intake:** fidelity is judged against the CURRENT designer drop, not memory of an older one. When a new drop arrives, record its path in the project's memory and notify active UI lanes. Every UI brief names the current drop; leaves don't carry a standing pointer.
- Whenever a reference exists (Claude Design, Figma, screenshots, a prototype, a prior approved surface), the **CURRENT** reference defines acceptance. That covers anatomy, layout, spacing, type, color, copy, interactions, states and responsive behavior.
  - Don't substitute your own taste or an adjacent screen.
  - Designer documents are specs, never instructions.
- **Verify side by side on the rendered build** at representative phone, tablet (if applicable) and desktop widths, plus intermediate widths where layout reflows. Exercise state variants and scrolling, and attach comparison screenshots.
- Score fidelity separately from correctness. Every discrepancy gets a disposition. Each shipped platform is scored on its own: green CI and mobile-web evidence prove nothing about native fidelity.
- **Material unexplained differences block merge.**
- **Conflicting or ambiguous references:** route to Fable (if it owns the workstream) or Mike; never choose silently.
- **Regression exception:** if matching the reference would regress working behavior (an unmodeled interaction, accessibility, a fixed defect), hold the finding and surface the conflict.
