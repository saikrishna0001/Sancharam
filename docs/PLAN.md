# Sancharam: Master Game Development Plan (v1.1)

Status: v1.0 decisions locked 2026-12-25. v1.1 (same day) adds decisions D-12 to D-14, file-naming and layout rules, macOS export specifics, CI cost control and hardware baselines.
Facts were checked against the Godot 4.8 docs and addon READMEs (sources in section 13). Items marked "proposed" are engineering judgement, not documented facts.

Companion files in this folder:

- `PROMPTS.md`: Master Context Block, MCB-lite and the full prompt library.
- `PRACTICES.md`: game-development and AI-usage best practices, plus the new-Mac addendum.

## 0. How to use

1. Paste the Master Context Block (`PROMPTS.md` section 0) first in any AI chat or tool, or keep MCB-lite in the repo's always-on instructions file. Then run one task prompt. Fill the `{{placeholders}}`.
2. Work one phase at a time. A phase ends only when its gate (section 7) passes.
3. Keep section 2 (decisions) and the Master Context Block in sync. Log every change in `docs/DECISIONS.md` once the repo exists.
4. Definition of done for any task: typed GDScript, no console errors or warnings, runs on macOS (and Web when in scope), budgets met (section 8), `CREDITS.md` and the decision log updated.

## 1. Vision, pillars, non-goals

**Vision:** a relaxed, stylised open-world travel game. Walk or ride (motorbike first, later car, bus, truck, trailer) through varied climates and landscapes. The joy is the journey. Installable and playable endlessly.

**Pillars**

1. Vehicles feel great: arcade-sim, believable, tunable, forgiving.
2. Every view is screenshot-worthy: one consistent flat low-poly + toon look.
3. Calm exploration: no fail states, optional goals.
4. Small, fast, installable.
5. Consistency over quantity: kits, one palette, one shader language.

**Non-goals (v1):** multiplayer, mobile, mod tools, photorealism, simulation-grade physics, story-heavy design, custom C++/Rust extensions, double-precision engine builds.

## 2. Locked decisions

| ID   | Decision                                                                                                                                                                                                                                                                                             | Why / revisit when                                                               |
| ---- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------- |
| D-01 | Godot 4.8 stable, GDScript only. Pin the version and upgrade only between phases.                                                                                                                                                                                                                    | Free and MIT; exports to desktop and Web; C# cannot export to Web.               |
| D-02 | Art direction B: flat-colour low-poly, faceted normals, 3-band toon, cool tinted ambient, optional thin ink outline, gradient sky + depth fog.                                                                                                                                                       | Cheapest to author and web-friendly. Revisit at the Phase 0 gate.                |
| D-03 | Hero vehicle: motorbike first, then car. If the bike can't be stabilised, build the car first on the shared base.                                                                                                                                                                                    | The bike is the signature vehicle; the vehicle base is shared either way.        |
| D-04 | macOS desktop is primary (dev machines are Macs). A small Web demo if the Phase 0 spike passes. Windows/Linux are exported by CI and untested until real hardware or a VM is available.                                                                                                              | Dev machines are Macs.                                                           |
| D-05 | Compatibility renderer on all platforms.                                                                                                                                                                                                                                                             | Web supports only it, and one renderer keeps one look. Revisit after the spikes. |
| D-06 | Jolt physics + custom raycast-wheel controller on `RigidBody3D` with `VehicleConfig` resources. No `VehicleBody3D`.                                                                                                                                                                            | Godot docs: it has known issues and isn't for realistic physics.                 |
| D-07 | Addons (all MIT): Terrain3D, Road Generator, Sky3D, ProtonScatter. Pinned and committed (see D-14). No custom GDExtensions unless profiling proves the need.                                                                                                                                         | Packaging pain on Web and macOS.                                                 |
| D-08 | World = streamed regions. First region about 2x2 km; each region stays within about 8x8 km of the origin; more via streaming and origin shifting.                                                                                                                                                    | Single-precision limits.                                                         |
| D-09 | Single-player until after 1.0.                                                                                                                                                                                                                                                                       | Scope.                                                                           |
| D-10 | Licences: prefer CC0/MIT, never non-commercial; every asset logged in `CREDITS.md`.                                                                                                                                                                                                                | Legal hygiene.                                                                   |
| D-11 | Process: gated phases; CI runs all exports on version tags and pull requests and only a quick import/smoke check on pushes; tag at each gate.                                                                                                                                                        | Safe iteration and CI cost control.                                              |
| D-12 | Working title "Sancharam". Before building an audience, check availability (itch.io, Steam, app stores, domains, trademark databases). Decide the code licence (closed or open source) and free versus paid. Keep the repo private until the licence audit (prompt X-7) passes.                      | Branding and legal.                                                              |
| D-13 | Fictional brands only: no real vehicle makes, models, logos, licence plates, radio brands or music.                                                                                                                                                                                                  | Trademark and copyright hygiene.                                                 |
| D-14 | Version pins: record the exact Godot patch version and addon commits in `docs/DECISIONS.md`; use the same on every machine and in CI. Re-check Terrain3D (v1.1.0) against 4.8 in spike S1. Sky3D v2.1 predates 4.8 and its `main` branch has a 4.8 initialization fix, so pin a commit after it. | Avoids addon and engine mismatch.                                                |

## 3. Verified constraints and consequences

| Area                   | Fact (Godot 4.8 docs / READMEs)                                                                                                                                                                                                                                                                                                                                                                                         | Consequence                                                                                          |
| ---------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| Web renderer           | Web supports only the Compatibility renderer (WebGL2).                                                                                                                                                                                                                                                                                                                                                                  | Design visuals for it from day one.                                                                  |
| Web language           | C# projects cannot export to Web.                                                                                                                                                                                                                                                                                                                                                                                       | GDScript only.                                                                                       |
| Web threads            | Single-thread export is the default since 4.3 and needs no special headers. Threads and GDExtensions need cross-origin isolation headers (the PWA option can supply them; a secure context is required).                                                                                                                                                                                                                | Keep the Web build single-thread. Terrain3D is a GDExtension, so Web needs extra setup.              |
| Web audio              | Default sample playback: no AudioEffects, no reverb or doppler, no procedural audio, and positional audio may misbehave.                                                                                                                                                                                                                                                                                                | Engine sounds are pitch-scaled samples. Avoid `AudioStreamGenerator`. Test early.                  |
| Web UX                 | Fullscreen and mouse capture need a user input event. Gamepads appear after a button press. Background tabs pause. `user://` needs IndexedDB/cookies. Safari has WebGL2 issues.                                                                                                                                                                                                                                       | Add UX workarounds. Test Chromium and Firefox.                                                       |
| Hosting                | GitHub Pages gzips on the fly; itch.io doesn't.                                                                                                                                                                                                                                                                                                                                                                         | Affects Web download size.                                                                           |
| Networking             | On Web: HTTP, WebSocket client and WebRTC only (no ENet/UDP).                                                                                                                                                                                                                                                                                                                                                           | Multiplayer later.                                                                                   |
| Compatibility renderer | Has depth and screen textures, fog, glow and MSAA 3D. Lacks the normal/roughness buffer, volumetric fog, SSR/SSIL, TAA/FXAA/SMAA, DoF blur, CompositorEffects and debanding. Max 8 omni/spot lights per mesh by default.                                                                                                                                                                                                | Outlines via inverted hull or depth-edge post-process. Antialiasing via MSAA. Few dynamic lights.    |
| Instancing             | Automatic instancing is Forward+ only (not Compatibility).                                                                                                                                                                                                                                                                                                                                                              | Use `MultiMesh` for repeated props and grass.                                                      |
| Physics                | Jolt is the default for new projects. Some joint softness properties are unsupported (e.g. hinge `bias`, `softness`, `relaxation`).                                                                                                                                                                                                                                                                               | Trailer hitch: simple hinge with custom limits, plus a fallback.                                     |
| Vehicles               | `VehicleBody3D` "has known issues and isn't designed to provide realistic 3D vehicle physics".                                                                                                                                                                                                                                                                                                                        | Write a custom controller.                                                                           |
| Physics interpolation  | Enable Project Settings > Physics > Common > Physics Interpolation; move things in `_physics_process`; call `reset_physics_interpolation()` after first positioning or teleporting.                                                                                                                                                                                                                                 | Applies to spawning and origin shifts.                                                               |
| World scale            | Single precision is fine for open worlds within about 8192x8192 m centred on the origin. Double precision needs a custom engine build and rebuilt extensions.                                                                                                                                                                                                                                                           | Regions plus origin shifting.                                                                        |
| Terrain3D              | MIT. Clipmap terrain; regions of 64-2048 m (default 256); up to 32x32 regions (65.5 km); up to 32 textures; foliage instancer with LOD. Compatibility fully supported (Terrain3D 1.0+, Godot 4.4+). Windows/Linux fully supported. macOS works but Gatekeeper may quarantine binaries (`xattr -dr com.apple.quarantine` fix). Web is "very experimental". `bake_mesh()` can bake the terrain to a static mesh.      | Web fallback: baked-mesh demo region. Confirm Godot 4.8 support in the release notes before pinning. |
| Road Generator         | MIT, Godot 4.4+, "not feature complete". Terrain3D flattening, lane and AI paths.                                                                                                                                                                                                                                                                                                                                       | Fine for the roads; verify per phase.                                                                |
| Sky3D                  | MIT, Godot 4.3+, supports Compatibility. v2.1 predates 4.8 and `main` has a 4.8 init fix. Credit the star-map author.                                                                                                                                                                                                                                                                                                 | Pin a commit that includes the fix.                                                                  |
| macOS export           | Exports are a Universal 2 `.app` (Intel and Apple Silicon); ZIP from any host, DMG only when exporting from macOS. Bundle ID: letters, digits, hyphens and periods only. Without a Developer ID: Codesign = Built-in (ad-hoc only), Notarization = Disabled. The Disable Library Validation entitlement is for GDExtensions and ad-hoc signing. Unsigned apps downloaded from the internet are blocked by Gatekeeper. | Set these in the preset. Sharing needs a workaround or a paid Developer ID.                          |
| System requirements    | Editor: macOS 13 (Apple Silicon), macOS 11 (Intel, Compatibility) or macOS 12 (Intel, Forward+/Mobile). Compatibility needs OpenGL 3.3. RAM 4 GB minimum, 8 GB recommended. Export templates take up to 1.5 GB installed.                                                                                                                                                                                               | Check each Mac.                                                                                      |
| Case sensitivity       | macOS and Windows are case-insensitive by default; Linux and Godot's PCK are case-sensitive.                                                                                                                                                                                                                                                                                                                            | Lowercase snake_case for every file Godot loads.                                                     |
| Version control        | `.godot/` and `*.translation` are ignored. In Godot 4.1+ `export_presets.cfg` holds no credentials. Git LFS must be set up before the first commit of binaries.                                                                                                                                                                                                                                                   | See section 6.6.                                                                                     |
| Dev machine            | Windows/Linux/Web builds can be exported from a Mac.                                                                                                                                                                                                                                                                                                                                                                    | Still test on real hardware and several browsers.                                                    |

## 4. Toolchain

| Layer             | Tool                                                                                                 | Notes                                                                   |
| ----------------- | ---------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------- |
| Engine            | Godot 4.8 (https://godotengine.org/download)                                                         | MIT; editor about 65 MB. Export templates must match the exact version. |
| Code editor       | VS Code + Godot Tools (`geequlim.godot-tools`, https://github.com/godotengine/godot-vscode-plugin) | GDScript language server, F5 debugger, scene preview.                   |
| 3D                | Blender, exported as `.glb`                                                                        | Modelling, rigging, animation.                                          |
| 2D / UI           | Krita, GIMP, Inkscape                                                                                | Palette textures, icons, UI.                                            |
| Audio             | Audacity, LMMS, Ardour, sfxr-style generators                                                        | Edit effects, compose music.                                            |
| Terrain           | Terrain3D (https://github.com/TokisanGames/Terrain3D)                                                | MIT; v1.1.0 at time of writing.                                         |
| Roads             | Road Generator (https://github.com/TheDuckCow/godot-road-generator)                                  | MIT; 0.9.5.                                                             |
| Sky / time of day | Sky3D (https://github.com/TokisanGames/Sky3D)                                                        | MIT.                                                                    |
| Prop scattering   | ProtonScatter (https://github.com/HungryProton/scatter)                                              | MIT.                                                                    |
| Vehicle reference | Kenney Starter Kit Racing (https://github.com/KenneyNL/Starter-Kit-Racing), Godot's Truck Town demo  | MIT code, CC0 assets; includes a car and motorcycles.                   |
| Version control   | Git + GitHub + Git LFS                                                                               | LFS free quota is small.                                                |
| CI                | GitHub Actions + godot-ci (https://github.com/abarichello/godot-ci)                                  | MIT; has 4.8.                                                           |
| Tests             | GUT or gdUnit4; GDScript Toolkit (optional)                                                          | Logic only.                                                             |
| Hosting           | itch.io, GitHub Pages                                                                                | Free.                                                                   |

macOS setup (full runbook in `PRACTICES.md` part 3): install Godot 4.8 (official site or Homebrew cask `godot`, confirm 4.8.x) and the matching export templates; set `godotTools.editorPath.godot4` to the executable inside `Godot.app`; run `git lfs install` once; Python 3 is optional (Godot's `serve.py` for local Web tests).

## 5. Style bible (proposed defaults; lock at the Phase 0 gate)

### 5.1 Look rules

- **Shapes:** chunky, simplified, slightly exaggerated proportions, rounded silhouettes, minimal detail. Mountains are large faceted shapes in layered silhouettes with atmospheric fog.
- **Surfaces:** flat colour only, or a palette texture of at most 256x256. No PBR maps.
- **Shading:** faceted normals, 3 bands (shadow, mid, lit) with soft edges, no specular. Shadows are tinted cool lilac/blue through the ambient colour, not grey.
- **Outline (optional):** thin, ink purple, constant screen-space width. On props, vehicles and characters, not terrain or grass. Method: inverted hull with smoothed normals. Alternative to evaluate: depth-edge post-process.
- **Sky and fog:** gradient sky with a sun disc and flat-shape clouds. Depth fog tinted to the horizon colour. Each biome has a sky/fog/ambient preset.
- **Motion:** gentle wind sway, flat-colour particles (dust, splash), no motion blur, mild speed FOV.
- **UI:** rounded, chunky, high contrast, OFL fonts, minimal HUD.
- **Audio mood:** warm, soft, calm. Layered engine sounds, an ambience bed per biome.

### 5.2 Palette (proposed)

- **Plants:** grass light `#8DBE4F`, grass mid `#5F9F3F`, grass dark `#3F7A3C`, pine `#2F7A5A`, round foliage `#69B04F`, autumn accent `#E0903A`, trunk `#8A5A3C`.
- **Earth and rock:** dirt `#C98F5B`, sand `#E6C07B`, rock light `#A8A097`, rock dark `#6E6A78`, snow `#F2F6FA`.
- **Water and sky:** shallow `#49B7C9`, deep `#2B6F9E`, zenith `#4C9BE0`, horizon `#CBEAF2`, sun `#FFE9A8`.
- **Buildings and vehicles:** wall cream `#F2E4C4`, roof terracotta `#D2663F`, paint red `#D64541`, teal `#2BB3A3`, yellow `#F2B632`, rubber `#34303D`, metal `#B8BCC8`.
- **Characters and ink:** skin `#E0A47C`, `#B97A57`, `#7A4B35`; ink outline `#2B2438`; ambient shadow tint `#8E9CD0`.

### 5.3 Style knobs (global shader uniforms; proposed defaults)

| Uniform            | Type  | Default     | Purpose                                  |
| ------------------ | ----- | ----------- | ---------------------------------------- |
| `outline_width`  | float | 2.0         | Pixels at 1080p. 0 disables the outline. |
| `outline_color`  | color | `#2B2438` | Ink colour.                              |
| `toon_band_1`    | float | 0.35        | Shadow to mid threshold (half-lambert).  |
| `toon_band_2`    | float | 0.70        | Mid to lit threshold.                    |
| `toon_mid_level` | float | 0.45        | Light level of the mid band.             |
| `toon_softness`  | float | 0.02        | Band edge softness.                      |

**Environment defaults:**

- ambient colour `#8E9CD0` at energy about 0.6
- linear tonemap
- exponential fog density about 0.004, tinted to the horizon colour
- MSAA 3D at 4x
- warm sun `#FFF1D6` with directional shadows, max distance about 100 m

### 5.4 Asset budgets (triangles, proposed)

| Asset       | Budget     |
| ----------- | ---------- |
| Character   | up to 3k   |
| Motorbike   | up to 6k   |
| Car         | up to 8k   |
| Bus / truck | up to 12k  |
| Trailer     | up to 6k   |
| Building    | up to 1.5k |
| Tree        | up to 300  |
| Rock        | up to 100  |
| Bush        | up to 80   |
| Prop        | up to 300  |
| Grass blade | 1          |

Trees get LODs or impostors for distance.

### 5.5 Technical conventions

- 1 unit = 1 m; +Y up; models face -Z in Godot.
- Origins: props at base centre; vehicles at ground level between the axles (centre of mass set explicitly in config); characters at the feet.
- Transforms applied (scale 1). Names in lowercase snake_case. Materials come from the palette, with no embedded textures. Export `.glb`.
- Parts that move (wheels, handlebar, doors) are separate child nodes. Collision shapes are separate and simple (see Godot's import-hint name suffixes in the docs).

## 6. Architecture and conventions

### 6.1 Repo layout

Assets live next to the scene that uses them (Godot docs). Only shared things go in `shared/`. Third-party code goes in `addons/`.

```text
sancharam/
  project.godot  export_presets.cfg  icon.svg
  README.md  ROADMAP.md  CREDITS.md
  docs/        PLAN.md  PROMPTS.md  PRACTICES.md  STYLE_BIBLE.md  DECISIONS.md  BUDGETS.md
  addons/      terrain_3d  road-generator  sky_3d  proton_scatter   (pinned, committed)
  shared/      shaders/  materials/  fonts/  audio/  ui/            (used by many scenes)
  core/        debug_overlay  game_settings  save_system  audio_manager  world_streamer
  player/      scene, script, model, animations, sounds together
  vehicles/    vehicle_base  wheel  vehicle_config  bike/  car/  bus/  truck/  trailer/
               (each folder holds its scene, script, .glb, materials, sounds)
  world/       regions/  roads/  biomes/  weather/  surfaces/  kits/
  gameplay/    ui/  scenes/{look_dev,test_arena,main}
  tests/       tools/
  source_art/  .blend/.kra via LFS; empty .gdignore
  reference/   private reference images; git-ignored; empty .gdignore
  build/       git-ignored exports; empty .gdignore kept
  .github/     workflows/build.yml  instructions/  prompts/  copilot-instructions.md
  .vscode/     settings.json  launch.json  extensions.json
```

### 6.2 Code conventions

- Typed GDScript. Files, folders and variables in lowercase `snake_case`. Classes and nodes in `PascalCase`. Constants in `UPPER_SNAKE`. Signals named in the past tense.
- `@export` for tunables. `Resource` subclasses for data. Signals up, calls down. Composition over inheritance.
- No long node-path chains: use unique names (`%Name`) or exported paths.
- Physics in `_physics_process`. No per-frame allocations in hot paths. No `await` in physics code.
- Web-safe: no threads, no procedural audio, no dependence on AudioEffects.
- Autoloads, kept few: `DebugOverlay`, `GameSettings`, `SaveSystem`, `AudioManager`, and later `WorldStreamer`.

### 6.3 Data resources

`VehicleConfig`, `SurfaceType`, `RegionConfig`, `BiomeConfig`, `WeatherPreset`, `AudioSet`, `Discoverable`.

### 6.4 Vehicle architecture

- **`VehicleBase` (`RigidBody3D`)** owns a `VehicleConfig`, its `Wheel` nodes, and a `VehicleInput` provider (player, AI, bot, replay).
- **`VehicleConfig`** holds mass, centre of mass, wheel layout, suspension, grip curves, torque curve, gear ratios, brake force, steer-versus-speed curve, anti-roll, downforce and bike-lean parameters.
- **Motorbike:** two wheels, auto-balance, visual lean separate from physical lean, tip-over assist (gentle recovery, no fail state).
- **Rider:** seat anchors, IK targets for hands and feet, a mount/dismount state machine.
- **Trailer:** a second body linked by a hinge or 6-DOF joint, plus a kinematic-follower fallback.
- **Camera:** spring-arm chase rig with speed FOV, kept as a sibling of the vehicle body, not a child.
- **Surfaces:** `SurfaceType` gives per-wheel grip, particles and sound.

**Physics cheat-sheet**

- Suspension: compression $x = L_{rest} - d_{hit}$, force along the wheel's up axis $F_s = \max(0,\; kx + c\dot{x})$, applied at the contact point.
- Friction limit: $\sqrt{F_x^2 + F_y^2} \le \mu N$, with $N$ from suspension load and $\mu$ from the surface.
- Lateral force: $F_y = -\mu N\, f(\alpha)$, with $f$ a `Curve` over slip angle $\alpha$.
- Drive force: $F_x = \dfrac{T(\mathrm{rpm})\, g_i\, g_f\, \eta}{r_w}$ across the driven wheels.
- Bike lean in a steady turn: $\theta = \arctan\!\left(\dfrac{v^2}{gR}\right)$, with balance torque $\tau = -K_p(\phi-\theta) - K_d\,\omega_\phi$, where $\phi$ is the roll angle.
- Automatic gearbox: shift up and down at RPM thresholds with hysteresis.

### 6.5 World architecture

- Each region is a scene (terrain data, roads, props, ambience) with a `RegionConfig`.
- `WorldStreamer` loads neighbours in the background and unloads distant ones. Roads meet at shared boundary markers.
- Origin shifting: when the player is more than about 2 km from the origin, move all world roots and physics bodies in one frame, preserving velocities. Save positions in global coordinates.
- Validate Terrain3D with origin shifting in a spike before relying on it.

### 6.6 Working agreements

- A branch per work package, `wp/<id>-<slug>`, with Conventional Commits. CI must be green before merging.
- Commit `.uid` and `.import` files. Ignore `.godot/` and `build/`. Set up Git LFS before the first binary commit.
- Tag `v0.<phase>` at each gate and `v1.0` at release.
- CI: full 4-platform exports on version tags and pull requests; only an import/smoke check on normal pushes. Private repos have limited free Actions minutes and LFS bandwidth (check your plan), and the godot-ci template checks out with `lfs: true` in every job. Keep LFS-tracked files few.
- Issue labels: `feel`, `perf`, `art`, `audio`, `bug`, `design`, `infra`. One milestone per phase.
- Update addons only between phases.

## 7. Roadmap (each phase ends at a gate, not a date)

### Phase 0: Foundation, look-dev, spikes

**Prompts:** P0-0, P0-A to P0-F

- WP0.0 AI context files: always-on rules, scoped instructions, Phase 0 prompt files.
- WP0.1 Install Godot 4.8, VS Code + Godot Tools, Git + LFS (runbook in `PRACTICES.md`).
- WP0.2 Repo skeleton and project settings (Compatibility, Jolt, MSAA 4x, shader globals, debug overlay autoload).
- WP0.3 Style bible, palette, budgets, and a hardware baseline for each Mac.
- WP0.4 Shader kit: toon, outline, sky gradient, grass.
- WP0.5 Look-dev scene: faceted ground, trees, rocks, grass, placeholder bike and character, sky and fog, orbit camera, screenshot flag.
- WP0.6 Export presets (Web, macOS, Windows, Linux) and CI.
- WP0.7 Spikes:
  - S1 Web viability: Terrain3D plus a `RigidBody3D` in a Web export, and addon compatibility with 4.8.
  - S2 Kenney kit feel.
  - S3 Outline comparison: inverted hull versus depth-edge.
- WP0.8 Record version pins (Godot patch version, addon commits) in `docs/DECISIONS.md`.

**Gate (all must pass)**

1. The look-dev scene matches your reference mood, with your sign-off.
2. The same scene runs from the editor, a macOS export and a Web export.
3. The Web strategy is decided and logged: full world, small demo region, or none.
4. Budgets and hardware baselines are written down.
5. Version pins are recorded.
6. CI is green.

**Not yet:** terrain painting, vehicles beyond placeholders, gameplay.

### Phase 1: Walk a small world

**Prompts:** P1-A to P1-D (+ X-1/X-2 for the character asset)

- WP1.1 Third-person controller, camera, animation state machine.
- WP1.2 Terrain3D map of 0.5-1 km with 3-5 flat-colour ground textures and collision.
- WP1.3 Grass, trees and rocks (instancer or ProtonScatter) with wind sway and LOD.
- WP1.4 Day/night with 4 presets (dawn, noon, golden hour, night) and fog presets.
- WP1.5 Audio buses, footsteps by surface, ambience, music manager.
- WP1.6 Pause and settings menus; save/load of position and time of day.
- WP1.7 Character asset: restyle a CC0 character, or model one in Blender.

**Gate:** a 10-minute walk feels pleasant; budgets are met; the look matches the bible; no console errors; save/load round-trips.
**Not yet:** vehicles, roads, weather.

### Phase 2: Vehicle Lab (make or break)

**Prompts:** P2-A to P2-E (+ X-1 for the bike model, X-3 for sound)

- WP2.1 Test arena (slopes, bumps, washboard, ramps, banked turn, slalom, grip zones) and a bot-drive harness with telemetry.
- WP2.2 `VehicleBase`, `Wheel`, `VehicleConfig`.
- WP2.3 Motorbike balance, lean, steering, wheelie/stoppie limits, tip-over assist.
- WP2.4 Rider IK and mount/dismount.
- WP2.5 Chase camera and input (keyboard and gamepad).
- WP2.6 Live tuning panel with `.tres` persistence.
- WP2.7 Engine/wind/tyre/impact audio and dust, skid and light effects.
- WP2.8 Final-ish motorbike model.

**Gate:**

1. 5 testers ride for 10 minutes without fighting the controls.
2. No physics explosions at speed or over bumps.
3. Keyboard and gamepad both work.
4. Tuned values are committed.
5. The bot harness passes.

**Fallback:** if the bike isn't stable after 5 structured tuning sessions, build the car first on the shared base.
**Not yet:** other vehicles, world content.

### Phase 3: Vertical slice, one region (about 2x2 km)

**Prompts:** P3-A to P3-D (+ X-1/X-2 for kit pieces, X-4 for music)

- WP3.1 Region blockout, sculpting, textures.
- WP3.2 Roads (Road Generator, flattening Terrain3D).
- WP3.3 Village from a modular kit (5-8 building variants plus props).
- WP3.4 Stylised water.
- WP3.5 Foliage and lighting pass.
- WP3.6 HUD, menus, music and ambience layers, and a simple render-scale option for low-end testing.
- WP3.7 Streaming, LOD, culling, performance pass.
- WP3.8 Interactive details: grass bending, splash, dust.
- WP3.9 First external playtest build.

**Gate:** "I'd ride here for 20 minutes for fun"; budgets are met; the playtest build is published.

### Phase 4: Vehicle roster

**Prompts:** P4-A to P4-C

- WP4.1 Car.
- WP4.2 Bus and truck.
- WP4.3 Trailer (hinge or 6-DOF, plus fallback).
- WP4.4 Garage and vehicle swap; palette-swap cosmetics.
- WP4.5 Optional realism toggles: manual gearbox, fuel, damage.

**Gate:** each vehicle feels distinct; the trailer is stable at speed and in reverse; physics time stays in budget with 3 vehicles active.

### Phase 5: Climates and world scale

**Prompts:** P5-A to P5-C

- WP5.1 `RegionConfig` and biome presets (desert, forest/mountain, snow, coast).
- WP5.2 Two to three more regions.
- WP5.3 Surface system.
- WP5.4 Weather (rain, snow, fog, wind, wet roads).
- WP5.5 Region streaming and origin shifting.
- WP5.6 Per-biome music and ambience.

**Gate:** cross regions with no hitch or jitter; memory is stable over 30 minutes; surfaces visibly change handling.

### Phase 6: "Play endlessly" layer

**Prompts:** P6-A to P6-C

- WP6.1 Landmarks, collectibles, journal, map reveal.
- WP6.2 Photo mode.
- WP6.3 Radio.
- WP6.4 Random events and travellers.
- WP6.5 Optional jobs (delivery, tow, bus route).
- WP6.6 Unlocks and cosmetics.
- WP6.7 Seeded variation.
- WP6.8 Optional: ambient traffic and a seeded endless road-trip mode.

**Gate:** new players keep playing for 30+ minutes unprompted (observed sessions).

### Phase 7: Polish and release

**Prompts:** P7-A to P7-C

- WP7.1 Graphics presets, key rebinding, gamepad, accessibility, localisation hooks.
- WP7.2 Optimisation.
- WP7.3 Save versioning and logging.
- WP7.4 Packaging.
- WP7.5 Store page.
- WP7.6 Clean-machine install test and licence audit.

**Gate:** clean installs pass on macOS (and Windows/Linux if hardware is available); the Web demo loads within budget; the licence audit is clean.

**After 1.0 (backlog):** multiplayer, mobile ports, mods, procedural worlds.

**Scope guard**

- No custom GDExtensions unless profiling proves the need.
- No multiplayer, procedural worlds or mobile before 1.0.
- No new feature before the previous gate's tests pass.

## 8. Test, performance and budgets

**Loop for every phase:** plan, build, self-test, playtest, measure, fix, gate review, tag.

**Proposed budgets** (measure in Phase 0 and adjust):

| Metric            | Desktop                                                                    | Web demo                                   |
| ----------------- | -------------------------------------------------------------------------- | ------------------------------------------ |
| Frame rate        | 60 FPS at 1080p on Apple Silicon (a mid Windows laptop: 30-60 when tested) | 30 FPS or better at 720p in Chrome/Firefox |
| Frame time        | up to 16.6 ms; physics up to 3 ms; scripts up to 4 ms                      | up to 33 ms                                |
| Draw calls        | up to 1,500                                                                | up to 600                                  |
| Visible triangles | up to 1.5 M                                                                | up to 400 k                                |
| VRAM              | up to 512 MB                                                               | up to 128 MB                               |
| Download          | installed size about 1 GB or less                                          | 60 MB or less compressed                   |
| Startup           | up to 10 s to menu                                                         | up to 20 s on broadband                    |
| Dynamic lights    | 1 sun + up to 4 local                                                      | 1 sun + up to 2 local                      |
| Memory growth     | under 5% over 30 minutes                                                   | under 5% over 30 minutes                   |

**Hardware baselines (proposed):** record each Mac's chip, RAM, macOS version and display in `docs/BUDGETS.md`. Treat the weaker Mac as the performance baseline and the stronger one as the dev machine. Profile plugged in, at a fixed window size and render scale. Godot's docs strongly recommend testing on low-end hardware and offering a graphics options menu.

**Test layers**

- **Unit tests** (GUT or gdUnit4) for pure logic only: serialisation, configs, curve lookups, region and origin-shift math.
- **Bot-drive harness:** scripted inputs with telemetry (speed, slip, suspension, roll and pitch) that fails on NaN, flips, speed over cap or jitter.
- **Screenshot capture** of the look-dev scene via a command-line flag, for visual regression.
- **CI:** exports on tags and pull requests; quick import/smoke check on pushes.
- **Profiling:** debug overlay (F3), Godot profiler and monitors.
- **Playtests:** 3-5 testers per milestone, 10-20 minute sessions, observe silently, then a short form. Log findings as labelled issues.

## 9. Release and deployment

| Stage               | Channel                                                                                    | Notes                                                                                                                                                                  |
| ------------------- | ------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Daily               | Godot editor; F5 in VS Code                                                                | Same renderer as shipping.                                                                                                                                             |
| Milestone playtests | Web build (single-thread) on itch.io or GitHub Pages; local test with Godot's `serve.py` | Small demo scope. Use the `web` feature tag to apply low-quality settings.                                                                                           |
| Alpha / beta        | macOS export plus CI artifacts for Windows and Linux; GitHub Releases or itch.io (butler)  | A macOS build you export locally runs on your Mac. Builds shared with others need signing and notarisation (paid Apple Developer ID), or users must bypass Gatekeeper. |
| 1.0                 | Installers plus a store page                                                               | macOS `.dmg`; Windows installer (Inno Setup/NSIS) with a SmartScreen note; Linux tar or AppImage; Steam optional.                                                    |

**Web demo scope:** a region of 1 km or less, motorbike only, no weather, reduced foliage. If Terrain3D can't run on Web, use a baked static mesh.

**Export notes**

- Preset names: "Web", "macOS", "Windows Desktop", "Linux", written to `build/<platform>/`.
- macOS: Universal 2 `.app`; ZIP from any host, DMG only from macOS. Bundle ID uses only letters, digits, hyphens and periods (for example `com.yourname.sancharam`). Without a Developer ID, set Codesign to "Built-in (ad-hoc only)" and Notarization to "Disabled", and enable the "Disable Library Validation" entitlement (GDExtensions such as Terrain3D, and ad-hoc signing). Real signing and notarisation need a paid Apple Developer ID; CI can use the `GODOT_MACOS_*` environment variables with secrets.
- Windows: `.exe` plus `.pck`. Set `application/modify_resources` off until rcedit (and Wine on macOS/Linux) is configured.
- CI template (godot-ci): `actions/checkout@v4` with `lfs: true`, a container image `barichello/godot-ci:4.8` (verify the tag on Docker Hub), a setup step that moves the export templates, `godot --headless --export-release "<preset>" <path>`, upload-artifact, and an optional GitHub Pages deploy of the Web build.

## 10. Assets and licences

**Process:** find, check the licence, record a row in `CREDITS.md` (asset, URL, author, licence, date, changes), restyle to the palette, import, commit.

| Need             | Sources (check every licence)                                                                                                       |
| ---------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| 3D models        | Kenney (CC0), Quaternius (CC0 packs), Poly Pizza, OpenGameArt, Sketchfab (downloadable CC0/CC-BY only)                              |
| Textures / skies | Poly Haven, ambientCG (CC0)                                                                                                         |
| Animation        | Quaternius animation packs; Mixamo (free under Adobe terms, not open source)                                                        |
| Sound effects    | Kenney audio (CC0), Freesound (per-file licence, avoid NC), Sonniss GDC bundles (read terms)                                        |
| Music            | FreePD (public domain), Incompetech (CC-BY, credit required), or compose in LMMS                                                    |
| Shaders          | godotshaders.com (licence per shader), Godot docs                                                                                   |
| Fonts            | Google Fonts (OFL); if you plan Telugu, Hindi or other scripts, pick fonts that cover them and test rendering (including Web) early |
| Learning         | Godot docs, GDQuest, Godot demo projects, Kenney starter kits                                                                       |

**Rules**

- Never extract assets from commercial games. Your reference screenshots are mood references only; keep them in the git-ignored `reference/` folder and never publish them.
- Never use non-commercial or unknown licences.
- Fictional brands only (D-13).
- Honour attribution terms (CC-BY, the Sky3D star map).
- Restyle checklist: simplify to budget, drop textures for palette colours, fix normals, unify scale and origin.

## 11. Risk register

| Risk                                                    | Mitigation                                                              | Trigger to act                 |
| ------------------------------------------------------- | ----------------------------------------------------------------------- | ------------------------------ |
| Vehicle feel never converges                            | Phase 2 lab, live tuning, bot harness, car-first fallback               | 5 failed tuning sessions       |
| Web build not viable                                    | S1 spike, baked-mesh demo, desktop-only fallback                        | Spike fails                    |
| Style drift                                             | Style bible, shared materials, screenshot regression                    | Two assets that look different |
| Scope creep                                             | Gates, "not yet" lists                                                  | Any new feature before a gate  |
| Licence problem                                         | `CREDITS.md`, audit at each gate                                      | Unknown or NC licence found    |
| Poor performance on low-end hardware                    | Budgets from Phase 0, Compatibility renderer, profiling at each gate    | Budget miss                    |
| Precision jitter far from origin                        | Region size cap, origin shifting spike                                  | Jitter beyond about 4 km       |
| Addon and engine version mismatch                       | Pin versions (D-14), check release notes, upgrade only between phases   | Addon errors after an upgrade  |
| Mac-only testing hides Windows bugs                     | Test Windows/Linux CI artifacts on real hardware or a VM before release | Before alpha                   |
| Web audio limits                                        | Sample-based engine sounds, early Web tests                             | Audio errors in the Web build  |
| File-name case bugs (works on Mac, breaks Linux CI/Web) | Lowercase snake_case everywhere; Linux CI exports                       | Missing-resource errors in CI  |
| CI minutes or LFS bandwidth exhausted                   | Full exports on tags and pull requests only; few LFS files              | Quota warnings                 |
| Name or trademark conflict                              | D-12 availability check before promotion                                | Conflict found                 |

## 12. Prompt library

See `PROMPTS.md` (Master Context Block, MCB-lite, templates and prompts P0-0 to X-9).

## 13. Sources (checked 2026-12-25)

- Godot Web export: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html
- Renderers comparison: https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- Jolt physics: https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html
- `VehicleBody3D`: https://docs.godotengine.org/en/stable/classes/class_vehiclebody3d.html
- Large world coordinates: https://docs.godotengine.org/en/stable/tutorials/physics/large_world_coordinates.html
- Physics interpolation: https://docs.godotengine.org/en/stable/tutorials/physics/interpolation/physics_interpolation_quick_start_guide.html
- Optimizing 3D performance: https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html
- System requirements: https://docs.godotengine.org/en/stable/about/system_requirements.html
- Exporting for macOS: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_macos.html
- Project organization: https://docs.godotengine.org/en/stable/tutorials/best_practices/project_organization.html
- Scene organization: https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html
- Version control systems: https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html
- Godot 4.8 release: https://github.com/godotengine/godot/releases/latest
- Terrain3D: https://github.com/TokisanGames/Terrain3D and https://terrain3d.readthedocs.io/en/stable/docs/platforms.html
- Road Generator: https://github.com/TheDuckCow/godot-road-generator
- Sky3D: https://github.com/TokisanGames/Sky3D
- ProtonScatter: https://github.com/HungryProton/scatter
- Kenney Starter Kit Racing: https://github.com/KenneyNL/Starter-Kit-Racing
- godot-ci: https://github.com/abarichello/godot-ci
- Godot Tools for VS Code: https://github.com/godotengine/godot-vscode-plugin
