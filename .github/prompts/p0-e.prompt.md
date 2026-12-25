---
description: "Phase 0 P0-E: look-dev scene and DebugOverlay autoload (F3), screenshot flag."
agent: "agent"
argument-hint: "slice number or extra constraints"
---
Follow [project rules](../../AGENTS.md), [gdscript rules](../instructions/gdscript.instructions.md), [shaders rules](../instructions/shaders.instructions.md). Source: docs/PROMPTS.md (P0-E).

TASK P0-E: Build scenes/look_dev/ and core/debug_overlay.gd.
Scene: script-generated faceted ground (noise hills, flat centre), three props (pine, round tree, rock) scattered by seed, a grass MultiMesh patch, a placeholder motorbike and a placeholder standing character from primitives using palette materials, a DirectionalLight3D with soft shadows, an Environment (sky shader, tinted ambient, depth fog), an orbit camera (mouse), O toggles the outline, F12 saves a screenshot, and a --shot=<path> command-line flag saves a screenshot and quits.
Debug overlay (autoload, F3): FPS, frame ms, process and physics ms, draw calls, objects, primitives, VRAM, static memory, renderer name, OS, debug/release.
Acceptance: runs identically in the editor, a macOS export and a Web export; no shader errors; the screenshot matches the style-bible mood.

Work in slices. Stop after each slice and wait. If more than 6 files need changes outside the deliverables, stop and ask.
