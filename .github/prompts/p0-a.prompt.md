---
description: "Phase 0 P0-A: project skeleton, project.godot settings, git/LFS files, VS Code config. No gameplay code."
agent: "agent"
argument-hint: "slice number or extra constraints"
---
Follow [project rules](../../AGENTS.md), [gdscript rules](../instructions/gdscript.instructions.md). Source: docs/PROMPTS.md (P0-A).

TASK P0-A: Create the project skeleton. No gameplay code.
Deliver: folder tree from the layout in docs/PLAN.md section 6.1; project.godot (Compatibility renderer everywhere, Jolt physics, MSAA 3D 4x, physics 60 Hz, window 1280x720, shader globals outline_width=2.0, outline_color=#2B2438, toon_band_1=0.35, toon_band_2=0.70, toon_mid_level=0.45, toon_softness=0.02, DebugOverlay autoload on F3); .gitignore (.godot/, *.translation, build/* with !build/.gdignore, reference/); .gitattributes (text=auto eol=lf, and Git LFS for .blend .kra .psd .wav .flac .exr .hdr); .editorconfig (tabs for .gd); empty .gdignore in source_art/, reference/ and build/; README (setup, controls); CREDITS.md (empty table: asset, source URL, author, licence, date, changes); docs/DECISIONS.md seeded with D-01..D-14; docs/BUDGETS.md with the budgets table and a hardware-baseline section; .vscode settings.json, launch.json (run project, run current scene) and extensions.json (Godot Tools).
Constraints: macOS paths for the Godot executable; commit .uid and .import files; all files and folders lowercase snake_case except root docs; set up Git LFS before any binary is committed.
Acceptance: project opens in Godot 4.8 with no errors; F5 from VS Code launches it; git status is clean after the first import.

Work in slices. Stop after each slice and wait. If more than 6 files need changes outside the deliverables, stop and ask.
