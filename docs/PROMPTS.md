# Sancharam: Prompt Library (v1.1)

Companion to `PLAN.md`. Every task prompt below assumes the Master Context Block (section 0) or MCB-lite (section 0.1, loaded through the repo's instruction files) is already in the chat. Fill the `{{placeholders}}` and `<...>` values. One task per chat.

Working title: Sancharam (replace it everywhere if you rename the game, see decision D-12).

## 0. Master Context Block (paste first)

Use this full version in tools without instruction-file support. Where instruction files are set up, use MCB-lite (section 0.1) instead.

```text
You are a senior game developer and technical artist helping me build "Sancharam": a single-player, stylised open-world travel game in Godot 4.8 (GDScript only; no C#; no custom native code).

GAME: relaxed exploration on foot and by vehicle (motorbike first, then car, bus, truck, trailer) across varied climates. Pillars: great-feeling arcade-sim vehicles; screenshot-worthy stylised visuals; calm exploration with no fail states; small fast install; consistency over quantity.

LOCKED DECISIONS
- Godot 4.8 stable (pinned). Primary platform macOS desktop; small Web demo if viable; Windows/Linux via CI.
- Renderer: Compatibility on every platform (Web = WebGL2). No normal/roughness buffer, volumetric fog, SSR, TAA/FXAA/SMAA, CompositorEffects. Use MSAA. Depth and screen textures are available. No automatic instancing (use MultiMesh for repeated props).
- Physics: Jolt. Vehicles = custom raycast-wheel controller on RigidBody3D with VehicleConfig resources (not VehicleBody3D).
- Style: flat-colour low-poly, faceted normals, 3-band toon, cool tinted ambient, optional thin ink outline (inverted hull, screen-space width), gradient sky + depth fog, locked palette (docs/STYLE_BIBLE.md). Global shader uniforms: outline_width, outline_color, toon_band_1, toon_band_2, toon_mid_level, toon_softness.
- Addons (MIT, pinned): Terrain3D, Road Generator, Sky3D, ProtonScatter. Terrain3D is the only native extension; we write no native code.
- World: streamed regions (each within ~8x8 km of origin; origin shifting beyond).
- Web-safe code: no threads, no procedural audio generation, no reliance on AudioEffects.

CONVENTIONS: typed GDScript; files and folders lowercase snake_case, PascalCase classes/nodes; @export for tunables; Resources for data; signals up, calls down; no long node paths (use unique names or exported paths); physics in _physics_process; no per-frame allocations in hot paths; 1 unit = 1 m, +Y up, forward = -Z; assets as .glb kept next to the scene that uses them, shared items in shared/, third-party in addons/; every asset logged in CREDITS.md (prefer CC0/MIT; never NC); fictional brands only.

PROCESS: phased with test gates; budgets in docs/BUDGETS.md; do only what the task asks; ask at most 3 clarifying questions if truly blocked, otherwise state assumptions.

OUTPUT: complete runnable files with paths, a short explanation, exact test steps with expected results, then risks/limitations. No "...rest of code" placeholders. Use only Godot 4.8 APIs; if unsure, say so and name the doc page to verify.
```

### 0.1 MCB-lite (always-on instructions file, about 150 words)

Save as `.github/copilot-instructions.md` (or `AGENTS.md`; use only one of the two).

```markdown
# Sancharam rules
- Godot 4.8, typed GDScript only. Compatibility renderer everywhere (Web must stay possible): no normal/roughness buffer, volumetric fog, TAA/FXAA/SMAA or CompositorEffects; MSAA only; no automatic instancing, use MultiMesh.
- Jolt physics. Vehicles: custom raycast-wheel RigidBody3D + VehicleConfig resources, never VehicleBody3D.
- Style, budgets, decisions: docs/STYLE_BIBLE.md, docs/BUDGETS.md, docs/DECISIONS.md.
- Conventions: files/folders lowercase snake_case; PascalCase classes; @export tunables; signals up, calls down; no long node paths; physics in _physics_process; no per-frame allocations; Web-safe (no threads, no procedural audio).
- Assets live next to the scene that uses them; shared items in shared/; third-party in addons/. Fictional brands only.
- Godot 4 API only: @export, @onready, await, signal.connect(callable), instantiate(), CharacterBody3D.velocity + move_and_slide(), Node3D/MeshInstance3D, source_color, randf_range.
- Output: minimal diffs, no recap, state assumptions, give test steps. Do not run builds, tests or exports unless asked.
```

### 0.2 Blank template

```text
TASK ID: {{id}}   PHASE: {{n}}
GOAL: {{one sentence}}
INPUTS: {{existing files, scenes, assets, constraints}}
REQUIREMENTS: {{bullets}}
OUT OF SCOPE: {{bullets}}
DELIVERABLES: {{files and paths}}
ACCEPTANCE TESTS: {{observable checks}}
FORMAT: complete files, then test steps, then risks.
```

### 0.3 Micro-prompt (when instruction files are set up)

```text
Goal: <one sentence>
Files: <paths or attached selection>
Do: <2-5 bullets>
Don't: <2-3 bullets>
Output: <diff only | full file | plan only>; max 5 explanation bullets
Done when: <observable test>
```

### 0.4 Handoff note (to start a fresh chat)

```text
State: <what exists, with paths>
Done: <last accepted change>
Problem: <one symptom + repro + the 10-30 relevant lines>
Tried: <2 bullets>
Next: <the single ask>
```

## 1. Phase 0 prompts

**P0-0: AI context files**

```text
TASK P0-0: Set up AI context files. No gameplay code.
Create .github/copilot-instructions.md (MCB-lite from docs/PROMPTS.md, max 150 words), .github/instructions/{gdscript,shaders,vehicles,assets}.instructions.md (keyword-rich description, narrow applyTo, max 40 lines each), and one .github/prompts/<id>.prompt.md for each Phase 0 task only (P0-A to P0-F): one task per file; description, agent, model fallback; link to instruction files instead of repeating them. Create later phases' prompt files when each phase starts. Link docs instead of copying them. No applyTo "**".
Acceptance: in a fresh chat, running /p0-a loads the right rules and nothing else.
```

**P0-A: Repo, project settings, VS Code**

```text
TASK P0-A: Create the project skeleton. No gameplay code.
Deliver: folder tree from the layout in docs/PLAN.md section 6.1; project.godot (Compatibility renderer everywhere, Jolt physics, MSAA 3D 4x, physics 60 Hz, window 1280x720, shader globals outline_width=2.0, outline_color=#2B2438, toon_band_1=0.35, toon_band_2=0.70, toon_mid_level=0.45, toon_softness=0.02, DebugOverlay autoload on F3); .gitignore (.godot/, *.translation, build/* with !build/.gdignore, reference/); .gitattributes (text=auto eol=lf, and Git LFS for .blend .kra .psd .wav .flac .exr .hdr); .editorconfig (tabs for .gd); empty .gdignore in source_art/, reference/ and build/; README (setup, controls); CREDITS.md (empty table: asset, source URL, author, licence, date, changes); docs/DECISIONS.md seeded with D-01..D-14; docs/BUDGETS.md with the budgets table and a hardware-baseline section; .vscode settings.json, launch.json (run project, run current scene) and extensions.json (Godot Tools).
Constraints: macOS paths for the Godot executable; commit .uid and .import files; all files and folders lowercase snake_case except root docs; set up Git LFS before any binary is committed.
Acceptance: project opens in Godot 4.8 with no errors; F5 from VS Code launches it; git status is clean after the first import.
```

**P0-B: Export presets and CI**

```text
TASK P0-B: Export presets and CI.
Create export_presets.cfg with presets "Web" (single-thread, no extensions support, desktop VRAM compression), "macOS" (Universal 2, zip; bundle id com.<yourname>.sancharam using only letters, digits, hyphens and periods; Codesign = Built-in (ad-hoc only); Notarization = Disabled; enable the Disable Library Validation entitlement because Terrain3D is a GDExtension and the app is ad-hoc signed), "Windows Desktop" (x86_64, exe + pck, modify_resources off), "Linux" (x86_64), exporting to build/<platform>/.
Create .github/workflows/build.yml based on godot-ci: container barichello/godot-ci:4.8 (verify the tag exists), checkout with lfs: true, move export templates, godot --headless --export-release, upload-artifact. Triggers: a quick import/smoke job on every push; the full 4-platform exports only on version tags and pull requests (saves free Actions minutes and LFS bandwidth). Optional GitHub Pages deploy of the Web build on tags only.
Explain: installing export templates locally, testing the Web build with Godot's serve.py, the known Web limits, and how apps shared with others hit Gatekeeper.
Acceptance: YAML validates; local Web and macOS exports succeed; artifact names documented.
```

**P0-C: Style bible and budgets**

```text
TASK P0-C: Write docs/STYLE_BIBLE.md (one page) and refine docs/BUDGETS.md.
Inputs: my reference screenshots (attached or described).
Extract: palette (max 28 colours, hex, grouped), shape language, lighting and shadow rules, outline rules, sky and fog rules, mountains and foliage rules, UI style, audio mood.
Encode: flat-colour low-poly, faceted normals, 3 toon bands, cool tinted ambient, optional thin ink outline, triangle budgets per asset class, units/axes/naming, Blender-to-glTF export checklist, Godot import settings.
Also propose performance budgets (FPS, draw calls, triangles, VRAM, download size) for each of my Macs and a Web demo, labelled as proposals.
Acceptance: another artist could produce a matching asset using only these documents.
```

**P0-D: Shader kit**

```text
TASK P0-D: Write Compatibility-safe shaders in shared/shaders/ plus palette materials in shared/materials/.
1) toon.gdshader: albedo (source_color), optional vertex colour, faceted normals via dFdx/dFdy, custom light() with 3 bands from the global uniforms, no specular, ATTENUATION for shadows, ambient left to the Environment.
2) outline.gdshader: inverted hull (cull_front, unshaded), screen-space constant width in pixels at 1080p from outline_width, colour from outline_color, a switch between normal-based and radial extrusion, no NaNs; document limits for hard-edged meshes.
3) sky_gradient.gdshader (sky): zenith, horizon and ground colours, sun disc from LIGHT0, optional flat-shape clouds.
4) grass.gdshader: base-to-tip gradient, world-space wind sway, cull_disabled, fog-compatible.
5) one ShaderMaterial .tres per palette colour sharing one outline material.
Constraints: Godot 4.8 shading language; no normal/roughness buffer. Give a "what you should see" note per shader.
```

**P0-E: Look-dev scene and debug overlay**

```text
TASK P0-E: Build scenes/look_dev/ and core/debug_overlay.gd.
Scene: script-generated faceted ground (noise hills, flat centre), three props (pine, round tree, rock) scattered by seed, a grass MultiMesh patch, a placeholder motorbike and a placeholder standing character from primitives using palette materials, a DirectionalLight3D with soft shadows, an Environment (sky shader, tinted ambient, depth fog), an orbit camera (mouse), O toggles the outline, F12 saves a screenshot, and a --shot=<path> command-line flag saves a screenshot and quits.
Debug overlay (autoload, F3): FPS, frame ms, process and physics ms, draw calls, objects, primitives, VRAM, static memory, renderer name, OS, debug/release.
Acceptance: runs identically in the editor, a macOS export and a Web export; no shader errors; the screenshot matches the style-bible mood.
```

**P0-F: Spikes**

```text
TASK P0-F: Three throwaway spikes. Record findings in docs/DECISIONS.md.
S1 Web viability: Terrain3D (one 256 m region) plus a RigidBody3D in a Web export. Try single-thread first, then Extensions Support with the PWA option or headers. Test Chrome, Firefox and Safari, and itch.io and GitHub Pages hosting. Record FPS, download size and failures. Confirm Terrain3D, Road Generator and Sky3D versions that support Godot 4.8. Fallback: a baked static mesh from Terrain3D.bake_mesh().
S2 Vehicle feel: open Kenney's Starter-Kit-Racing in Godot 4.8. List what to reuse (input mapping, drift smoke, audio) versus replace, try its motorcycle, and note handling issues.
S3 Outline comparison on macOS and Web: inverted hull versus depth-edge post-process (depth texture available, no normal buffer). Compare quality, cost in ms and artifacts.
Output: a decision table (option, evidence, recommendation) and next actions.
```

## 2. Phase 1 prompts

**P1-A: Character, camera, animation**

```text
TASK P1-A: Third-person character (CharacterBody3D).
Features: walk, run, jump, fall, land, slope handling, coyote time, camera-relative movement, orbit camera with spring-arm collision, state machine (idle, walk, run, jump, fall, land, interact), animation-tree hooks, footstep events by surface, InputMap for keyboard and gamepad.
Deliver: player/ scenes and scripts, input actions, a test scene with flat ground and a ramp, unit tests for pure movement math.
Constraints: 60 Hz physics, no per-frame allocations, Web-safe, uses the look-dev placeholder character.
Acceptance: a 10-minute walk test; no jitter at 60 and 144 Hz; works on a gamepad.
```

**P1-B: Terrain3D map and foliage**

```text
TASK P1-B: 0.5-1 km Terrain3D map.
Steps: install Terrain3D (pinned version), region size 256, import or sculpt a heightmap, 3-5 flat-colour ground textures from the palette, dynamic collision, instancer for grass, trees and rocks with LOD and visibility ranges, wind sway (grass.gdshader plus a tree variant), ProtonScatter for hand-placed clusters.
Deliver: scene, data directory layout, setup notes, and how to bake a static-mesh fallback for Web.
Constraints: Compatibility renderer; mention the macOS Gatekeeper quarantine fix; budgets from docs/BUDGETS.md.
Acceptance: stable FPS at budget; acceptable LOD popping; the character collides with the terrain.
```

**P1-C: Time of day and audio foundation**

```text
TASK P1-C: Atmosphere and audio foundation.
Atmosphere: day/night (Sky3D or a custom gradient) with presets dawn, noon, golden hour and night driving sun colour and angle, ambient tint, fog colour and density, and sky colours; palette-safe; works in Compatibility.
Audio: buses Master, Music, SFX, Ambience and UI with volume settings; an AudioManager autoload (play, crossfade music, ambience layers); footsteps by surface; wind and birds ambience; UI clicks; Web-safe (sample playback, no effects or generators).
Acceptance: presets blend smoothly; volumes persist; no audio errors in the Web build.
```

**P1-D: Menus, settings, save**

```text
TASK P1-D: Core UI and persistence.
Pause menu; settings (master/music/SFX volume, window mode, resolution scale, vsync); a SaveSystem autoload (JSON in user://, version field, atomic write, migration hook) saving player position and time of day; settings in ConfigFile.
Deliver: scenes and scripts, a theme following the style bible (rounded, chunky, OFL font), tests for serialisation and migration.
Constraints: on Web, user:// needs IndexedDB/cookies, so detect and warn.
Acceptance: a save/load round trip works; a corrupt save is handled gracefully.
```

## 3. Phase 2 prompts

**P2-A: Test arena and bot-drive**

```text
TASK P2-A: Vehicle test arena and automated drive harness.
Arena: flat plane; 5, 15 and 30 degree slopes; bump strips; washboard; kerbs; jumps; a banked turn; slalom; mud, sand and ice grip zones (Area3D with SurfaceType); a long straight; a figure-eight loop.
Harness: scripted input sequences (accelerate, brake, slalom, jump) driving any VehicleBase; CSV telemetry (speed, wheel slip, suspension compression, roll/pitch, contact count); fail on NaN, speed over cap, flips, or jitter above a threshold.
Acceptance: the harness runs headless and prints PASS or FAIL.
```

**P2-B: VehicleBase, Wheel, VehicleConfig**

```text
TASK P2-B: Raycast-wheel vehicle base on RigidBody3D (Jolt).
Components: VehicleConfig (Resource), Wheel (RayCast3D or ShapeCast3D), VehicleBase, VehicleInput abstraction (player, AI, bot).
Physics: per-wheel spring-damper suspension along local up; friction circle (drive/brake plus lateral force from a slip-angle Curve); anti-roll; aerodynamic drag; downforce; low centre of mass; engine torque curve x gear ratios x final drive; simple automatic gearbox with hysteresis; engine braking; steering angle versus speed curve.
Deliver: scripts, an example 4-wheel config, debug drawing of forces and contacts, unit tests for curve lookups and gear logic.
Constraints: fixed-step safe, no allocations in _physics_process.
Acceptance: stable at 140 km/h over slopes and bumps; no oscillation at rest; passes the bot harness.
```

**P2-C: Motorbike and rider**

```text
TASK P2-C: Arcade motorbike on the shared base, plus rider rig.
Bike: two wheels; auto-balance via a PD controller on roll toward a target lean from steering, speed and lateral acceleration; visual lean separate from physical lean; speed-sensitive steering; wheelie and stoppie limits; kickstand/idle stabilisation; tip-over assist (gentle recovery, no fail state).
Rider: seat anchors; IK targets for hands (handlebar) and feet (pegs); torso lean; mount/dismount state machine with animations; camera hand-off.
Deliver: bike scene and config, rider rig script, tuning notes.
Acceptance: 5 testers ride 10 minutes without fighting the controls; no physics explosions. If not stable after 5 structured tuning sessions, report it and propose switching to car-first.
```

**P2-D: Camera, input, tuning panel**

```text
TASK P2-D: Chase camera, input and live tuning.
Camera: spring-arm chase with speed-based FOV, look-around (mouse and right stick), collision avoidance, smoothing, reset-behind. The camera rig is a sibling of the vehicle body, not a child.
Input: InputMap for keyboard and gamepad (analog steering, throttle, brake; dead zones; smoothing; invert options; remapping hooks).
Tuning panel (F4): sliders bound to VehicleConfig fields, save/load .tres, copy values to the clipboard, a small telemetry graph (speed, slip).
Acceptance: values change live without restart; saved configs reload identically.
```

**P2-E: Vehicle audio and effects**

```text
TASK P2-E: Vehicle audio and effects (Web-safe).
Audio: engine loops by RPM band (3-4 loops crossfaded with pitch_scale), load layer, gear-shift thump, wind by speed, tyre squeal by slip, suspension bottom-out and collision impacts by impulse. No AudioStreamGenerator and no audio-effect dependence.
FX: dust and skid particles in flat palette colours (GPUParticles3D within Compatibility limits), headlight, brake light, indicators, horn.
Deliver: VehicleAudio and VehicleFX components plus an AudioSet resource.
Acceptance: smooth RPM transitions; no clicks at loop points; FX cost within budget.
```

## 4. Phase 3 prompts

**P3-A: Region blockout, roads, village**

```text
TASK P3-A: First region (about 2x2 km).
Steps: define RegionConfig (id, bounds, biome); sculpt terrain with clear landmarks and a main loop road; build roads with Road Generator (flatten Terrain3D, markings, junctions); place a village from a modular kit (5-8 building variants, props, walls, fences); spawn points and fast-travel markers.
Deliver: region scene, road scene, kit piece list with triangle counts, placement conventions.
Acceptance: a 20-minute ride loop is readable and varied; no floating or buried props; roads align to the terrain.
```

**P3-B: Water and look pass**

```text
TASK P3-B: Stylised water and region look pass.
Water: Compatibility-safe shader (flat colours, depth-texture shallow/deep blend, shoreline foam, gentle vertex waves, fog-compatible), plus river and lake meshes.
Look pass: foliage density per zone, colour grade, fog and sky preset for the region, shadow distance tuning, consistency with the style bible.
Acceptance: side by side with the style-bible mood; budgets respected.
```

**P3-C: HUD, menus, music layers**

```text
TASK P3-C: HUD, music/ambience layers and a render-scale option.
HUD: speedometer (km/h), optional gear/RPM, compass strip, mini-map or map, interaction prompts, toasts; scales with resolution; follows the style-bible theme; accessible contrast.
Audio: music manager with layers driven by area, time and speed (stems, with a Web-safe fallback); ambience beds per zone.
Settings: a simple render-scale option so the build can be tested on the weaker Mac.
Acceptance: HUD readable at 720p and 1080p; music transitions without gaps.
```

**P3-D: Performance pass and interactive details**

```text
TASK P3-D: Performance pass and interactive details.
Profile (Godot profiler, monitors, debug overlay) on each Mac and on Web; apply MultiMesh, visibility ranges, mesh LOD, shadow distance tuning, texture and audio compression, material and particle warm-up at load, background loading for adjacent chunks.
Interactive details: grass bending near vehicle and character (shader uniform), splash and dust particles, flag/cloth sway shader.
Deliver: before/after metrics table and change list.
Acceptance: budgets met; no regression in gate tests.
```

## 5. Phase 4 prompts

**P4-A: Car**

```text
TASK P4-A: Car on the shared VehicleBase.
Add a VehicleConfig for a small hatchback (fictional brand): 4 wheels, steering curve (or Ackermann), handbrake drift, automatic gearbox, weight transfer; model per style bible; seats, visual-only doors, horn and lights; camera settings; audio set.
Prove reuse: no bike-specific code in VehicleBase. Update the bot harness thresholds.
Acceptance: the car feels distinct from the bike; stable at 140 km/h; harness passes.
```

**P4-B: Bus and truck**

```text
TASK P4-B: Bus and truck variants.
Heavier mass and inertia, longer wheelbase, dual rear axles (truck), steering lock, air-brake feel, body roll, larger camera distance, engine and air audio, visual-only passengers and cargo. Provide a tuning table versus the car.
Acceptance: distinct handling; no tipping in normal turns; physics cost within budget with 3 vehicles active.
```

**P4-C: Trailer, garage, cosmetics**

```text
TASK P4-C: Trailer, garage, cosmetics.
Trailer: a second RigidBody3D linked at a hitch via a hinge or 6-DOF joint (Jolt does not support some joint softness properties, so use simple limits); anti-jackknife damping; reversing stability; fallback of a kinematic follower trailer; attach/detach interaction.
Garage: spawn and swap vehicles, mount/dismount for all, palette-swap cosmetics via material overrides, saved selection.
Acceptance: the trailer is stable at speed and in reverse with no jitter; swapping preserves state.
```

## 6. Phase 5 prompts

**P5-A: Biomes and surfaces**

```text
TASK P5-A: Biome system and surfaces.
RegionConfig and BiomeConfig resources: sky, fog and ambient presets, foliage sets, ground textures, weather table, music and ambience set. Build 3 more regions (desert, snow, coast or forest) from shared kits with distinct palettes inside the style bible.
SurfaceType resource (grip, rolling resistance, particles, tyre and footstep sounds) mapped from Terrain3D texture ids or physics materials; vehicles query the surface per wheel.
Acceptance: surfaces change handling noticeably (ice versus tarmac); biomes are distinguishable at a glance.
```

**P5-B: Weather**

```text
TASK P5-B: Weather system (Compatibility-safe).
Presets: clear, overcast, rain, storm, snow, fog, windy; blended over time; drives sky, fog, ambient and sun; budgeted camera-following particle emitters; wet-road look via a shader uniform; wind strength for foliage; audio beds; grip modifiers. No volumetric fog or screen-space effects.
Acceptance: smooth transitions; particle cost within budget; weather affects grip and sound.
```

**P5-C: Streaming and origin shifting**

```text
TASK P5-C: Region streaming and origin shifting.
WorldStreamer autoload: load and unload regions by distance with background loading; seamless road boundaries; origin shift when the player is more than 2 km from the origin (move all world roots and physics bodies in one frame, keep velocities, call reset_physics_interpolation on moved nodes, handle particles and audio listeners); positions saved in global coordinates. First run a spike to verify Terrain3D behaviour under origin shifting. Web fallback: a single region.
Acceptance: cross region borders at 150 km/h with no hitch, jitter or physics glitch; memory growth under 5% over 30 minutes.
```

## 7. Phase 6 prompts

**P6-A: Discovery, journal, map, photo mode**

```text
TASK P6-A: Reasons to travel.
Data-driven Discoverable resources (landmarks, vistas, collectibles), discovery triggers, journal UI, map reveal, photo mode (free camera, FOV, palette-based filters, hide HUD, save PNG; on Web download through the browser).
Acceptance: discoveries persist in saves; photo mode works on a gamepad; no performance cliff.
```

**P6-B: Radio, events, jobs, unlocks**

```text
TASK P6-B: Light gameplay layer.
In-vehicle radio (playlist, next/previous, volume, track credits); random events and travellers (data-driven spawn rules, short interactions); optional jobs (delivery, tow, bus route) with soft rewards; unlocks (vehicles, paint, accessories) via simple progression. No fail states and no punishing timers.
Acceptance: a 30-minute session contains varied, skippable activities.
```

**P6-C: Traffic and seeded road trip (optional)**

```text
TASK P6-C (optional): Ambient traffic and seeded road-trip mode.
Traffic: AI vehicles follow Road Generator lane paths with simple following and avoidance, using the shared VehicleBase near the player and cheap kinematic proxies when far.
Road-trip mode: a seeded sequence of modular road and terrain chunks stitched at gates with biome transitions and landmarks; deterministic by seed; performance-budgeted.
Acceptance: the same seed gives the same route; a 60-minute session is stable.
```

## 8. Phase 7 prompts

**P7-A: Settings, accessibility, robustness**

```text
TASK P7-A: Final settings and robustness.
Graphics presets (Low/Medium/High via render scale, shadow distance, foliage density, MSAA); key rebinding and gamepad mapping UI; accessibility (camera shake, motion intensity, FOV, subtitles, colour-safe HUD, hold/toggle options); localisation hooks (TranslationServer) and fonts that cover the planned scripts; save versioning with migrations; crash and error logging to user://logs; telemetry off by default.
Acceptance: settings persist; invalid configs recover; logs rotate.
```

**P7-B: Optimisation**

```text
TASK P7-B: Final optimisation against docs/BUDGETS.md.
Profile CPU, GPU and memory on each Mac. Reduce draw calls (MultiMesh, palette materials), mesh LOD, visibility ranges, shadow cascades, physics tick and vehicle-count limits, texture (VRAM) and audio (Ogg) compression, startup time. Web: trim the build (custom export template optional) and test in Chrome and Firefox.
Deliver: a before/after metrics table and the top 10 remaining hotspots.
```

**P7-C: Packaging and release**

```text
TASK P7-C: Packaging and release checklist.
macOS: Universal 2 .app, ZIP or DMG (DMG only from macOS), icon, bundle id, ad-hoc signing and the Gatekeeper workaround for testers, or real signing and notarisation (needs a paid Apple Developer ID; CI uses the GODOT_MACOS_* variables with secrets). Windows: exe + pck, optional installer (Inno Setup or NSIS), SmartScreen note. Linux: tar.gz or AppImage. Web: index.html bundle and hosting (itch.io or GitHub Pages) with headers and PWA notes.
Also: version numbering, changelog, licence audit against CREDITS.md, name/trademark re-check, store-page copy, screenshot and trailer shot list, a clean-machine install test script.
Acceptance: every checklist item passes; installers tested on clean machines.
```

## 9. Cross-cutting prompts

**X-1: Blender asset**

```text
TASK X-1: Model a {{asset}} in Blender for the style bible.
Spec: class {{prop|vehicle|character|building}}, triangle budget {{n}}, palette colours {{list}}, scale {{m}}, origin {{base-centre|ground-between-axles|feet}}, parts {{list incl. separate wheels, handlebar, etc.}}. Fictional brands only.
Steps: blockout, low-poly, flat-colour materials from the palette (vertex colours or a 256x256 palette texture), smoothed outline normals baked to vertex colour (if using the hull outline), apply transforms, lowercase snake_case names with collision hints, export .glb (+Y up).
Give: a Blender-Python script for repetitive steps, the naming list, Godot import settings, and a QA checklist.
```

**X-2: Restyle a CC0 asset**

```text
TASK X-2: Restyle a CC0 asset ({{name, URL, licence}}) to the style bible.
Steps: licence check and CREDITS.md row; simplify to budget; replace textures with palette colours; fix normals; unify scale and origin; rename to lowercase snake_case; test with toon and outline materials; export .glb; list what changed.
```

**X-3: Sound design**

```text
TASK X-3: Sound set for {{vehicle|biome}}.
Provide: required samples (name, duration, loop?, pitch range); recording or synthesis options with free tools (Audacity, LMMS, sfxr-style); a seamless-loop method; normalisation levels; Ogg export settings; Godot setup (AudioStreamPlayer3D and AudioSet); an RPM layering table (RPM to loop to pitch_scale range); licence sources (CC0 preferred).
```

**X-4: Music brief**

```text
TASK X-4: Music plan for {{region}}.
Mood from the style bible (calm, warm, curious); 3 stem layers (base, rhythm, melody); key and tempo; loop lengths; transitions by time of day and speed; an LMMS workflow or a commissioning brief; licence and credit handling; Ogg export.
```

**X-5: Diagnose a problem**

```text
TASK X-5: Diagnose a {{shader|physics|performance}} problem.
Symptom: {{...}}. Steps to reproduce: {{...}}. Expected versus actual: {{...}}. Platform: {{macOS|Web}}. Renderer: Compatibility. Code or shader: {{paste}}. Console output: {{paste}}. Screenshots or telemetry: {{attach}}.
Return: ranked hypotheses, quick experiments to separate causes, the minimal fix, a regression test, and whether the issue is specific to Compatibility or Web.
```

**X-6: Code review and tests**

```text
TASK X-6: Review {{files}} against the MCB conventions.
Check: typed GDScript, node paths, allocations in hot paths, process versus physics misuse, Web safety, naming, signals, resource use, error handling at boundaries only.
Output: prioritised findings with fixes, then GUT or gdUnit4 tests for pure logic only.
```

**X-7: Gate review and licence audit**

```text
TASK X-7: Gate review for Phase {{n}}.
Inputs: gate criteria, test results, budget measurements, playtest notes, open issues.
Produce: pass/fail per criterion, regressions, the top 5 fixes before the next phase, decisions to log (D-xx), scope to cut, and a tag and changelog entry. Also audit CREDITS.md against project assets for missing, NC or unknown licences, and check that no real brands, logos or plates appear.
```

**X-8: Weekly planning**

```text
TASK X-8: Plan the next work block for Phase {{n}}.
Inputs: roadmap work packages, my available hours {{h}}, blockers.
Pick the smallest set of tasks that moves the gate forward, order them by risk, give a done-test for each, and list what to defer.
```

**X-9: Moodboard prompts**

```text
TASK X-9: Concept and moodboard prompts (planning only; verify the image tool's licence before using any output in the game).
Write 6 image-generation prompts in the style bible: {{motorbike side view, rider character turnaround, desert vista, snowy pass, coastal road, village street}}. Each prompt: subject, camera, palette colour names, lighting, plus "flat-colour low-poly, faceted shading, minimal detail, thin dark purple outline, painterly gradient sky, no text". Add a negative prompt for each.
```
