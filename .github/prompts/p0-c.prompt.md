---
description: "Phase 0 P0-C: write docs/STYLE_BIBLE.md and refine docs/BUDGETS.md from reference screenshots."
agent: "agent"
argument-hint: "slice number or extra constraints"
---
Follow [project rules](../../AGENTS.md), [assets rules](../instructions/assets.instructions.md). Source: docs/PROMPTS.md (P0-C).

TASK P0-C: Write docs/STYLE_BIBLE.md (one page) and refine docs/BUDGETS.md.
Inputs: my reference screenshots (attached or described).
Extract: palette (max 28 colours, hex, grouped), shape language, lighting and shadow rules, outline rules, sky and fog rules, mountains and foliage rules, UI style, audio mood.
Encode: flat-colour low-poly, faceted normals, 3 toon bands, cool tinted ambient, optional thin ink outline, triangle budgets per asset class, units/axes/naming, Blender-to-glTF export checklist, Godot import settings.
Also propose performance budgets (FPS, draw calls, triangles, VRAM, download size) for each of my Macs and a Web demo, labelled as proposals.
Acceptance: another artist could produce a matching asset using only these documents.

Work in slices. Stop after each slice and wait. If more than 6 files need changes outside the deliverables, stop and ask.
