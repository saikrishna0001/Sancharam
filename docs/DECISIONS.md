# Decision log

Every decision, change or reversal gets a row. Keep in sync with docs/PLAN.md section 2 and the Master Context Block (docs/PROMPTS.md section 0).

## Decisions

| ID | Date | Decision | Why / revisit when | Status |
| --- | --- | --- | --- | --- |
| D-01 | 2026-12-25 | Godot 4.8 stable, GDScript only. Pin the version and upgrade only between phases. | Free and MIT; exports to desktop and Web; C# cannot export to Web. | locked |
| D-02 | 2026-12-25 | Art direction B: flat-colour low-poly, faceted normals, 3-band toon, cool tinted ambient, optional thin ink outline, gradient sky + depth fog. | Cheapest to author and web-friendly. Revisit at the Phase 0 gate. | locked |
| D-03 | 2026-12-25 | Hero vehicle: motorbike first, then car. If the bike can't be stabilised, build the car first on the shared base. | The bike is the signature vehicle; the vehicle base is shared either way. | locked |
| D-04 | 2026-12-25 | macOS desktop is primary (dev machines are Macs). A small Web demo if the Phase 0 spike passes. Windows/Linux are exported by CI and untested until real hardware or a VM is available. | Dev machines are Macs. | locked |
| D-05 | 2026-12-25 | Compatibility renderer on all platforms. | Web supports only it, and one renderer keeps one look. Revisit after the spikes. | locked |
| D-06 | 2026-12-25 | Jolt physics + custom raycast-wheel controller on `RigidBody3D` with `VehicleConfig` resources. No `VehicleBody3D`. | Godot docs: it has known issues and isn't for realistic physics. | locked |
| D-07 | 2026-12-25 | Addons (all MIT): Terrain3D, Road Generator, Sky3D, ProtonScatter. Pinned and committed (see D-14). No custom GDExtensions unless profiling proves the need. | Packaging pain on Web and macOS. | locked |
| D-08 | 2026-12-25 | World = streamed regions. First region about 2x2 km; each region stays within about 8x8 km of the origin; more via streaming and origin shifting. | Single-precision limits. | locked |
| D-09 | 2026-12-25 | Single-player until after 1.0. | Scope. | locked |
| D-10 | 2026-12-25 | Licences: prefer CC0/MIT, never non-commercial; every asset logged in `CREDITS.md`. | Legal hygiene. | locked |
| D-11 | 2026-12-25 | Process: gated phases; CI runs all exports on version tags and pull requests and only a quick import/smoke check on pushes; tag at each gate. | Safe iteration and CI cost control. | locked |
| D-12 | 2026-12-25 | Working title "Sancharam". Before building an audience, check availability (itch.io, Steam, app stores, domains, trademark databases). Decide the code licence (closed or open source) and free versus paid. Keep the repo private until the licence audit (prompt X-7) passes. | Branding and legal. | locked |
| D-13 | 2026-12-25 | Fictional brands only: no real vehicle makes, models, logos, licence plates, radio brands or music. | Trademark and copyright hygiene. | locked |
| D-14 | 2026-12-25 | Version pins: record the exact Godot patch version and addon commits in `docs/DECISIONS.md`; use the same on every machine and in CI. Re-check Terrain3D (v1.1.0) against 4.8 in spike S1. Sky3D v2.1 predates 4.8 and its `main` branch has a 4.8 initialization fix, so pin a commit after it. | Avoids addon and engine mismatch. | locked |
| D-15 | 2026-12-25 | `AGENTS.md` is the single always-on AI rules file (MCB-lite). `CLAUDE.md` is a 2-line pointer to it; no `.github/copilot-instructions.md` (VS Code Copilot also reads `AGENTS.md`). | PRACTICES 2.8: more than one assistant is used (Copilot, Claude Code). | locked |
| D-16 | 2026-12-25 | Prompt files omit the `model:` frontmatter key, so they run on the model selected in the chat. | Model names differ per account and plan; a wrong name breaks the file. Add `model:` once your model list is known. | open |
| D-17 | 2026-12-25 | Git LFS tracks only `.blend .kra .psd .wav .flac .exr .hdr`. `.png .glb .ogg` are stored in git directly. | Small free LFS quota and CI checkout cost (PRACTICES 1.8). Revisit if the repo passes ~1 GB. | locked |

## Version pins (D-14)

Use exactly these on every machine and in CI. Upgrade only between phases.

| Component | Version / commit | Verified | Notes |
| --- | --- | --- | --- |
| Godot editor | 4.8-stable (`4.8.stable.official.6b1d9928d`) | 2026-12-25, MacBook Air M5 | macOS arm64 build, SHA-512 checked against `SHA512-SUMS.txt` |
| Godot export templates | 4.8-stable | 2026-12-25 | must match the editor exactly |
| CI image | `barichello/godot-ci:4.8` | see P0-B | verify tag on Docker Hub |
| Terrain3D | TBD at spike S1 (v1.1.0 candidate) | - | re-check against 4.8 |
| Road Generator | TBD at Phase 3 | - | 0.9.5 candidate |
| Sky3D | TBD: a `main` commit after the 4.8 init fix | - | v2.1 predates 4.8 |
| ProtonScatter | TBD at Phase 1 | - | |

## Spike results

Filled in by P0-F (S1 Web viability, S2 Kenney kit feel, S3 outline comparison).
