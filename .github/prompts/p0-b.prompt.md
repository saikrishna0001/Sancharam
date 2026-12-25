---
description: "Phase 0 P0-B: export presets (Web, macOS, Windows, Linux) and GitHub Actions CI with godot-ci."
agent: "agent"
argument-hint: "slice number or extra constraints"
---
Follow [project rules](../../AGENTS.md). Source: docs/PROMPTS.md (P0-B).

TASK P0-B: Export presets and CI.
Create export_presets.cfg with presets "Web" (single-thread, no extensions support, desktop VRAM compression), "macOS" (Universal 2, zip; bundle id com.<yourname>.sancharam using only letters, digits, hyphens and periods; Codesign = Built-in (ad-hoc only); Notarization = Disabled; enable the Disable Library Validation entitlement because Terrain3D is a GDExtension and the app is ad-hoc signed), "Windows Desktop" (x86_64, exe + pck, modify_resources off), "Linux" (x86_64), exporting to build/<platform>/.
Create .github/workflows/build.yml based on godot-ci: container barichello/godot-ci:4.8 (verify the tag exists), checkout with lfs: true, move export templates, godot --headless --export-release, upload-artifact. Triggers: a quick import/smoke job on every push; the full 4-platform exports only on version tags and pull requests (saves free Actions minutes and LFS bandwidth). Optional GitHub Pages deploy of the Web build on tags only.
Explain: installing export templates locally, testing the Web build with Godot's serve.py, the known Web limits, and how apps shared with others hit Gatekeeper.
Acceptance: YAML validates; local Web and macOS exports succeed; artifact names documented.

Work in slices. Stop after each slice and wait. If more than 6 files need changes outside the deliverables, stop and ask.
