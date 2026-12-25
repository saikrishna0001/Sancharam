---
description: "Phase 0 P0-F: spikes S1 Web viability, S2 Kenney kit feel, S3 outline comparison; log in DECISIONS.md."
agent: "agent"
argument-hint: "slice number or extra constraints"
---
Follow [project rules](../../AGENTS.md), [gdscript rules](../instructions/gdscript.instructions.md), [vehicles rules](../instructions/vehicles.instructions.md). Source: docs/PROMPTS.md (P0-F).

TASK P0-F: Three throwaway spikes. Record findings in docs/DECISIONS.md.
S1 Web viability: Terrain3D (one 256 m region) plus a RigidBody3D in a Web export. Try single-thread first, then Extensions Support with the PWA option or headers. Test Chrome, Firefox and Safari, and itch.io and GitHub Pages hosting. Record FPS, download size and failures. Confirm Terrain3D, Road Generator and Sky3D versions that support Godot 4.8. Fallback: a baked static mesh from Terrain3D.bake_mesh().
S2 Vehicle feel: open Kenney's Starter-Kit-Racing in Godot 4.8. List what to reuse (input mapping, drift smoke, audio) versus replace, try its motorcycle, and note handling issues.
S3 Outline comparison on macOS and Web: inverted hull versus depth-edge post-process (depth texture available, no normal buffer). Compare quality, cost in ms and artifacts.
Output: a decision table (option, evidence, recommendation) and next actions.

Work in slices. Stop after each slice and wait. If more than 6 files need changes outside the deliverables, stop and ask.
