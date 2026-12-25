# Roadmap

Each phase ends at a gate, not a date. Details, work packages and gate criteria: [docs/PLAN.md](docs/PLAN.md) section 7.

| Phase | Goal | Status |
| --- | --- | --- |
| 0 | Foundation, look-dev, spikes | **in progress** |
| 1 | Walk a small world | not started |
| 2 | Vehicle Lab (motorbike) | not started |
| 3 | Vertical slice, one region (~2x2 km) | not started |
| 4 | Vehicle roster (car, bus, truck, trailer) | not started |
| 5 | Climates and world scale | not started |
| 6 | "Play endlessly" layer | not started |
| 7 | Polish and release | not started |

## Phase 0 work packages

| WP | Task | Prompt | Status |
| --- | --- | --- | --- |
| 0.0 | AI context files | P0-0 | done |
| 0.1 | Install Godot 4.8, VS Code + Godot Tools, Git + LFS | - | Godot 4.8 + export templates done; Godot Tools extension, Git LFS, gh, Blender pending |
| 0.2 | Repo skeleton and project settings | P0-A | done |
| 0.3 | Style bible, palette, budgets, hardware baseline | P0-C | draft v0.1 done; sign-off needs your reference screenshots; second Mac not recorded |
| 0.4 | Shader kit | P0-D | done |
| 0.5 | Look-dev scene | P0-E | done (editor, macOS export, Web/Chrome verified) |
| 0.6 | Export presets and CI | P0-B | done locally; first CI run on GitHub to be checked |
| 0.7 | Spikes S1 (Web), S2 (Kenney feel), S3 (outline) | P0-F | done; S2 hands-on drive and Firefox/Safari/hosting tests pending |
| 0.8 | Version pins in DECISIONS.md | - | Godot, templates, CI image, Terrain3D pinned; Road Generator / Sky3D / ProtonScatter at first use |

Step-by-step status and every test result now live in [docs/TRACKING.md](docs/TRACKING.md).

## Phase 0 gate checklist

| # | Gate criterion | Status |
| --- | --- | --- |
| 1 | Look-dev scene matches your reference mood (your sign-off) | v0 rejected; **v1 waiting for you**: `docs/images/look_dev_v1.png` vs Assetsville Town and `docs/references/` |
| 2 | Same scene runs from the editor and a macOS export (Web dropped, D-21) | v0 pass; v1 re-check |
| 3 | Web strategy decided and logged | done: Web demo dropped (D-21) |
| 4 | Budgets and hardware baselines written down | MacBook Air M5 recorded; add the second Mac |
| 5 | Version pins recorded | pass |
| 6 | CI is green | first run failed (SHA-256 checkout); fix pushed, waiting |

When all pass: run X-7 (gate review), tag `v0.0`.

## Parking lot

Ideas that are not on the roadmap yet go here.

- Regional flavour: Indian-style landscapes and fictional local-style vehicles as later biome/vehicle content (PRACTICES 3.4).
