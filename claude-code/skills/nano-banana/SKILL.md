---
name: nano-banana
description: Generate or edit real image assets (icons, logos, illustrations, transparent-background PNGs, layered SVGs, design mockups) with Google's Nano Banana image models through the Gemini API, then build UI from them. Use when a page or screen needs imagery or a visual redesign that hand-drawn SVG or CSS can't deliver, or when asked to redesign a page "with Nano Banana" or "with real assets".
---

# Nano Banana assets

`~/.config/claude-code/bin/gen-image` calls the Gemini API with the newest image model the key can see (override with `--model` or `GEMINI_IMAGE_MODEL`; `--list-models` shows them). The key comes from `GEMINI_API_KEY`, the machine-local `~/.config/gemini/api-key`, or the UTC repo's sops dev tier (`secrets/tools/dev.enc.yaml`, read with the dev age key; set `UTC_REPO` if the checkout isn't at `~/Projects/work/utc/main`). If none has one, the script says so: tell Mike, who creates it at https://aistudio.google.com/apikey.

```sh
gen-image "flat crimson ticket icon, transparent background, 512px" -o assets/icons -n ticket
gen-image "redesign this page as a high-fidelity mockup, keep the copy" -i before.png -o /tmp/mock -n v1
gen-image "the same logo as a layered SVG with editable text" -i logo.png -o assets -n logo
```

It prints each saved path. Look at every image before using it; generation is not deterministic, so regenerate rather than settle.

## Using it in a project

- Mockups are references, not deliverables. Build the page in the project's own components and tokens, and judge the result side by side against the mockup.
- Assets that ship go into the repo's asset directories at the sizes the code needs. Prefer SVG for icons and logos; check that a generated SVG is clean (no embedded raster, sensible viewBox) before committing it.
- The project's design reference and Mike's direction outrank a generated image. A mockup that contradicts the current reference is a proposal to show Mike, not something to build.
- Each call is billed to the key's Google project, so generate what the task needs rather than wide batches.
