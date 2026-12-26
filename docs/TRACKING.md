# Progress and test tracking

One place to see every step of every phase and the result of every build test. Update it in the same commit as the work. Gate criteria: `docs/PLAN.md` section 7. Decisions: `docs/DECISIONS.md`.

Status values: `todo`, `doing`, `done`, `blocked`, `dropped`.

## Phase 0: Foundation, look-dev, spikes

| Step | Task (prompt) | Status | Date | Commit | Result / notes |
| --- | --- | --- | --- | --- | --- |
| 0.0 | AI context files (P0-0) | done | 2026-12-25 | `5c9d95d` | AGENTS.md, CLAUDE.md, 4 scoped instruction files, 6 prompt files |
| 0.1 | Install tools | doing | 2026-12-25 | - | All installed: Godot 4.8, templates, Godot Tools, Homebrew 7.0.22, Git LFS 3.8.1, gh 2.108.0, Blender 5.3.1; `gh auth login` is yours (docs/TOOLS.md) |
| 0.2 | Project skeleton and settings (P0-A) | done | 2026-12-25 | `5752b35` | Imports with no errors |
| 0.3 | Style bible and budgets (P0-C) | doing | 2026-12-25 | `8382769`, wp/0.10 | v0.1 toon (rejected), v0.2 low-poly realistically lit (current draft) |
| 0.4 | Shader kit (P0-D) | done, then reworked | 2026-12-25 | `6166c6a`, wp/0.10 | Toon/outline removed in look v1; sky and grass shaders kept; 45 PBR palette materials |
| 0.5 | Look-dev scene (P0-E) | doing | 2026-12-25 | `cd8f04d`, wp/0.10 | v0 "fine for a first look, not up to the mark"; v1 rebuilt toward Assetsville Town |
| 0.6 | Export presets and CI (P0-B) | doing | 2026-12-25 | `89d62eb`, `f8a7c4c`, `e68a7e7` | Local exports pass; checkout fixed (PR export run green); CI green from `efd049e` (smoke + 3 exports) |
| 0.7 | Spikes S1-S3 (P0-F) | done | 2026-12-25 | `d131a1d` | S1 Terrain3D desktop OK, Web shader fails; S2 Kenney kit runs; S3 hull outline chosen (now moot, D-20) |
| 0.8 | Version pins | done | 2026-12-25 | `d131a1d` | Godot, templates, CI image, Terrain3D |
| 0.9 | Style and renderer change (D-20, D-21) | done | 2026-12-25 | wp/0.10 | Forward+, Web dropped, PBR look |
| 0.10 | Your look sign-off against references | done | 2026-12-25 | `ece76f6` | 25 images in `docs/references/`; packs and Blender build list in `docs/REFERENCES.md` |
| 0.11 | Gate review (X-7), tag `v0.0` | todo | | | |

### Phase 0 gate

| # | Criterion | Status |
| --- | --- | --- |
| 1 | Look-dev matches your reference mood (sign-off) | pass: v1 accepted to move on ("proceed to next"); final look comes with Blender assets |
| 2 | Same scene runs from the editor and a macOS export | pass (v1 world in the exported app, 2026-12-25) |
| 3 | Web strategy decided | done: dropped (D-21) |
| 4 | Budgets and hardware baselines written | MacBook Air recorded; second Mac todo |
| 5 | Version pins recorded | pass |
| 6 | CI green | pass (`efd049e`) |

## Phase 1: Walk a small world

| Step | Task (prompt) | Status | Date | Commit | Result / notes |
| --- | --- | --- | --- | --- | --- |
| 1.1 | Third-person controller, camera, animation (P1-A) | done (your walk test passed; collision fixes in wp/1.1b) | 2026-12-25 | `e146fd6`, wp/1.1b | Walk/run/jump/coyote/buffer/slopes/interact, orbit camera with spring arm, procedural placeholder animation, footsteps by surface, keyboard + gamepad, 14 unit tests, walk test arena, main scene walkable | |
| 1.2 | Terrain3D map 0.5-1 km (P1-B) | done (v1) | 2026-12-25 | wp/1.2 | 1 km valley `tools/build_valley.gd` from `ValleyLayout`: rolling hills, mountain rim, dirt path, gravel clearing (for the farm), 5 terrain textures; footsteps read dirt/gravel/rock/grass from the terrain; main scene is now the valley, the old world is `scenes/main/country_road.tscn` |
| 1.3 | Grass, trees, rocks with wind and LOD (P1-B) | done (v1) | 2026-12-25 | wp/1.2 | `ValleyScatter`: 3,200 pines, 1,600 trees, 900 rocks, 1,500 bushes in MultiMesh cells with visibility ranges; trunk and rock colliders; `GrassField` streams wind-blown grass tiles around the player |
| 1.4 | Day/night presets (P1-C) | done (v1) | 2026-12-26 | wp/1.4 | `TimeOfDay` clock (24 real minutes per day) blends 4 `TimeOfDayPreset`s (dawn 6:24, noon 9:30-15:30, golden hour 18:24, night 20:12-4:36): sun colour/energy along an east-west arc through the tuned noon direction, moonlight at night (swap below the horizon at zero energy), ambient tint, exposure, fog colour/density/sun scatter, sky colours, clouds, stars. Lamps: farm porch light, barn yard light, a street light at the farm drive (with collider), house windows glow. `T` / D-pad right blends to the next preset in 3 s; `--time` / `--preset` flags; F3 shows the clock. Custom gradient sky kept (D-26) |
| 1.5 | Audio buses, footsteps, ambience, music manager (P1-C) | done (v1) | 2026-12-26 | wp/1.5-audio | Buses Master/Music/SFX/Ambience/UI; `AudioManager` autoload (saved volumes, UI sounds, pooled 3D one-shots, music crossfade, ambience layers); `FootstepAudio` on the player with a `SurfaceSoundSet` for 7 surfaces and a landing thump; `Soundscape` in both play scenes (wind, birds by day, crickets at night, music). Kenney CC0 footsteps and clicks; own synthesised ambience and placeholder music. Volume sliders come with the settings menu (1.6) |
| 1.6d | Menu tweaks (your direction) | done | 2026-12-26 | wp/1.6d-menu-tweaks | "GAME SAVED" message; QUIT TO DESKTOP and YES, QUIT now solid red with white text (the red text was hard to read) |
| 1.6c | Menu polish (your direction) | done | 2026-12-26 | wp/1.6c-menu-polish | Centred menu over a blurred, lightly shaded game (no blue tint); sliders on master volume, music and render scale (drag, click or left/right; a dial tick per step); SCREEN: WINDOWED / FULL SCREEN; red QUIT TO DESKTOP with a confirmation page (GO BACK, red YES, QUIT); SAVE GAME closes the menu and shows a SAVED GAME tab; new interface sounds |
| 1.6b | Menu restyle after your UI reference; two volumes only (your direction) | done | 2026-12-26 | wp/1.6b-menu-style | Blue gradient, white lines with square dots, black back circle and hexagon title tab, framed arrow selectors, bracketed main buttons, Kenney High Square font (CC0); settings: master volume, music, window, render scale, vsync; Effects/Ambience/Interface sliders removed (fixed mix levels); UI scales with the window |
| 1.6 | Pause, settings, save/load (P1-D) | done (v1) | 2026-12-26 | wp/1.6-menus | `PauseMenu` (Esc / Start) with resume, save, load, settings, quit; settings page with 5 volume sliders, window mode, render scale (FSR below 100%), vsync; `GameSettings` and `SaveSystem` autoloads; Player and TimeOfDay save and restore themselves; UI theme with Nunito (OFL); 7 new tests |
| 1.3a | Nature kit in Blender (trees, pines, rocks, bushes) | done (v1) | 2026-12-25 | `66fa9cd` | 14 models from `source_art/nature/build_nature_kit.py`, all within budget; used in the world with variants and fitted colliders |
| 1.3b | Farm kit in Blender (house, barn, silo, fences, power poles) and farmstead in the valley | done (v1) | 2026-12-25 | wp/1.3b | 14 models from `source_art/farm/build_farm_kit.py` within budget; tiling surface textures with triplanar mapping; farmstead in the clearing with colliders (porch walkable up its steps), picket yard, paddock, hay, mailbox, a 23-pole power line along the path with a branch to the house |
| 1.3c | Nature kit v2 from `docs/new_references/nature` | done (v2) | 2026-12-26 | wp/1.3c | Tall layered pines, forked broadleaf trees with cluster canopies, flat-topped light boulders, slab outcrops, airy bushes; new young pine, fern, three flower patches; valley scatter adds young pines, ferns and flowers. CI: export checkout falls back to the PR branch when a PR is merged before the job starts |
| 1.4b | Fixes from your play test (path up the mountains, shimmering shadows) | done | 2026-12-26 | wp/1.4b | The path now narrows out on the valley floor (ends at 335 m north and south, before the rim at 360 m); its bench, grass gap and tree lane end with it; the power line stops at the last pole (320 m); terrain rebuilt. Shimmer: the moving sun re-projected every shadow each frame, so the sun now turns in 0.25 degree steps (about one per second, a few cm per step); power-line wires no longer cast shadows (thinner than a shadow texel, they made crawling dotted shadows) |
| 1.4c | Smooth moving shadows, wire shadows back (your play test) | done | 2026-12-26 | wp/1.4c | TAA replaces MSAA 4x (D-27), so shadow edges glide as the sun moves instead of crawling; the sun moves every frame again (no 0.25 degree steps); wires cast a continuous soft shadow from a 6 cm shadow-only copy |
| 1.4e | Blurrier shadows; faint moon shadows at night (your direction) | done | 2026-12-26 | wp/1.4e | Sun angular 1.6 / blur 2.6 in all 7 scenes; lamps blur 3.0 / light size 0.6; presets carry shadow opacity, blur and angular distance (night: moon opacity 0.3, blur 4.0, angular 0.4), blended through dusk and dawn. New unit test for moon shadows |
| 1.4d | Soft shadows for every object (your direction) | done | 2026-12-26 | wp/1.4d | Sun in all 7 scenes: angular distance 1.0, blur 1.8; Ultra soft shadow filter; farm lamps (street, barn yard, porch) all cast soft shadows (blur 1.8, light size 0.25). Remaining frame-to-frame change is mostly grass swaying in the wind, not shadows (see test log) |
| 1.7 | Character asset (X-1/X-2) | done (v1) | 2026-12-26 | wp/1.7 | Traveller modelled in Blender from the master reference PDF (page 46) and `docs/new_references/people`: `source_art/characters/build_traveller.py` builds one body, 3 outfits (field jacket + jeans + backpack, white shirt + dark trousers, navy hoodie + khaki), 18-bone rig, idle/walk/run/fall; 848 tris visible at most (budget 3k). `TravellerCharacter` swaps outfit, skin (3) and hair (3); `RiggedAnimator` (AnimationTree) seeks the walk/run loops by stride phase so feet match ground speed and footsteps fire at contact. Placeholder model removed. Master PDF is now the reference to check before and after every design (`tools/pdf_pages.swift`) |

## Phase 2: Vehicle Lab

| Step | Task (prompt) | Status | Date | Commit | Result / notes |
| --- | --- | --- | --- | --- | --- |
| 2.1 | Test arena and bot-drive harness with telemetry | done (v1) | 2026-12-26 | `487e8f8` | `vehicles/test_lab/vehicle_lab.tscn`: arena built from code (straight, 140 km/h lane with bumps and a crest, 5/15/30 degree slopes, bumps and washboard, kerbs, jump, slalom cones, mud/sand/ice, figure-eight pad, 15 degree banked turn); `--drive-test` runs 10 scenarios, writes CSV to `user://telemetry/`, fails on NaN, over-speed, flips, jitter at rest or a missed goal; runs in CI; chase camera, HUD, F4 force overlay, R reset |
| 2.3 | Motorbike: balance, lean, steering, wheelie/stoppie limits, tip-over assist | done (v1, needs your ride) | 2026-12-26 | `7ee4896`, `0aa6efc` | `Motorbike` on the shared base (D-35): roll PD towards the lean the turn needs (half physical, half drawn), speed- and grip-limited steering, forks and bars turn, wheelie and stoppie limits, pitch assist in the air, rights itself after a fall in 0.3 s, kickstand lean when parked; shared base gained ABS, a yaw stability assist and tyre forces that use the body's real inertia (fixed a 2-tick wobble at rest); the lab starts on the bike, V switches to the pickup; tabletop jump fixed (it had a wall); 2 new tests |
| 2.4 | Get on / off vehicles in the main valley (part of the rider work) | done (first pass; rider IK later) | 2026-12-26 | `5126d25` | The motorbike (beside the spawn) and the red pickup (by the barn) are now in `scenes/main/main.tscn`. Walk up to one and an "F  RIDE" / "F  DRIVE" prompt appears; F (gamepad Y) gets on or in, F again gets off or out at the nearest free side (refused above 12 km/h with "SLOW DOWN"). The traveller sits on the bike in a new `ride` pose (Blender, hands on the bars); in the pickup the driver is hidden. The chase camera takes over while riding; the walking camera comes back facing the way the vehicle points. R resets the vehicle (gamepad reset moved to D-pad left), and it resets itself after 3 s upside down. Parked vehicles freeze more than 55 m from the player, because terrain collision only exists near the player. Riding is saved and loaded. New `VehicleUser` on the player; the HUD moved to `ui/hud/vehicle_hud.gd` and is shared with the lab; `--ride-test` checks it all in the valley (D-36); 2 new tests |
| 2.2 | `VehicleBase`, `Wheel`, `VehicleConfig` | done (v1) | 2026-12-26 | `487e8f8` | Raycast wheels on a RigidBody3D (D-34): spring-damper suspension with bump stop, slip-angle tyre grip in a friction circle, anti-roll bars, torque curve, 5-speed automatic (part-throttle upshifts, no hunting), reverse after 0.35 s of brake at a standstill (capped at 28 km/h), soft speed limiter, parked hold on slopes; 11 surface types; pickup config and scene; 9 unit tests |

Phases 3-7: add a table like the ones above when each phase starts (work packages in `docs/PLAN.md` section 7).

## Build test log

Newest first. One row per test run. "Evidence" points at a screenshot, log or CI run.

| Date | Build (commit / branch) | Platform | Test | Result | Numbers | Evidence |
| --- | --- | --- | --- | --- | --- | --- |
| 2026-12-26 | `5126d25` | GitHub Actions | Smoke job incl. drive harness for bike and pickup | pass | | |
| 2026-12-26 | wp/2.4-mount | macOS (window 1280x720) | Ride test in the main valley `--ride-test` | pass | bike: prompt, get on, 40 m slalom at 25 km/h, get off 0.96 m to the side, walking camera back; pickup: 19.5 m at 24 km/h, out 1.80 m to the side; save and load in memory while on foot and while riding both restore correctly | `docs/images/main_bike_prompt.jpg`, `docs/images/main_ride_bike.jpg` |
| 2026-12-26 | wp/2.4-mount (during work) | macOS | Ride test, first runs | **fail, fixed** | the bike shot 50 m away when getting off (Jolt saw the player teleport onto it with collision on: collision now stays off for 2 ticks after getting off); prompt drawn at the left edge (now centred); rider arms pointed down, then backwards (leaning the torso swings hanging arms back: arms now rotated 92 deg) | |
| 2026-12-26 | wp/2.4-mount | macOS headless | Unit tests; drive harness bike and pickup; walk tests; bench (regression) | pass | 46/46; bike 11/11, pickup 10/10 (numbers unchanged); arena 29.9 m, valley 27.2 m; bench 1080p 91 FPS, 1,314 draw calls (+140 for the two vehicles) | |
| 2026-12-26 | `0aa6efc`, `3b9ca55` | GitHub Actions | Smoke job | pass | | |
| 2026-12-26 | `7ee4896` | GitHub Actions | Smoke job incl. drive harness for bike and pickup | pass | | |
| 2026-12-26 | wp/2.3-motorbike | macOS headless | Drive harness, bike (11 scenarios incl. tip-over) and pickup (10) | pass | bike: 156 of 160 km/h, 0-100 km/h 4.8 s, steady at 140 km/h, lean 19 deg in the slalom and 26 deg in the figure-eight (body 10-13 deg), wheelie 5-8 deg (limit 8), stoppie 8-9 deg (limit 10), tyre slip under 6 deg except kerb hits, jump lands on both wheels, holds on 15 deg (0.027 m), stands up from lying flat in 0.3 s, jitter at rest 0.002 m/s; pickup unchanged | `docs/images/vehicle_lab_bike.jpg`, `user://telemetry/motorbike_*.csv` |
| 2026-12-26 | wp/2.3-motorbike (during work) | macOS headless | Drive harness, bike, first runs | **fail, fixed** | wobble at rest 0.08 m/s (tyre forces assumed too much mass; now from the inertia tensor); constant wheelie under throttle (drive now fades as the front goes light); kerb face read as a 58 deg stoppie (pitch now against the line between contacts); crash on the jump (the landing had a wall: now a tabletop); spin when braking out of a turn (ABS, half-strength rear brake, yaw assist, and the leaned spring no longer pushes sideways) | |
| 2026-12-26 | wp/2.3-motorbike | macOS | Unit tests; walk tests and bench (regression) | pass | 44/44; arena 29.9 m, valley 27.2 m; bench 1080p 102 FPS (noisy; 71 last run), 1,174 draw calls | |
| 2026-12-26 | `487e8f8` | GitHub Actions | Smoke job with the new drive-harness step | pass | | |
| 2026-12-26 | wp/2.1-vehicle-lab | macOS headless | Drive harness `--drive-test` (fixed 60 fps, and real time for straight + slope) | pass | 10/10 scenarios; top speed 153 of 155 km/h, 0-100 km/h 5.9 s; steady at 140 km/h over the bumps and the 4 degree crest (pitch under 8 degrees); jump clears the ramp; climbs 15 degrees and holds parked (0.004 m drift); reverse 28 km/h; jitter at rest 0.002-0.004 m/s; full run takes 2 s at fixed fps | `user://telemetry/*.csv` |
| 2026-12-26 | wp/2.1-vehicle-lab (during work) | macOS headless | Drive harness, first runs | **fail, fixed** | top speed 106 km/h (Godot's default body damping, now off for vehicles); figure-eight spawn off the ground (plane extended); reverse 63 km/h (now capped); 140 km/h run left the arena (shorter cruise); stuck in 3rd while cruising (part-throttle upshifts); parked on 15 degrees crept 0.14 m (hold now cancels gravity) | |
| 2026-12-26 | wp/2.1-vehicle-lab | macOS headless | Unit tests | pass | 42/42 (9 new vehicle tests) | |
| 2026-12-26 | wp/2.1-vehicle-lab | macOS editor | Walk tests and bench (regression) | pass | arena 29.9 m, valley 27.2 m; bench 1080p 71.1 FPS, 1,174 draw calls, 462 MiB | |
| 2026-12-26 | wp/2.1-vehicle-lab | macOS editor 720p | Lab screenshots: chase view, HUD, F4 overlay | pass | | `docs/images/vehicle_lab.jpg` |
| 2026-12-26 | `0c9e9ea` | GitHub Actions | Smoke job and macOS, Windows, Linux exports | pass | | |
| 2026-12-26 | wp/1.6d-menu-tweaks | macOS | Unit tests, menu flow checks, all pages captured | pass | 33/33; red buttons readable, GAME SAVED shown | `docs/images/pause_and_settings_menus.jpg` |
| 2026-12-26 | `ba5054b` | GitHub Actions | Smoke job | pass | | |
| 2026-12-26 | wp/1.6c-menu-polish | macOS | Unit tests | pass | 33/33 | |
| 2026-12-26 | wp/1.6c-menu-polish | macOS editor | Every page at 1280x720 (main, settings, quit, SAVED GAME tab); Esc flow; slider step changes the master volume; quit page back returns to PAUSED; save closes the menu and unpauses | pass | all correct; your saved volumes untouched | `docs/images/pause_and_settings_menus.jpg` |
| 2026-12-26 | wp/1.6c-menu-polish | macOS | Walk tests and valley `--bench=15` | pass | arena 29.3 m, valley 27.2 m; 1920x1080 71.1 FPS, 1,167 draw calls | |
| 2026-12-26 | wp/1.6c-menu-polish | macOS | Found: scripted checks ran fullscreen with your saved setting, because Godot hides engine flags like --resolution from the game | fixed | added `-- --automated`; walk tests, bench and shots were already detected | |
| 2026-12-26 | `6530363` | GitHub Actions | Smoke job | pass | | |
| 2026-12-26 | wp/1.6b-menu-style | macOS | Unit tests (volume test now checks only Master and Music are saved and the other buses keep their mix levels) | pass | 33/33 | |
| 2026-12-26 | wp/1.6b-menu-style | macOS editor | Menus at 1280x720 next to the reference; Esc open, settings, back, resume; live save/load round trip | pass | layout fits 720p; Esc flow correct; position and clock restored | `docs/images/pause_and_settings_menus.jpg` |
| 2026-12-26 | wp/1.6b-menu-style | macOS | Walk tests and valley `--bench` (bench now prints real window pixels, since the UI stretches from 1280x720) | pass | arena 29.3 m, valley 27.3 m (both 145 FPS: vsync on a 144 Hz display); 1920x1080 70.9 FPS, 1,167 draw calls | |
| 2026-12-26 | `37297a2` | GitHub Actions | Smoke job | pass | | |
| 2026-12-26 | wp/1.6-menus | macOS | Unit tests (7 new: round trip, atomic write and backup, damaged save uses backup, damaged save with no backup fails with a message, bad contents rejected, v0 migration, settings round trip) | pass | 33/33 | |
| 2026-12-26 | wp/1.6-menus | macOS editor | Live round trip in the valley: save at (70, 3.51, 45) and 17:15, move away and change the clock, load | pass | position and clock restored exactly; Esc opens the menu and pauses, Esc on settings goes back, Esc again resumes | `docs/images/pause_and_settings_menus.jpg` |
| 2026-12-26 | wp/1.6-menus | macOS | Walk tests and valley `--bench=20` | pass | arena 29.3 m; valley 27.2 m (one first run 28.0); 70.6 FPS, 1,213 draw calls, 462 MiB | |
| 2026-12-26 | `3bb3c30` | Play test (you) | Audio | sounds are good | | |
| 2026-12-26 | `3bb3c30` | GitHub Actions | Smoke job | pass | | |
| 2026-12-26 | wp/1.5-audio | macOS | Unit tests (5 new: bus layout, volumes saved and restored, footsteps for every surface, loops, UI sounds) | pass | 26/26 | |
| 2026-12-26 | wp/1.5-audio | macOS editor | Live audio check in the valley (CoreAudio): levels at 12:00 and 23:00 | pass | noon: wind 0.50, crickets 0, music on; 23:00: wind 0.33, crickets 0.60; bus peaks Master -15.7 dB, Music -16.5, Ambience -26.8 | |
| 2026-12-26 | wp/1.5-audio | macOS | Sound file check (loudness, brightness, loop seams) | pass | wind -20.7 dB RMS, crickets -29.1, music -17.0, birds -13 to -17 (peaks -3 dB); loop seams within 3x the average sample step (no click) | |
| 2026-12-26 | wp/1.5-audio | macOS | Walk tests with footstep audio | pass | arena 29.3 m (37 grass steps; one first-run 28.5 m, repeat 29.3 twice); valley 27.2 m (30 grass, 4 gravel) | |
| 2026-12-26 | wp/1.5-audio | macOS editor 1080p, vsync off | Valley `--bench=20` with audio | pass | 70.9 FPS, 1,172 draw calls, 462 MiB | |
| 2026-12-26 | wp/1.5-audio | macOS | Quit cleanly with audio playing | pass (windowed) | no leaks with CoreAudio; headless runs report "resources still in use" for streams still playing at quit, because the headless dummy audio driver never mixes (harmless, tests and CI unaffected) | |
| 2026-12-26 | `fe78805` | GitHub Actions | Smoke job | pass | | |
| 2026-12-26 | wp/1.4e-blurred-shadows | macOS editor | Blur comparison near street light and mailbox (angular/blur 1.0/1.8, 1.6/2.6, 2.0/3.2, 2.5/4.0) and night views (street light, open field, silo, dusk) | pass | 1.6/2.6 chosen; 2.0 and above make the shadows vanish. Night: lamp shadows clear and soft, moon shadows faint | `docs/images/blurred_shadows_night.jpg` |
| 2026-12-26 | wp/1.4e-blurred-shadows | macOS editor 1080p, vsync off | `--bench=12` at the farm, last commit vs new, run back to back twice (the machine gave noisy readings today) | pass | noon old 68.1 / 72.8, new 66.8 / 65.5 (about 1 ms); 23:00 old 96.7 / 111.2, new 127.5 / 114.7 (no cost). A wide moon (angular 1.6, blur 4.0) measured about 49-51 FPS and was dropped | |
| 2026-12-26 | wp/1.4e-blurred-shadows | macOS | Regression: unit tests, arena and valley walk tests | pass | 21/21; 29.3 m; 27.2 m | |
| 2026-12-26 | `fda0bef` | GitHub Actions | Smoke job | pass | | |
| 2026-12-26 | wp/1.4d-soft-shadows | macOS editor | Softness comparison (8 settings, same view at 16:48) and flicker by source | pass | chosen angular 1.0 / blur 1.8 / Ultra: 0.085% flickering pixels with the sun moving, 0.076% with it still, so shadows add only about 0.01%. With the sun still: grass off 0.044%, SSIL off 0.060%, SSAO off 0.068%, grass and trees off 0.034%; full-resolution SSIL/SSAO no better (0.075%) | `docs/images/soft_shadows_before_after.jpg` |
| 2026-12-26 | wp/1.4d-soft-shadows | macOS editor 1080p, vsync off | Valley `--bench=20`: noon; farm at night with lamp shadows; clock running | pass | 76.5 FPS (was 82.8); night farm 72.9; clock running 70.0 (was 78.0); 462 MiB | |
| 2026-12-26 | wp/1.4d-soft-shadows | macOS | Regression: unit tests, arena and valley walk tests | pass | 20/20; 29.3 m; 27.2 m | |
| 2026-12-26 | `7b4a665` | Play test (you) | TAA build | wires fine, still some flicker | asked for softer shadows on everything | |
| 2026-12-26 | `7b4a665` | GitHub Actions | Smoke job | pass | | |
| 2026-12-26 | wp/1.4c-smooth-shadows | macOS editor | Shadow flicker measurement: sun turned 0.02 deg per frame, 11 frame pairs at 640x360, pixels whose brightness changes by more than 0.03 | pass | MSAA 4x 1.08%; Ultra filter 1.11%; Ultra PCF without PCSS 0.37%; TAA 0.076%; TAA + Ultra 0.038%; final (TAA, wire shadows, continuous sun) 0.108% | |
| 2026-12-26 | wp/1.4c-smooth-shadows | macOS editor 1080p, vsync off | Valley `--bench=20` at noon and with the clock running; AA comparison at 17:00 | pass | noon 82.8 FPS (was 74.6), 12.1 ms; clock running 78.0 FPS (was 70.7); VRAM 462 MiB (now under the 512 budget). AA at 17:00: MSAA 4x 73.0 FPS / 526 MiB, TAA + MSAA 64.8 / 654, TAA only 80.9 / 462 | `docs/images/wire_shadows_taa.png` |
| 2026-12-26 | wp/1.4c-smooth-shadows | macOS | Regression: unit tests, arena and valley walk tests | pass | 20/20; arena 29.3 m; valley 27.2 m (now 60 FPS at 720p, was 30) | |
| 2026-12-26 | `158a4e9` | Play test (you) | Path and shadow fixes | 2 issues | wire shadows should stay; stepped sun looks like shifting. Fixed in wp/1.4c | |
| 2026-12-26 | `158a4e9` | GitHub Actions | Smoke job | pass | | |
| 2026-12-26 | wp/1.4b-fixes | macOS | Path ends, shadow stepping: aerial renders of both path ends, unit tests, valley walk test, `--bench=20` with the clock running | pass | path and line end on the meadow; 20/20; 27.2 m; 70.7 FPS, 1,223 draw calls | `docs/images/path_ends_v1.jpg` |
| 2026-12-26 | `5966436` | Play test (you) | Day/night build | 2 issues | path continued up the mountain rim; shadows shimmer like water. Fixed in wp/1.4b | |
| 2026-12-26 | `e9cc9de` | GitHub Actions | Smoke job (import, tests, name check) | pass | 20 tests | |
| 2026-12-26 | wp/1.4-day-night | macOS editor 1080p, vsync off | Valley `--bench=20`: noon at the spawn; night at the farm; clock running from 17:30 | pass | noon 74.6 FPS, 13.4 ms, 1,173 draw calls; farm at night 74.9 FPS, 1,301 draw calls (lamps, one shadowed spot); clock running 69.9 FPS (sky radiance + sun updates about 1 ms); 526 MiB | `docs/images/time_of_day_v1.jpg` |
| 2026-12-26 | wp/1.4-day-night | macOS | Regression: unit tests, arena / valley / valley-at-night walk tests, street light collision | pass | 20/20 (6 new: sun path, no light jumps while visible, preset holds, smooth blends every 0.01 h, wrap-around night); arena 29.3 m; valley 27.1 m; night 27.1 m; bot stops 0.4 m before the street-light post, the lane beside it is clear | `docs/images/time_of_day_v1_night_street.png` |
| 2026-12-26 | `17ab74c` follow-up | Play test (you) | Character rig in game | pass | you are satisfied with the rig | |
| 2026-12-26 | wp/1.7-character | macOS editor 1080p, vsync off | Valley `--bench=20` at the spawn with the new character | pass | 71.8 FPS, 13.9 ms (worst 44.9, first-second warm-up), 1,241 draw calls (+16 for the character), 1.19 M prims, 526 MiB | `docs/images/character_v1_world.png` |
| 2026-12-26 | wp/1.7-character | macOS | Regression: unit tests, arena walk test, valley walk test | pass | 14/14; arena 29.3 m, 37 footsteps (shorter stride now matches the authored walk), all states; valley 27.2 m, 37 footsteps, all states | |
| 2026-12-26 | wp/1.7-character | macOS headless | Animator check: player scene, `update_motion` for 2 s at 0 / 2.2 / 5.5 m/s | pass | thigh swing idle ~0, walk -26..20 deg, run -48..29 deg; footsteps alternate L/R: 5 at walk, 6 at run; no warnings | |
| 2026-12-26 | wp/1.7-character | Blender 5.3.1 + Godot 4.8 | Character build and import; gallery compared with master PDF page 46 and the people references | pass | head 196, outfits 484 / 412 / 376, backpack 168 tris; 4 animations, 18-joint skin; clean import; joints stay closed in run/fall poses | `docs/images/character_v1.png`, `docs/images/character_v1_back.png` |
| 2026-12-26 | `17ab74c` | GitHub Actions | Smoke job (import, tests, name check) | pass | | |
| 2026-12-26 | `f957828` | GitHub Actions | Smoke job (import, tests, name check) | pass | | |
| 2026-12-26 | wp/1.3c-nature-v2 | macOS editor 1080p, vsync off | Valley `--bench=20` at the spawn and in the forest | pass | spawn 75 FPS, 13.4 ms, 1,225 draw calls (was 982), 1.18 M prims; forest 87 FPS, 11.5 ms, 935 draw calls; 526 MiB. Draw calls now 82% of budget: watch this | `docs/images/nature_v2.png` |
| 2026-12-26 | wp/1.3c-nature-v2 | macOS | Regression: unit tests, arena walk test, valley walk test, tree collision | pass | 14/14; arena 29.8 m; valley 27.2 m (unchanged); tree trunk stops the bot at 3.35 m | `build/nature_v2_valley_1.png` |
| 2026-12-25 | `09eff8b` | GitHub Actions (PR #2) | Export jobs | **fail** | checkout exit 128: the PR was merged 31 s after opening, so `refs/pull/2/merge` was gone when the jobs started; not a build problem. Fixed in wp/1.3c (fallback to the PR branch) | run 51773054803 |
| 2026-12-25 | `09eff8b` | GitHub Actions (push) | Smoke job | pass | import, unit tests, lowercase check | |
| 2026-12-25 | wp/1.3b-farm-kit | macOS editor 1080p, vsync off | Valley `--bench=20` at the spawn and at the farm | pass | spawn 80 FPS, 12.6 ms, 982 draw calls, 1.07 M prims; farm 89 FPS, 11.3 ms, 1,000 draw calls, 1.08 M prims; 526 MiB | `build/farm_valley_1.png`, `docs/images/farm_v1.png` |
| 2026-12-25 | wp/1.3b-farm-kit | macOS | Farm collision (bot walks into each) | pass | barn wall 4.64 m, house wall 5.45 m, picket fence 2.64 m, paddock fence 21.6 m run stopped at the rail, power pole 4.54 m; porch: through the gate and up the steps (+0.5 m) to the door, 7.99 m | |
| 2026-12-25 | wp/1.3b-farm-kit | macOS | Regression: unit tests, arena walk test, valley walk test, tree collision | pass | 14/14; arena 29.9 m; valley 27.2 m (was 29.5: the bot now brushes the power pole 10 m ahead of the spawn; 29.6 m with farm colliders off); tree 3.31 m | |
| 2026-12-25 | `dc0c415` | GitHub Actions (push) | Smoke job | **fail** | Linux editor found no Terrain3D library: inline `# removed...` notes in `terrain.gdextension` were parsed into the next key, hiding `linux.debug.x86_64` (macOS keys were unaffected). Fixed by moving notes to their own `;` line; diagnostics step added to CI (`38f8a44`) | CI annotations |
| 2026-12-25 | wp/1.2-valley-terrain | macOS export (Universal) | Exported app: valley `--walk-test` | pass | 29.5 m, grass 26 / gravel 4; Terrain3D framework ships; export prints one harmless Terrain3D export-plugin script error (`plugin.terrain` is null when headless) | |
| 2026-12-25 | wp/1.2-valley-terrain | macOS editor 1080p, vsync off | Valley `--bench=20` | pass | 73 FPS, 13.6 ms (worst 19.9), 854 draw calls, 1.03 M prims, 526 MiB (VRAM still just over 512, unchanged) | `docs/images/valley_v1.png` |
| 2026-12-25 | wp/1.2-valley-terrain | macOS | Valley collision and surfaces | pass | tree trunk stops the bot at 3.31 m, open lane 31.9 m; `surface_at` gives dirt on the path, gravel in the clearing, grass in the meadow, rock on the rim | |
| 2026-12-25 | wp/1.2-valley-terrain | macOS | Regression: unit tests, arena walk test, valley walk test | pass | 14/14; arena 29.9 m, concrete 21 / grass 9, cv 0.018; valley 29.5 m, grass 26 / gravel 4 | |
| 2026-12-25 | `9db84d6` | GitHub Actions (push) | Smoke job | **fail** | checkout pass; "Import project" step fails on Linux (same project imports clean on macOS from a fresh clone); annotations added in `e68a7e7` to read the errors | run 51752760535 |
| 2026-12-25 | local, SHA-256 clone | macOS | Git LFS 3.8.1: commit a 200 KB `.blend` | pass | stored as LFS pointer, `git lfs fsck` OK; GitHub upload not yet tested | |
| 2026-12-25 | wp/1.3a-nature-kit | macOS | Regression with kit models: unit tests, walk test, main world bench 1080p | pass | 14/14; walk test unchanged; 148 FPS, 6.8 ms, 256 draw calls, 273 k prims (was 506 k), 526 MiB | `build/look_dev_v2.png`, `build/main_kit.png` |
| 2026-12-25 | wp/1.3a-nature-kit | macOS headless | Bot runs into a kit tree | pass | stops at the trunk (4.37 m) | |
| 2026-12-25 | wp/1.3a-nature-kit | Blender 5.3.1 headless | Build nature kit; budget check | pass | trees 268, pines 68, rocks 80, bushes 80 tris (budgets 300/300/100/80); first try caught a 304-tri tree | `build/kit_gallery.png` |
| 2026-12-25 | wp/1.1b-collision-fixes | macOS | Regression: unit tests, arena walk test, main world bench 1080p | pass | 14/14; walk test unchanged (29.8 m, concrete 21 / grass 9, cv 0.015); 140 FPS, 7.1 ms, 229 draw calls | |
| 2026-12-25 | wp/1.1b-collision-fixes | macOS headless | Bot runs into each object (`--climb-test --spawn --yaw`) | pass | pickup: stops at 4.70 m; bike: 2.20 m; pole: 3.50 m; fence: 2.64 m; control run on open grass: 30.8 m | |
| 2026-12-25 | wp/1.1b-collision-fixes | macOS editor | Overview and road-end renders | pass | mountains no longer cover the road ends; far plain fills the horizon; poles stay inside the play area | `build/overview2.png`, `build/road_end.png` |
| 2026-12-25 | `e146fd6` | you, MacBook Air | 10-minute walk test | pass with issues | Good: physics, jumps, run, lighting, shadows, grass. Issues: walked through car, bike, power poles, fence; one pole looked like it stood on a mountain. All fixed in wp/1.1b | |
| 2026-12-25 | `e146fd6` | GitHub Actions (push) | Smoke job incl. unit tests | pass | import clean, 14 tests pass on Linux | run 51760374621 |
| 2026-12-25 | wp/1.1-player-controller | macOS export (Universal, ad-hoc) | Exported app: main world `--walk-test` + `--shot` | pass | 27.8 m, all states, 30 footsteps, camera cv 0.001 | |
| 2026-12-25 | wp/1.1-player-controller | macOS editor 1080p, vsync off | Main world `--bench=10` with the player walking | pass | 138 FPS, 7.2 ms (worst 28.5), 279 draw calls, 508 k prims, 526 MiB | `build/main_player.png` |
| 2026-12-25 | wp/1.1-player-controller | macOS headless | `--climb-test` on each ramp and the stairs | pass | 10/20/30/40 deg: 2.95 m (top); 50 deg: 0.00 m (blocked, as designed); stairs 1.75 of 1.8 m | |
| 2026-12-25 | wp/1.1-player-controller | macOS editor 720p | `--walk-test` at vsync 60, capped 144, capped 60 | pass | Repeatable: 29.9 m, max 5.50 m/s, 2 jumps, all states hit, footsteps concrete 21 / grass 9; camera smoothness cv 0.008 (60), 0.028 (140), 0.033 (60 capped) | |
| 2026-12-25 | wp/1.1-player-controller | macOS headless | Unit tests `tests/run_tests.gd` | pass | 14 run, 0 failed | |
| 2026-12-25 | wp/1.1-player-controller | macOS headless | Import with no errors or warnings | pass | | |
| 2026-12-25 | wp/1.1 (during work) | macOS editor | Walk test before fixes | **fail, fixed** | footsteps always "grass" (slide collisions empty when snapped; now a ray); runs not repeatable (real mouse moved the camera in bot mode; now camera input is off in automated runs) | |
| 2026-12-25 | `efd049e` | GitHub Actions (push + PR #1) | Smoke job and macOS/Windows/Linux exports | pass | first fully green CI | runs 51753278334, 51753283369 |
| 2026-12-25 | `e68a7e7` | GitHub Actions (push) | Smoke job, with error annotations | **fail** (harmless cause) | only errors: "Unable to load fontconfig" (CI image lacks the library); filtered in the next commit | run 51752962908 |
| 2026-12-25 | `f8a7c4c` | GitHub Actions (PR #1) | Export macOS, Windows, Linux | pass | SHA-256 checkout fix works | run 51750745932 |
| 2026-12-25 | `f8a7c4c` | GitHub Actions (push) | Smoke job | **fail** | "Import project" step | run 51750740185 |
| 2026-12-25 | wp/0.10-look-v1 (v1.1 colour pass) | macOS editor, Forward+ | Render + `--bench=8` 1080p, vsync off, after matching colours to the references | pass | 143 FPS, 7.0 ms (worst 16.8), 766 draw calls, 534 k prims, VRAM 526 MiB | `docs/images/look_dev_v1.png` |
| 2026-12-25 | wp/0.10-look-v1 | macOS editor, Forward+ | Look-dev v1 render + `--bench=8` at 1080p, vsync off | pass | 129 FPS, 7.7 ms, 767 draw calls, 534 k prims, VRAM 526 MiB (just over the 512 budget) | `docs/images/look_dev_v1.png` |
| 2026-12-25 | wp/0.10-look-v1 | macOS editor | Headless import, no errors/warnings | pass | | |
| 2026-12-25 | `f8a7c4c` (local) | macOS | SHA-256 checkout script against the public repo | pass | | |
| 2026-12-25 | `d131a1d` | GitHub Actions (push + PR #1) | Smoke and export jobs | **fail** | checkout: "couldn't find remote ref <64-hex>" | runs 51745387252, 51746469421 |
| 2026-12-25 | spike S1 | Chrome (WebGL2), plain and COOP/COEP servers | Terrain3D 1.1.0 + RigidBody3D | partial | collision pass, terrain shader fails (uniform block > 16 KB), 60 FPS, 10.8 MB gz | `docs/images/s1_terrain3d_web.png` |
| 2026-12-25 | spike S1 | macOS editor | Terrain3D 1.1.0 + RigidBody3D | pass | 120 FPS, region built in 27 ms | `docs/images/s1_terrain3d_macos.png` |
| 2026-12-25 | spike S3 | macOS editor 1080p | Outline cost: hull vs depth-edge | done | hull ~0 ms, depth-edge +0.68 ms, +8 MiB | `docs/images/s3_depth_edge.png` |
| 2026-12-25 | spike S2 | macOS editor | Kenney Starter Kit Racing in 4.8 | pass | imports and runs, no errors | |
| 2026-12-25 | `89d62eb` | Chrome headless (WebGL2) | Look-dev v0 Web export | pass | 60 FPS (rAF cap), 9.5 MB gz wasm | `docs/images/look_dev_v0_web.png` |
| 2026-12-25 | `89d62eb` | macOS export (Universal 2, ad-hoc) | Launch + `--shot` | pass | identical render | |
| 2026-12-25 | `89d62eb` | local | Export macOS, Web, Windows, Linux | pass | | |
| 2026-12-25 | `cd8f04d` | macOS editor, Compatibility | Look-dev v0 `--bench=8` 1080p | pass | 507 FPS uncapped, 201 draw calls, 87 MiB | `docs/images/look_dev_v0.png` |
| 2026-12-25 | review | Claude | v1 vs the 25 references in `docs/references/` | gap noted | colours fixed in v1.1; still missing: textures, detailed trees, cars, people, signs, town buildings (Phase 1-2 assets) | |
| 2026-12-25 | review | you | Look-dev v0 visual review | **not up to the mark** | | target changed to Assetsville Town (D-20) |
