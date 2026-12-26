# Decision log

Every decision, change or reversal gets a row. Keep in sync with docs/PLAN.md section 2 and the Master Context Block (docs/PROMPTS.md section 0).

## Decisions

| ID | Date | Decision | Why / revisit when | Status |
| --- | --- | --- | --- | --- |
| D-01 | 2026-12-25 | Godot 4.8 stable, GDScript only. Pin the version and upgrade only between phases. | Free and MIT; exports to desktop and Web; C# cannot export to Web. | locked |
| D-02 | 2026-12-25 | Art direction B: flat-colour low-poly, faceted normals, 3-band toon, cool tinted ambient, optional thin ink outline, gradient sky + depth fog. | Cheapest to author and web-friendly. Revisit at the Phase 0 gate. | superseded by D-20 |
| D-03 | 2026-12-25 | Hero vehicle: motorbike first, then car. If the bike can't be stabilised, build the car first on the shared base. | The bike is the signature vehicle; the vehicle base is shared either way. | locked |
| D-04 | 2026-12-25 | macOS desktop is primary (dev machines are Macs). A small Web demo if the Phase 0 spike passes. Windows/Linux are exported by CI and untested until real hardware or a VM is available. | Dev machines are Macs. | changed by D-21 |
| D-05 | 2026-12-25 | Compatibility renderer on all platforms. | Web supports only it, and one renderer keeps one look. Revisit after the spikes. | superseded by D-21 |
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
| D-18 | 2026-12-25 | Outline = inverted hull only (spike S3). Depth-edge rejected. | Hull is free (~0 ms) and selective; depth-edge costs +0.68 ms and outlines grass noise. | superseded by D-20 |
| D-19 | 2026-12-25 | Web demo uses our own faceted mesh terrain; Terrain3D is desktop-only until a toon override shader compiles on WebGL (spike S1). | Default Terrain3D shader exceeds WebGL2's 16 KB uniform-block limit; collision works on Web. | superseded by D-21 |
| D-20 | 2026-12-25 | Art direction changes to **low-poly, realistically lit** (target: Assetsville Town look): simple low-poly shapes, flat-shaded props, smooth terrain, PBR `StandardMaterial3D` palette materials (roughness, a little metal/glass), soft shadows, SSAO/SSIL, ACES tonemap, sky-lit ambient, aerial-perspective fog. No toon bands, no ink outline. Reference images are mood only; their assets are not used (UE-only licence, D-10). | Your direction 2026-12-25: v0 toon look "not up to the mark"; final look should match Assetsville Town. | locked |
| D-21 | 2026-12-25 | Renderer: **Forward+** on desktop (macOS primary). The Web demo is dropped; Web is no longer a constraint and CI exports no Web build. Revisit only if a browser demo is wanted later (it would need a separate Compatibility look). | Your direction: ignore the Web build if it deviates from the main build. The target look needs SSAO, better shadows and fog, which are Forward+ features. | locked |
| D-22 | 2026-12-25 | The repository uses SHA-256 object ids; CI checks out with plain git by ref name instead of `actions/checkout`. | `actions/checkout` failed: "couldn't find remote ref <64-hex>". | locked |
| D-23 | 2026-12-25 | The repo is public (your choice), which overrides the D-12 "private until licence audit" note. Reference images live in `docs/references/` and `docs/new_references/` and are committed (your choice, 2026-12-25), so the whole team works from the same set. | Shared references. Risk accepted: they are third-party marketing images, so they are mood references only, are never shipped in a build, and are removed if a rights holder asks. | locked |
| D-24 | 2026-12-25 | Art references: five Assetsville packs on Fab (Town, Town 2 Modular County, Motorcycles, 911 First Responders, Nature 4 Seasons). All assets are modelled from scratch in Blender in that style; no pack files are used. Build list: `docs/REFERENCES.md`. | The packs are paid and Unreal-Engine-only; original assets keep the game's licence clean. | locked |
| D-25 | 2026-12-26 | The master reference is `docs/master_reference/Assetsville Game-Ready Assets - Assetsville Town.pdf`; check it before and after every Blender design (it replaces the ArtStation gallery). The player character is modelled in Blender (not a restyled CC0 model): blocky lofted limbs with 50/50 joint weights, rigid head/hands/feet, animations authored by script; walk and run loops share one length and are seeked by stride phase. | Your direction 2026-12-26. A scripted model matches the blocky reference people exactly, stays far under budget and keeps feet locked to ground speed. | locked |
| D-26 | 2026-12-26 | Day/night uses our own gradient sky shader with presets blended by a `TimeOfDay` node, not Sky3D. The sky shader updates at most every 0.02 game hours with incremental radiance; the sun swaps to a fixed moon below the horizon at zero energy. | The tuned look-dev sky already matches the references; four presets need no physical sky model; one less addon to maintain; measured cost about 1 ms with the clock running. | locked |
| D-27 | 2026-12-26 | Anti-aliasing is **TAA with MSAA off** (replaces MSAA 4x). The sun moves continuously; power-line wires cast shadows through a thicker shadow-only copy (6 cm). | Your play test: shadows shimmered as the sun moved, and stepping the sun looked like shifting. Measured with the sun turning 0.02 deg per frame: flickering pixels 1.08% (MSAA 4x) vs 0.076% (TAA); the Ultra filter alone only reached 0.37%. TAA without MSAA is also faster (80.9 vs 73.0 FPS) and brings VRAM under budget (462 vs 526 MiB); textures are only slightly softer. | locked |
| D-28 | 2026-12-26 | Soft shadows everywhere: sun angular distance 1.0 and blur 1.8, lamps blur 1.8 and light size 0.25, soft shadow filter Ultra (directional and positional). Replaces the crisper angular 1.5 / blur 0.6. | Your direction: softer, smooth-shaped shadows for all objects. Compared 8 settings: angular 2.5 and above, or blur alone, wash out thin shadows (poles, wires); 1.0 / 1.8 is soft and keeps them. Costs about 1 ms (noon 76.5 FPS). | locked |
| D-29 | 2026-12-26 | Blurrier shadows, and faint moon shadows: sun angular 1.6 / blur 2.6; lamps blur 3.0 / light size 0.6; time-of-day presets now carry shadow opacity, blur and angular distance, and the night preset sets the moon to opacity 0.3, blur 4.0, angular 0.4. Lamps keep full-strength shadows, so at night only lamp-lit objects show clear shadows. | Your direction: shadows should not show the exact shape of objects, and moonlight shadows should be much fainter than sunlight. Sun angular 2.0 or more makes PCSS shadows vanish; a wide moon (angular 1.6 with blur 4) cost about 9 FPS at night, angular 0.4 looks the same at that opacity and costs nothing. | locked |
| D-30 | 2026-12-26 | Audio sources: footsteps and UI clicks from Kenney Impact and Interface Sounds (CC0); wind, crickets, bird calls and the placeholder music are synthesised offline by our own script (`source_art/audio/build_ambience.py`, Blender Python with numpy, written as Ogg). Volumes are saved in `user://settings.cfg` section `[audio]` (WP1.6 settings reuse the file). No runtime generators or bus effects. | CC0 only (D-10); Kenney has no nature ambience, and own synthesis has no licence risk and loops exactly. The music is a placeholder to be replaced by a real composed track later. | locked |
| D-31 | 2026-12-26 | Saves are JSON in `user://saves/slot_N.json` with a `version` field, written atomically (`.tmp`, then the old file becomes `.bak`); a damaged save loads the backup, or fails with a message and the game carries on. Saved state comes from nodes in the group `persist` (`save_state` / `load_state`, keyed by path in the scene). Settings live in `user://settings.cfg` (`[audio]` by AudioManager, `[video]` by GameSettings). Automated runs ignore saved window and vsync settings. Web storage warning not built (Web dropped, D-21). | P1-D. Group-based state keeps the save system unaware of game objects, so vehicles and discoveries can join later without changing it. | locked |
| D-32 | 2026-12-26 | Menus follow your UI reference (blue gradient, white lines, framed arrow selectors, black header tab, squared pixel font Kenney High Square, CC0; replaces the cream and Nunito v1 theme). Only two volume settings: Master (every sound and the music) and Music; the Effects, Ambience and Interface buses stay in the mixer at fixed levels (100 / 85 / 70 %) and are no longer saved. UI scales with the window (stretch mode canvas_items, base 1280x720). | Your direction. Fewer settings keep the menu simple; the hidden buses still let us balance the mix. | locked |
| D-33 | 2026-12-26 | Menu over a blurred game instead of the blue gradient, centred; sliders on Master, Music and Render scale; WINDOW renamed SCREEN (WINDOWED / FULL SCREEN); QUIT TO DESKTOP in red with a confirmation page (GO BACK / YES, QUIT); saving closes the menu and shows "GAME SAVED"; quit buttons solid red with white text (readable over the blur); new interface sounds (navigate, press, switch, dial ticks, open, close). Scripted checks pass `-- --automated` so saved window settings never apply to them. | Your direction after trying the menu. | locked |
| D-34 | 2026-12-26 | Vehicle physics: one `VehicleBase` (RigidBody3D) with a `VehicleWheel` per wheel casting its own ray each tick; all tuning in a `VehicleConfig` resource (suspension from frequency and damping ratio, tyre slip curve, torque curve, gears, brakes, steering). Tyre forces are capped at the force that stops the wheel sliding in one tick, so nothing jitters; parked vehicles hold against gravity. The ground's surface comes from a `surface` meta on the collider (or the terrain's `surface_at`), not Area3D zones; 11 `SurfaceType` resources set grip and rolling resistance. Godot's default body damping is off for vehicles (drag is modelled). Automatic gearbox only for now. The lab harness (`--drive-test`) runs in CI. | Follows D-06 (no VehicleBody3D). Ray per wheel is cheap, predictable and works the same for the bike; collider meta costs nothing per tick, while zones would need overlap tracking. | locked |
| D-35 | 2026-12-26 | Motorbike: a `Motorbike` subclass of `VehicleBase` with both wheels on the centre line. A roll PD (torque scaled by the roll inertia, capped error for gentle tip-over recovery) leans the body to half of atan(v x yaw rate / g); the other half is drawn by tilting the body meshes and wheels about the ground line. Sideways tyre forces act at centre-of-mass height (no roll from cornering), drive and brakes at the ground (pitch, wheelies); the leaned spring's sideways push is cancelled. Wheelie (8 deg) and stoppie (10 deg) limits fade the drive or front brake; pitch eases towards the flight path in the air. Shared aids: ABS (brakes use at most 80% of grip), optional yaw assist, steering capped to 0.95 g at speed. Bikes shuffle backwards at 5 km/h. | Arcade, relaxed riding (no fail state, PLAN 6.4); the harness showed each aid was needed: without them the bike spun when braking out of a turn, wheelied under throttle, or landed jumps nose first. | locked |
| D-36 | 2026-12-26 | Getting on and off vehicles: a `VehicleUser` node on the player picks the nearest parked vehicle within its `enter_radius` and toggles with one action (F / gamepad Y). Each vehicle scene carries `Body/Seat`, `ExitLeft` and `ExitRight` markers, the prompt verbs, whether the rider shows (bike) or is hidden (car), the seated pose, and its own chase-camera distance. While riding, the player body has no collision and follows the vehicle, and its model is reparented to the seat. Getting off checks each exit with a capsule query and drops onto the ground, and is refused above 12 km/h. Collision comes back 2 physics ticks after getting off. Parked vehicles freeze beyond 55 m of the player. | One key, like most open-world games. A capsule check keeps the player out of walls and fences. Jolt treats a teleported kinematic body as a fast move, so restoring collision on the same tick launched the bike. Terrain3D only builds collision near the player, so far vehicles would fall through. The hands are posed by hand for now; IK comes with the rider work in 2.4. | locked |

## Version pins (D-14)

Use exactly these on every machine and in CI. Upgrade only between phases.

| Component | Version / commit | Verified | Notes |
| --- | --- | --- | --- |
| Godot editor | 4.8-stable (`4.8.stable.official.6b1d9928d`) | 2026-12-25, MacBook Air M5 | macOS arm64 build, SHA-512 checked against `SHA512-SUMS.txt` |
| Godot export templates | 4.8-stable | 2026-12-25 | SHA-512 checked; installed in ~/Library/Application Support/Godot/export_templates/4.8.stable |
| CI image | `barichello/godot-ci:4.8` | 2026-12-25 (Docker Hub tag pushed 2026-12-14) | |
| Blender | 5.3.1 | 2026-12-25, MacBook Air M5 | Homebrew cask; asset source files (`.blend`) go through Git LFS; export `.glb` |
| Git LFS | 3.8.1 | 2026-12-25 | works locally on this SHA-256 repo |
| Terrain3D | v1.1.0-stable (release zip, 2026-10-30) | 2026-12-25 spike S1 | supports Godot 4.5-4.8; installed in `addons/terrain_3d` in WP1.2 with desktop binaries only (macOS, Windows x86_64, Linux); Web: loads, collides, default shader fails to compile (see S1) |
| Road Generator | TBD at Phase 3 | - | 0.9.5 candidate |
| Sky3D | TBD: a `main` commit after the 4.8 init fix | - | v2.1 predates 4.8 |
| ProtonScatter | TBD at Phase 1 | - | |

## Spike results

Spikes run 2026-12-25 on the MacBook Air M5 with Godot 4.8-stable. Throwaway code lived outside the repo; only findings are kept.

### S1: Web viability (Terrain3D v1.1.0-stable + RigidBody3D)

Setup: one 256 m Terrain3D region generated at runtime, 5 `RigidBody3D` spheres dropped on it; pass = every ball rests on the terrain after 4 s. Web export: single-thread, `extensions_support = true`.

| Test | Result |
| --- | --- |
| Terrain3D 1.1.0 on Godot 4.8 (macOS, Compatibility) | loads, builds the region in 27-29 ms, renders, collision **PASS**, 120 FPS. `docs/images/s1_terrain3d_macos.png` |
| Web, Chrome, plain static server (no headers) | extension loads, collision **PASS**, 60 FPS, but **terrain is invisible**: `Size of uniform block MaterialUniforms in VERTEX shader exceeds GL_MAX_UNIFORM_BLOCK_SIZE (16384)`. `docs/images/s1_terrain3d_web.png` |
| Web, Chrome, COOP/COEP headers | same as without headers: single-thread GDExtension builds need no cross-origin isolation |
| Web download size | 10.8 MB gzip (engine side module 9.9 MB + Terrain3D 0.4 MB + main 0.6 MB); the no-extension look-dev build is 9.5 MB |
| Our own script-generated faceted ground (look-dev) on Web | renders identically to desktop, 60 FPS |
| Firefox, Safari, itch.io, GitHub Pages | not tested yet (no Firefox installed; hosting needs accounts) |

Decision **D-19 (proposed, confirm at the gate)**: Web demo = a small demo region (1 km or less) using our own faceted mesh terrain (generated or baked), no Terrain3D. Desktop uses Terrain3D. Next action in P1-B: Terrain3D needs a toon `shader_override` anyway for the flat-colour style; build it with few texture slots and re-test on Web. If it compiles under 16 KB of uniforms, the Web demo can use Terrain3D too.

### S3: outline method (inverted hull vs depth-edge post-process)

| Option | Evidence | Verdict |
| --- | --- | --- |
| Inverted hull (`outline.gdshader`) | look-dev 1080p uncapped: 1.96 ms/frame with outline, 1.96 ms without; selective (props, vehicles, characters only); constant 2 px width; small corner gaps on hard-edged boxes | **chosen** |
| Depth-edge post-process (full-screen quad, depth texture) | 2.64 ms/frame (+0.68 ms), +8 MiB VRAM (depth copy); outlines every grass blade (speckle noise) and terrain ridges; misses interior detail (no normal buffer in Compatibility); uneven width. Render: `docs/images/s3_depth_edge.png` | rejected |

Decision **D-18**: inverted hull is the only outline method. Imported hard-edged meshes bake smoothed normals into vertex colour (`extrude_mode = 2`). Web check of the hull outline: identical look in Chrome (`docs/images/look_dev_v0_web.png`).

### S2: Kenney Starter Kit Racing (commit `2f2e5f2`, MIT code, CC0 assets)

Imports and runs in Godot 4.8 with no errors or warnings (it targets 4.6 Forward+; we would run it in Compatibility).

| Part | What it does | Reuse? |
| --- | --- | --- |
| Physics | a rolling `RigidBody3D` sphere pushed by angular velocity; the visible model follows the sphere and is aligned to a ground ray. No suspension, wheels, gears or grip. Motorcycle lean is purely visual. | **replace** with the raycast-wheel `VehicleBase` (D-06); the sphere model cannot give believable suspension, bike balance or trailers |
| Input | `forward/back/left/right` actions with keyboard + gamepad events | reuse the pattern (we already use InputMap actions) |
| Visual tricks | body pitch from acceleration, lean `-steer * speed`, fork and front wheel steer, wheel spin from speed | reuse as reference for the visual layer on top of our physics |
| Effects | skid trails emit when drift intensity exceeds a threshold | reuse the idea (P2-E) |
| Audio | engine pitch remapped from speed (0.5 to 3.0), volume from throttle; screech volume from drift; impact volume from impact speed | reuse the idea; our engine uses 3-4 RPM-band loops (P2-E) |
| Assets | CC0 tracks, trucks, motorcycle | optional grey-box props for the Phase 2 test arena after a restyle (log in CREDITS.md) |

Hands-on feel test (driving with keyboard and gamepad) still needs a person: open `kenney` scenes/main.tscn in 4.8 and drive the motorcycle for 5 minutes; note anything that feels good to carry over.


## Reference projects (not dependencies)

| Project | Version | Licence | Use |
| --- | --- | --- | --- |
| Kenney Starter Kit Racing | commit `2f2e5f2` (2026-08-21) | MIT code, CC0 assets | S2 reference only |
