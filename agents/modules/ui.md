# UI work

Read WHEN building, fixing or reviewing any web or native-mobile UI or UI string, or when taking in a design reference.

## Before building

- **Load the Emil skills (`emil-*`) for every UI build, fix or review, and for every UI string** (`emil-unslop-writing`), web and mobile. Restate the relevant rules in UI leaf briefs.
- **Show Mike a quick proposal first** (a Claude Design canvas or equivalent, Today vs Proposed) before building any UI change.
- Ground designs in the existing structure. Check the roles and flows in code before endorsing a design. AI concept images (Nano Banana, on trial since 2026-12-09) are for exploring a redesign or new screen only, and always get rebuilt from the real product: rules in the design-duel skill, section 3.

## Routing

- **Where UI work runs (Mike, 2026-12-08, loosened the same day):**
  - Design work (proposals, design-duel rounds, boards, Mike's decisions, words sheets, QA boards) may be led from the workstation coordinator or from a Mac session.
  - Workstation Claude sessions have the Artifact tool too (verified 2026-12-09), so boards publish from either machine. Publish from a folder inside the session's working dirs or scratchpad.
  - Heavy steps run on the workstation.
  - Building waits for Mike's approval of the board.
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
