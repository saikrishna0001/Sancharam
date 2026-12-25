User: I want to build a open world travelling game, there will be beautiful stylized environments and location with riding on bikes, cars, bus, trucks, trailers, etc. The style of the game dosent need to be realistic it should look like the pictures i have attached for refernece whole game objects things, grom even grass to mountains, bikes and person should be in the attached pictures style.
In this game the user can freely travel around the game with his bike or car or by even walk, travelling through different climates envronments, landscapes, etc. The idea behind this is to travel whever we can and get the experience of riding, driving.
The game dynamics, animations, physics, all should be like very interacive game play and most relistic mechanisms, for that may be we need to design each and every object in the game.
the sounds, music, character, bikes, cars we need to design and put in to that environment.

I dont want to build in one go, but step by step i want all the process and tools to build this game. Plan an reliable yet scalable game development plan for this. Use free tools, open source tolls, open source resources, any ready made assets that we can customize, etc.
Few tools i know like vs code, blender, github repositories for assets,physics, dynamics etc related to games. suggest like these and build using them. at every stage/phase we will be testing the build and improving step by step. make use of open soucre and free as tool, resouces, assets as much as possible.
Final product is like any one should be able to install it and play endlessly.
also let me know if any more suggestion and also corrections what all things can used.
Give a detailed plan how can we do this what are all the things required for this to be build from scratch. then we can decide how we can deploy this game like first in broswer playable game or local playable game for testing and improvements then .exe file or nay other way.
Make sure we are building step by step and make scope of corrections and improvements, dont over do things.

GitHub Copilot: I'll verify the key tool facts (engine version, web export limits, physics, terrain addon, asset licenses) so the plan is accurate.    









Fetched https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html

Fetched https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html

Fetched https://github.com/TokisanGames/Terrain3D

Fetched https://github.com/godotengine/godot/releases/latest









Fetched https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html

Fetched https://github.com/TheDuckCow/godot-road-generator

Fetched 2 resources

Fetched 2 resources









Fetched https://docs.godotengine.org/en/stable/classes/class_vehiclebody3d.html

Fetched https://docs.godotengine.org/en/stable/tutorials/physics/large_world_coordinates.html

Fetched https://github.com/godotengine/godot-vscode-plugin

Fetched https://github.com/abarichello/godot-ci







Fetched https://github.com/KenneyNL/Starter-Kit-Racing

Fetched https://github.com/TokisanGames/Sky3D

Fetched https://github.com/HungryProton/scatter



Fetched 2 resources



Fetched 2 resources



Fetched https://terrain3d.readthedocs.io/en/stable/docs/platforms.html



Fetched https://terrain3d.readthedocs.io/en/stable/api/class_terrain3d.html

Read memory

Created memory file 

**Summary:** Use Godot 4.8 with Blender, VS Code and Git/GitHub, and build in eight phases that each end at a test gate. Develop and test on desktop every day. Share web builds as milestone demos and ship desktop installers as the real product. I checked the facts below against the Godot 4.8 docs and each repo's README.

## Recommended stack

All of it is free, and Godot and the addons below are MIT-licensed.

| Layer | Pick | Notes |
|---|---|---|
| Engine | [Godot 4.8](https://godotengine.org/download) (GDScript) | About 65 MB editor. One project exports to Windows, macOS, Linux, Web and Android. Jolt is the default 3D physics. Pin the version and upgrade only between phases. |
| Code editor | VS Code + [Godot Tools](https://github.com/godotengine/godot-vscode-plugin) | GDScript language server, F5 debugging, breakpoints, scene preview. |
| 3D art and animation | Blender, exported as `.glb` | Models, rigs, rider and vehicle animation. |
| 2D, textures, UI | Krita, GIMP, Inkscape | Material Maker is optional for procedural textures. |
| Audio | Audacity, LMMS, Ardour, sfxr-style generators | Edit sound effects, compose music. |
| Terrain | [Terrain3D](https://github.com/TokisanGames/Terrain3D) | Up to 65.5 km, LOD, foliage instancer, heightmap import (for example from Gaea). Works with the Compatibility renderer. |
| Roads | [Road Generator](https://github.com/TheDuckCow/godot-road-generator) | Lanes, intersections, flattens Terrain3D, AI lane paths. Needs Godot 4.4+ and is not feature-complete. |
| Sky and time of day | [Sky3D](https://github.com/TokisanGames/Sky3D) | Day/night cycle and clouds. Supports the Compatibility renderer. |
| Prop placement | [ProtonScatter](https://github.com/HungryProton/scatter) | Procedural scattering of trees, rocks and props. |
| Vehicle reference | [Kenney Starter Kit Racing](https://github.com/KenneyNL/Starter-Kit-Racing) | MIT code with CC0 assets; includes an arcade car and motorcycles. Godot's official Truck Town demo is a second reference. |
| Version control | Git + GitHub | Use Git LFS for binaries (the free quota is small). Keep `.blend` files and raw audio out of the repo or in LFS. |
| CI | GitHub Actions + [godot-ci](https://github.com/abarichello/godot-ci) | Exports builds on every push. Already supports 4.8. |
| Tests | GUT or gdUnit4, plus Godot's profiler | Logic tests only. Check performance with the built-in monitors. |
| Hosting | itch.io, GitHub Pages | Free playtest and release channels. |

Alternatives I ruled out:
- **Three.js / Babylon.js:** browser-native, but terrain, UI, audio and tooling would all be built by hand.
- **Unity / Unreal:** not open source, and Unreal is heavy and realism-oriented.
- **Bevy / Stride:** smaller ecosystems.

## Corrections to the brief

1. **Pick one art direction.** Your references mix several looks:
   - ink-outline cel shading (Sable-like)
   - flat low-poly (Alba / Lil Gator-like)
   - soft glowing atmosphere (Sky-like)
   - low-res pixel 3D
   - semi-realistic Roblox-style bikes

   Mixing them produces an inconsistent game. Recommended: flat-colour low-poly, 2–3 band toon lighting, an optional thin outline, and a painterly sky and fog. This is the cheapest look to author and suits web builds. Use the screenshots as mood references only. Do not extract assets from those games.
2. **Aim for believable arcade-sim physics, not full simulation.** Stylised visuals don't need simulation-grade physics, and realistic bikes are hard to control on keyboard or gamepad. Godot's docs say `VehicleBody3D` "isn't designed to provide realistic 3D vehicle physics". Build a custom raycast-wheel controller on `RigidBody3D` with Jolt, driven by tunable config resources. Add realism later as optional toggles (manual gears, fuel, damage).
3. **Don't design every object.** Use kits of about 150–250 reusable pieces (modular roads, buildings, rocks, trees, props), restyled with one shared palette and material. Custom-model only the hero assets: character, vehicles and landmarks.
4. **World scale.** Godot's docs say open worlds within roughly 8×8 km centred on the origin don't need double precision. That is about 5 minutes end to end at 100 km/h. "Endless" must come from several streamed regions plus content, not one giant map. Double precision means recompiling the engine and every GDExtension, so avoid it.
5. **Browser is the hardest target, not the easiest.** The constraints are:
   - Web exports can only use the Compatibility renderer (WebGL2).
   - C# can't be exported to web.
   - Audio runs in sample mode: no audio effects, reverb, doppler or procedural audio.
   - Fullscreen and mouse capture need a user click.
   - [Terrain3D's web support is "very experimental"](https://terrain3d.readthedocs.io/en/stable/docs/platforms.html). GDExtensions on web also need cross-origin isolation headers.

   So develop on desktop, ship web builds at milestones as demos, and design visuals for the Compatibility renderer from day one so both targets stay possible.
6. **Scope.** Start with one hero vehicle in one small region. Trailers are the biggest physics risk because Jolt ignores some joint softness properties, so they come late.
7. **"Play endlessly" is a content problem.** It needs reasons to keep travelling (Phase 6), not only more map.
8. **Licensing.** Record the source, author and licence of every asset in `CREDITS.md`. Prefer CC0 and MIT, avoid non-commercial licences, and honour attribution terms (Sky3D requires crediting its star-map author).

## Reuse vs build

- **Reuse:** engine, physics, renderer, audio, UI, terrain, roads, sky, scatter, and CC0 models, animations and sounds.
- **Build or customise:**
  - art style (palette, toon and outline shaders, sky)
  - vehicle controller and tuning
  - mount/dismount and rider IK
  - region layouts
  - systems (HUD, save, streaming, weather, surface grip)
  - hero character and vehicles
  - audio design (RPM-driven engine layers, ambience, music)
  - progression and content

## Roadmap

Each phase ends at a test gate, not a date. Nothing starts until the previous gate passes.

**Phase 0: Foundation, look-dev, risk spikes**
- **Build:**
  - Godot and VS Code (the extension README covers external-editor setup)
  - repo with LFS and `.gitignore`
  - folder layout, `CREDITS.md`, one-page style bible
  - a look-dev scene (tree, rock, grass, placeholder bike and character, sky and fog) on the Compatibility renderer
  - Web and desktop export presets, a CI build
  - a debug overlay (FPS, frame time, draw calls, physics time)
- **Throwaway spikes:**
  1. Terrain3D plus a physics body in a Web export. Extensions Support needs cross-origin isolation, and the PWA export option supplies it on hosts where you can't set headers. If Web fails, fall back to a desktop-only world plus a small web demo region using baked static meshes (Terrain3D can bake terrain to a mesh).
  2. Run Kenney's car and motorbike in Godot 4.8 to learn the feel.
  3. A toon and outline shader that works in Compatibility. It has the depth texture but no normal buffer, so use inverted-hull or depth-edge outlines, and use MSAA (FXAA, SMAA and TAA are unavailable).
- **Gate:**
  - The look-dev scene matches your reference mood.
  - It runs from the editor, a desktop export and a Web export.
  - The web strategy is decided.
  - Performance budgets are written down (target FPS and hardware, Web download size).

**Phase 1: Walk a small world**
- **Build:**
  - third-person controller, camera and animation state machine
  - a 0.5–1 km Terrain3D map with grass and trees
  - wind shader and day/night
  - footsteps and ambience
  - pause and settings skeleton
  - save/load
- **Reuse:** CC0 characters and animations (Kenney, Quaternius) and nature kits.
- **Gate:** ten minutes of walking feels good, meets the budget and matches the style bible.

**Phase 2: Vehicle Lab (make or break)**
- **Build:**
  - a test arena with slopes, bumps, ramps, mud, sand, ice and tight turns
  - `VehicleBase` with raycast wheels: spring/damper suspension, tyre grip curves, engine torque and gearbox, brakes, drift
  - a motorbike with auto-balance, visual lean and rider IK
  - mount/dismount and a chase camera with speed FOV
  - a live tuning panel that saves `.tres` configs
  - sounds driven by RPM, slip and impacts
  - dust and skid particles, lights, horn
- **Reuse:** Kenney's kit and the Truck Town demo. Small community repos such as `Seerban/godot-vehicle` and `HaileNegash/godot4-vehicle-framework` are worth reading for ideas. Check licences before copying anything.
- **Gate:**
  - Five testers ride for ten minutes without fighting the controls.
  - There are no physics explosions at speed.
  - Keyboard and gamepad both work.

**Phase 3: Vertical slice, one region (about 2×2 km)**
- **Build:**
  - terrain, roads, a village from modular kits, water, foliage, landmarks and lighting
  - HUD (speed, compass or mini-map) and menus
  - music and ambience layers
  - a streaming, LOD and culling pass
  - interactive details such as grass bending and dust or splash particles
- **Gate:**
  - "I'd ride here for 20 minutes for fun."
  - Budgets are met on desktop (and Web if viable).
  - The first external playtest build is published.

**Phase 4: Vehicle roster**
- **Build:**
  - car, then bus, then truck, then trailer
  - each vehicle is a `VehicleConfig` plus a model and an audio set
  - garage and vehicle swap, palette-swap cosmetics
  - the trailer uses a hinge or 6-DOF joint at the hitch, with a kinematic-follower fallback
- **Gate:**
  - Each vehicle feels distinct.
  - The trailer is stable at speed and when reversing.
  - Physics time stays within budget.

**Phase 5: Climates and world scale**
- **Build:**
  - two or three more regions (desert, forest or mountain, snow, coast)
  - surface-dependent grip
  - rain, snow, fog and wind
  - region streaming with background loading and origin shifting
  - per-biome ambience and music
- **Gate:**
  - You can cross regions without hitches or jitter.
  - Memory stays stable over a 30-minute session.

**Phase 6: "Play endlessly" layer**
- **Build:**
  - landmarks and collectibles
  - photo mode, map and journal, in-game radio
  - random events and travellers
  - optional jobs (delivery, tow, bus route)
  - unlockable vehicles and cosmetics
  - seeded variation
  - optionally, ambient traffic on Road Generator lanes and a seeded endless road-trip mode
- **Gate:** new players keep playing for 30+ minutes unprompted.

**Phase 7: Polish and release**
- **Build:**
  - graphics presets, key rebinding, gamepad support, accessibility options
  - error logging and save versioning
  - optimisation (LODs, MultiMesh, texture and audio compression)
  - credits, installers, store page
- **Gate:**
  - A clean-machine install works on Windows, macOS and Linux.
  - The Web demo loads within budget.

Later, only if wanted: multiplayer (ENet/UDP isn't available on Web, only WebSocket and WebRTC), mobile ports, and mods.

**Scope guard:**
- No custom GDExtensions unless profiling proves the need, since they complicate Web and macOS packaging.
- No multiplayer, procedural worlds or mobile before 1.0.
- No new feature before the previous gate's tests pass.

## Test and improve loop (every phase)

1. Set budgets in Phase 0 and check them at every gate.
2. CI builds Web and desktop artifacts on every push, and you tag `v0.N` at each gate.
3. Automated checks: GUT or gdUnit4 for pure logic (save/load, configs), plus a scripted "bot drive" scene that catches physics explosions and performance regressions.
4. Manual checks: a playtest checklist and 3–5 outside testers per milestone. Log findings as GitHub issues labelled feel, perf, art or bug.
5. End each gate with a short retro and record decisions in `docs/DECISIONS.md`.

## Deployment path

| Stage | Channel | Notes |
|---|---|---|
| Daily | Godot editor, F5 from VS Code | Fastest iteration. |
| Milestone playtests | Web build on itch.io or GitHub Pages, or locally with Godot's `serve.py` | Single-thread export is the default since 4.3 and needs no special headers. GitHub Pages gzips on the fly; itch.io doesn't. |
| Alpha and beta | Desktop zips: Windows `.exe` (plus `.pck` or embedded), macOS `.app`, Linux | GitHub Releases or itch.io. You can export Windows builds from your Mac, but test on real Windows hardware. |
| 1.0 | Installers (Inno Setup or NSIS, `.dmg`) plus a store page; Steam is optional (one-time per-app fee) | Unsigned builds trigger SmartScreen and Gatekeeper warnings. macOS notarisation needs a paid Apple Developer account. |

On macOS, Gatekeeper may quarantine Terrain3D's release binaries. Its docs give an `xattr` fix.

## Free resources (check each licence)

| Need | Sources |
|---|---|
| 3D models | Kenney (CC0), Quaternius (CC0 packs), Poly Pizza, OpenGameArt, Sketchfab (filter downloadable CC0 or CC-BY) |
| Textures and skies | Poly Haven, ambientCG (CC0) |
| Animations | Quaternius animation packs, Mixamo (free under Adobe terms, not open source) |
| Sound effects | Kenney audio (CC0), Freesound (per-file licence, avoid NC), Sonniss GDC bundles |
| Music | FreePD (public domain), Incompetech (CC-BY, credit required), or compose in LMMS |
| Shaders | godotshaders.com (licence per shader), Godot docs |
| Fonts | Google Fonts (OFL) |
| Learning | Godot docs, GDQuest, Godot demo projects, Kenney starter kits |

## More suggestions

- Write down pillars: riding feels great, every view is screenshot-worthy, calm exploration with no fail states, small and fast to install.
- Add gamepad support from Phase 2. Analog steering makes vehicles feel much better.
- Audio is half of vehicle feel, so build layered engine, wind and tyre sounds from Phase 2.
- Photo mode, radio, weather and day/night deliver the travel experience cheaply.

## Decisions needed (defaults in bold)

1. Engine: **Godot 4.8 + GDScript**?
2. Art direction: A) Sable-like ink outline, B) **flat low-poly + toon**, C) low-res pixel 3D?
3. Hero vehicle for Phase 2: **motorbike**, bicycle or car? The car is the fallback if the bike won't stabilise, and the vehicle base is shared either way.
4. Release priority: **Windows desktop + web demo**, or something else?

Reply with answers or "go with defaults". I'll then scaffold Phase 0: project skeleton, VS Code settings, export presets, CI workflow, look-dev scene and `ROADMAP.md`.

User: ## Decisions needed (defaults in bold)

1. Engine: **Godot 4.8 + GDScript**? OK
2. Art direction: A) Sable-like ink outline, B) **flat low-poly + toon**, C) low-res pixel 3D? OK
3. Hero vehicle for Phase 2: **motorbike**, bicycle or car? The car is the fallback if the bike won't stabilise, and the vehicle base is shared either way. MOTORBIKE THEN CAR.
4. Release priority: **Windows desktop + web demo**, or something else? I AM USING MAC SO IT WILL BE DESKTOP ANYWAY, WE CAN GIVE A SMALL WEB DEMO IF POSSIBLE

GitHub Copilot: Decisions recorded. Next I'll check the machine (Godot, git, Homebrew) and the current CI template before scaffolding Phase 0.  

Ran terminal command:  echo "arch: $(uname -m)  macOS: $(sw_vers -productVersion)"; for t in godot brew git git-lfs gh python3 code blender; do printf "%-8s " "$t"; command -v "$t" || echo "-"; done; echo "--- /Applications"; ls /Applications | grep -i -E "godot|blender|visual studio" || echo "(none)"; echo "--- git config"; git config --global user.name; git config --global user.email; echo "--- is AWS_CLI a git repo?"; git -C /Users/L105972/AWS_CLI rev-parse --show-toplevel 2>&1 | head -1

 



Read 

Fetched https://raw.githubusercontent.com/abarichello/godot-ci/master/.github/workflows/godot-ci.yml

User: no dont write or create files and dont start the build now mak all the things we discuees and document all things in detail and give me the full detaied plan, and prompts for all the things so i can use the same game development plan anywhere

GitHub Copilot: No files were created and nothing was built. The complete plan and prompt library are below, self-contained so you can paste them into any document or AI tool. Replace `{{GAME_NAME}}` with your title.

---

# {{GAME_NAME}}: Master Game Development Plan v1.0

Decisions locked 2026-12-25. Facts were checked against the Godot 4.8 docs and addon READMEs (sources in §13). Items marked "proposed" are my engineering judgement, not documented facts.

## 0. How to use

1. Paste the Master Context Block (§12.0) first in any AI chat or tool, then one task prompt from §12. Fill the `{{placeholders}}`.
2. Work one phase at a time. A phase ends only when its gate (§7) passes.
3. Keep §2 (decisions) and the Master Context Block in sync. Log every change to a decision.
4. Definition of done for any task:
   - typed GDScript
   - no console errors or warnings
   - runs on macOS (and Web when in scope)
   - budgets met (§8)
   - `CREDITS.md` and the decision log updated

## 1. Vision, pillars, non-goals

**Vision:** a relaxed, stylised open-world travel game. Walk or ride (motorbike first, later car, bus, truck, trailer) through varied climates and landscapes. The joy is the journey. It must be installable and playable endlessly.

**Pillars**
1. Vehicles feel great: arcade-sim, believable, tunable, forgiving.
2. Every view is screenshot-worthy: one consistent flat low-poly + toon look.
3. Calm exploration: no fail states, optional goals.
4. Small, fast, installable.
5. Consistency over quantity: kits, one palette, one shader language.

**Non-goals (v1):** multiplayer, mobile, mod tools, photorealism, simulation-grade physics, story-heavy design, custom C++/Rust extensions, double-precision engine builds.

## 2. Locked decisions

| ID | Decision | Why / revisit when |
|---|---|---|
| D-01 | Godot 4.8 stable, GDScript only. Pin the version and upgrade only between phases. | Free and MIT; exports to desktop and Web; C# cannot export to Web. |
| D-02 | Art direction B: flat-colour low-poly, faceted normals, 3-band toon, cool tinted ambient, optional thin ink outline, gradient sky + depth fog. | Cheapest to author and web-friendly. Revisit at the Phase 0 gate. |
| D-03 | Hero vehicle: motorbike first, then car. If the bike can't be stabilised, build the car first on the shared base. | The bike is the signature vehicle; the vehicle base is shared either way. |
| D-04 | macOS desktop is primary (dev machine). A small Web demo if the Phase 0 spike passes. Windows/Linux are exported by CI and untested until real hardware or a VM is available. | Your dev machine is a Mac. |
| D-05 | Compatibility renderer on all platforms. | Web supports only it, and one renderer keeps one look. Revisit after the spikes. |
| D-06 | Jolt physics plus a custom raycast-wheel controller on `RigidBody3D` with `VehicleConfig` resources. No `VehicleBody3D`. | Godot docs: it has known issues and isn't for realistic physics. |
| D-07 | Addons (all MIT): Terrain3D, Road Generator, Sky3D, ProtonScatter. Pinned and committed. No custom GDExtensions unless profiling proves the need. | Packaging pain on Web and macOS. |
| D-08 | World = streamed regions. First region about 2×2 km; each region stays within about 8×8 km of the origin; more via streaming and origin shifting. | Single-precision limits. |
| D-09 | Single-player until after 1.0. | Scope. |
| D-10 | Licences: prefer CC0/MIT, never non-commercial; every asset logged. | Legal hygiene. |
| D-11 | Process: gated phases, CI build on every push, tag at each gate. | Safe iteration. |

## 3. Verified constraints and consequences

| Area | Fact (Godot 4.8 docs / READMEs) | Consequence |
|---|---|---|
| Web renderer | Web supports only the Compatibility renderer (WebGL2). | Design visuals for it from day one. |
| Web language | C# projects cannot export to Web. | GDScript only. |
| Web threads | Single-thread export is the default since 4.3 and needs no special headers. Threads and GDExtensions need cross-origin isolation headers (the PWA option can supply them; a secure context is required). | Keep the Web build single-thread. Terrain3D is a GDExtension, so Web needs extra setup. |
| Web audio | Default sample playback: no AudioEffects, no reverb or doppler, no procedural audio, and positional audio may misbehave. | Engine sounds are pitch-scaled samples. Avoid `AudioStreamGenerator`. Test early. |
| Web UX | Fullscreen and mouse capture need a user input event. Gamepads appear after a button press. Background tabs pause. `user://` needs IndexedDB/cookies. Safari has WebGL2 issues. | Add UX workarounds. Test Chromium and Firefox. |
| Hosting | GitHub Pages gzips on the fly; itch.io doesn't. | Affects Web download size. |
| Networking | On Web: HTTP, WebSocket client and WebRTC only (no ENet/UDP). | Multiplayer later. |
| Compatibility renderer | Has depth and screen textures, fog, glow and MSAA 3D. Lacks the normal/roughness buffer, volumetric fog, SSR/SSIL, TAA/FXAA/SMAA, DoF blur, CompositorEffects and debanding. Max 8 omni/spot lights per mesh by default. | Outlines via inverted hull or depth-edge post-process. Antialiasing via MSAA. Few dynamic lights. |
| Physics | Jolt is the default for new projects. Some joint softness properties are unsupported (e.g. hinge `bias`, `softness`, `relaxation`). | Trailer hitch: simple hinge with custom limits, plus a fallback. |
| Vehicles | `VehicleBody3D` "has known issues and isn't designed to provide realistic 3D vehicle physics". | Write a custom controller. |
| World scale | Single precision is fine for open worlds within about 8192×8192 m centred on the origin. Double precision needs a custom engine build and rebuilt extensions. | Regions plus origin shifting. |
| Terrain3D | MIT. Clipmap terrain; regions of 64–2048 m (default 256); up to 32×32 regions (65.5 km); up to 32 textures; foliage instancer with LOD. Compatibility fully supported (Terrain3D 1.0+, Godot 4.4+). Windows/Linux fully supported. macOS works but Gatekeeper may quarantine binaries (`xattr -dr com.apple.quarantine` fix). Web is "very experimental". `bake_mesh()` can bake the terrain to a static mesh. | Web fallback: baked-mesh demo region. Confirm Godot 4.8 support in the release notes before pinning. |
| Road Generator | MIT, Godot 4.4+, "not feature complete". Terrain3D flattening, lane and AI paths. | Fine for the roads; verify per phase. |
| Sky3D | MIT, Godot 4.3+, supports Compatibility. v2.1 predates 4.8 and `main` has a 4.8 init fix. Credit the star-map author. | Pin a commit that includes the fix. |
| Dev machine | Windows/Linux/Web builds can be exported from a Mac. | Still test on real Windows hardware and several browsers. |

## 4. Toolchain

| Layer | Tool | Notes |
|---|---|---|
| Engine | [Godot 4.8](https://godotengine.org/download) | MIT; editor about 65 MB. Export templates must match the exact version. |
| Code editor | VS Code + [Godot Tools](https://github.com/godotengine/godot-vscode-plugin) (`geequlim.godot-tools`) | GDScript language server, F5 debugger, scene preview. |
| 3D | Blender, exported as `.glb` | Modelling, rigging, animation. |
| 2D / UI | Krita, GIMP, Inkscape | Palette textures, icons, UI. |
| Audio | Audacity, LMMS, Ardour, sfxr-style generators | Edit effects, compose music. |
| Terrain | [Terrain3D](https://github.com/TokisanGames/Terrain3D) | MIT; v1.1.0 at time of writing. |
| Roads | [Road Generator](https://github.com/TheDuckCow/godot-road-generator) | MIT; 0.9.5. |
| Sky / time of day | [Sky3D](https://github.com/TokisanGames/Sky3D) | MIT. |
| Prop scattering | [ProtonScatter](https://github.com/HungryProton/scatter) | MIT. |
| Vehicle reference | [Kenney Starter Kit Racing](https://github.com/KenneyNL/Starter-Kit-Racing), Godot's Truck Town demo | MIT code, CC0 assets; includes a car and motorcycles. |
| Version control | Git + GitHub + Git LFS | LFS free quota is small. |
| CI | GitHub Actions + [godot-ci](https://github.com/abarichello/godot-ci) | MIT; has 4.8. |
| Tests | GUT or gdUnit4; GDScript Toolkit (optional) | Logic only. |
| Hosting | itch.io, GitHub Pages | Free. |

**macOS setup notes**
- Install Godot 4.8 from the official site or the Homebrew cask `godot` (confirm 4.8.x). Then install export templates in Editor > Manage Export Templates.
- In VS Code, set `godotTools.editorPath.godot4` to the executable inside `Godot.app`. `godotTools.lsp.headless` lets the language server run without the editor window.
- To open scripts from Godot in VS Code, set Editor Settings > Text Editor > External: exec path `/Applications/Visual Studio Code.app/Contents/MacOS/Electron`, flags `{project} --goto {file}:{line}:{col}`.
- Run `git lfs install` once.
- Python 3 is optional; it runs Godot's `serve.py` for local Web tests.

## 5. Style bible (proposed defaults; lock at the Phase 0 gate)

### 5.1 Look rules
- **Shapes:** chunky, simplified, slightly exaggerated proportions, rounded silhouettes, minimal detail. Mountains are large faceted shapes in layered silhouettes with atmospheric fog.
- **Surfaces:** flat colour only, or a palette texture of at most 256². No PBR maps.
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

| Uniform | Type | Default | Purpose |
|---|---|---|---|
| `outline_width` | float | 2.0 | Pixels at 1080p. 0 disables the outline. |
| `outline_color` | color | `#2B2438` | Ink colour. |
| `toon_band_1` | float | 0.35 | Shadow to mid threshold (half-lambert). |
| `toon_band_2` | float | 0.70 | Mid to lit threshold. |
| `toon_mid_level` | float | 0.45 | Light level of the mid band. |
| `toon_softness` | float | 0.02 | Band edge softness. |

**Environment defaults:**
- ambient colour `#8E9CD0` at energy about 0.6
- linear tonemap
- exponential fog density about 0.004, tinted to the horizon colour
- MSAA 3D at 4×
- warm sun `#FFF1D6` with directional shadows, max distance about 100 m

### 5.4 Asset budgets (triangles, proposed)

| Asset | Budget |
|---|---|
| Character | ≤ 3k |
| Motorbike | ≤ 6k |
| Car | ≤ 8k |
| Bus / truck | ≤ 12k |
| Trailer | ≤ 6k |
| Building | ≤ 1.5k |
| Tree | ≤ 300 |
| Rock | ≤ 100 |
| Bush | ≤ 80 |
| Prop | ≤ 300 |
| Grass blade | 1 |

Trees get LODs or impostors for distance.

### 5.5 Technical conventions
- 1 unit = 1 m; +Y up; models face −Z in Godot.
- Origins: props at base centre; vehicles at ground level between the axles (centre of mass set explicitly in config); characters at the feet.
- Transforms applied (scale 1). Names in snake_case. Materials come from the palette, with no embedded textures. Export `.glb`.
- Parts that move (wheels, handlebar, doors) are separate child nodes. Collision shapes are separate and simple (see Godot's import-hint name suffixes in the docs).

## 6. Architecture and conventions

### 6.1 Repo layout
```text
{{repo}}/
  project.godot  export_presets.cfg  icon.svg
  README.md  ROADMAP.md  CREDITS.md
  docs/        STYLE_BIBLE.md  DECISIONS.md  BUDGETS.md
  addons/      terrain_3d  road-generator  sky_3d  proton_scatter   (pinned, committed)
  assets/      models/{props,vehicles,characters,buildings}  materials/  textures/
               audio/{sfx,music,ambience}  fonts/  ui/
  shaders/     toon  outline  grass  sky_gradient  water  post
  core/        debug_overlay  game_settings  save_system  audio_manager  world_streamer
  player/      vehicles/{bike,car,bus,truck,trailer}  world/{regions,roads,biomes,weather,surfaces}
  gameplay/    ui/  scenes/{look_dev,test_arena,main}
  tests/       tools/  source_art/ (.blend/.kra via LFS)  build/ (ignored, with .gdignore)
  .github/workflows/build.yml  .vscode/{settings,launch,extensions}.json
```

### 6.2 Code conventions
- Typed GDScript. Files and variables in `snake_case`. Classes and nodes in `PascalCase`. Constants in `UPPER_SNAKE`. Signals named in the past tense.
- `@export` for tunables. `Resource` subclasses for data. Signals up, calls down. Composition over inheritance.
- No long node-path chains: use unique names (`%Name`) or exported paths.
- Physics in `_physics_process`. No per-frame allocations in hot paths. No `await` in physics code.
- Web-safe: no threads, no procedural audio, no dependence on AudioEffects.
- Autoloads, kept few: `DebugOverlay`, `GameSettings`, `SaveSystem`, `AudioManager`, and later `WorldStreamer`.

### 6.3 Data resources
- `VehicleConfig`
- `SurfaceType`
- `RegionConfig`
- `BiomeConfig`
- `WeatherPreset`
- `AudioSet`
- `Discoverable`

### 6.4 Vehicle architecture
- **`VehicleBase` (`RigidBody3D`)** owns a `VehicleConfig`, its `Wheel` nodes, and a `VehicleInput` provider (player, AI, bot, replay).
- **`VehicleConfig`** holds mass, centre of mass, wheel layout, suspension, grip curves, torque curve, gear ratios, brake force, steer-versus-speed curve, anti-roll, downforce and bike-lean parameters.
- **Motorbike:** two wheels, auto-balance, visual lean separate from physical lean, tip-over assist (gentle recovery, no fail state).
- **Rider:** seat anchors, IK targets for hands and feet, a mount/dismount state machine.
- **Trailer:** a second body linked by a hinge or 6-DOF joint, plus a kinematic-follower fallback.
- **Camera:** spring-arm chase rig with speed FOV.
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
- Commit `.uid` and `.import` files. Ignore `.godot/` and `build/`.
- Tag `v0.<phase>` at each gate and `v1.0` at release.
- Issue labels: `feel`, `perf`, `art`, `audio`, `bug`, `design`, `infra`. One milestone per phase.
- Update addons only between phases.

## 7. Roadmap (each phase ends at a gate, not a date)

### Phase 0: Foundation, look-dev, spikes
**Prompts:** P0-A to P0-F
- WP0.1 Install Godot 4.8, VS Code + Godot Tools, Git + LFS.
- WP0.2 Repo skeleton and project settings (Compatibility, Jolt, MSAA 4×, shader globals, debug overlay autoload).
- WP0.3 Style bible, palette, budgets.
- WP0.4 Shader kit: toon, outline, sky gradient, grass.
- WP0.5 Look-dev scene: faceted ground, trees, rocks, grass, placeholder bike and character, sky and fog, orbit camera, screenshot flag.
- WP0.6 Export presets (Web, macOS, Windows, Linux) and CI.
- WP0.7 Spikes:
  - S1 Web viability: Terrain3D plus a `RigidBody3D` in a Web export, and addon compatibility with 4.8.
  - S2 Kenney kit feel.
  - S3 Outline comparison: inverted hull versus depth-edge.

**Gate (all must pass)**
1. The look-dev scene matches your reference mood, with your sign-off.
2. The same scene runs from the editor, a macOS export and a Web export.
3. The Web strategy is decided and logged: full world, small demo region, or none.
4. Budgets are written down.
5. CI is green.

**Not yet:** terrain painting, vehicles beyond placeholders, gameplay.

### Phase 1: Walk a small world
**Prompts:** P1-A to P1-D (+ X-1/X-2 for the character asset)
- WP1.1 Third-person controller, camera, animation state machine.
- WP1.2 Terrain3D map of 0.5–1 km with 3–5 flat-colour ground textures and collision.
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

### Phase 3: Vertical slice, one region (about 2×2 km)
**Prompts:** P3-A to P3-D (+ X-1/X-2 for kit pieces, X-4 for music)
- WP3.1 Region blockout, sculpting, textures.
- WP3.2 Roads (Road Generator, flattening Terrain3D).
- WP3.3 Village from a modular kit (5–8 building variants plus props).
- WP3.4 Stylised water.
- WP3.5 Foliage and lighting pass.
- WP3.6 HUD, menus, music and ambience layers.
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

| Metric | Desktop | Web demo |
|---|---|---|
| Frame rate | 60 FPS at 1080p on Apple Silicon (a mid Windows laptop: 30–60 when tested) | ≥ 30 FPS at 720p in Chrome/Firefox |
| Frame time | ≤ 16.6 ms; physics ≤ 3 ms; scripts ≤ 4 ms | ≤ 33 ms |
| Draw calls | ≤ 1,500 | ≤ 600 |
| Visible triangles | ≤ 1.5 M | ≤ 400 k |
| VRAM | ≤ 512 MB | ≤ 128 MB |
| Download | installed size ≤ about 1 GB | ≤ 60 MB compressed |
| Startup | ≤ 10 s to menu | ≤ 20 s on broadband |
| Dynamic lights | 1 sun + ≤ 4 local | 1 sun + ≤ 2 local |
| Memory growth | < 5% over 30 minutes | < 5% over 30 minutes |

**Test layers**
- **Unit tests** (GUT or gdUnit4) for pure logic only: serialisation, configs, curve lookups, region and origin-shift math.
- **Bot-drive harness:** scripted inputs with telemetry (speed, slip, suspension, roll and pitch) that fails on NaN, flips, speed over cap or jitter.
- **Screenshot capture** of the look-dev scene via a command-line flag, for visual regression.
- **CI:** exports on every push.
- **Profiling:** debug overlay (F3), Godot profiler and monitors.
- **Playtests:** 3–5 testers per milestone, 10–20 minute sessions, observe silently, then a short form. Log findings as labelled issues.

## 9. Release and deployment

| Stage | Channel | Notes |
|---|---|---|
| Daily | Godot editor; F5 in VS Code | Same renderer as shipping. |
| Milestone playtests | Web build (single-thread) on itch.io or GitHub Pages; local test with Godot's `serve.py` | Small demo scope. Use the `web` feature tag to apply low-quality settings. |
| Alpha / beta | macOS export plus CI artifacts for Windows and Linux; GitHub Releases or itch.io (butler) | A macOS build you export locally runs on your Mac. Builds shared with others need signing and notarisation (paid Apple Developer account), or users must bypass Gatekeeper. |
| 1.0 | Installers plus a store page | macOS `.dmg`; Windows installer (Inno Setup/NSIS) with a SmartScreen note; Linux tar or AppImage; Steam optional. |

**Web demo scope:** a region of 1 km or less, motorbike only, no weather, reduced foliage. If Terrain3D can't run on Web, use a baked static mesh.

**Export notes**
- Preset names: "Web", "macOS", "Windows Desktop", "Linux", written to `build/<platform>/`.
- macOS needs a valid bundle identifier. Check Godot's docs for `.zip` versus `.dmg` export.
- Windows: `.exe` plus `.pck`. Set `application/modify_resources` off until rcedit (and Wine on macOS/Linux) is configured.
- CI template (godot-ci):
  - `actions/checkout@v4` with `lfs: true`
  - a container image `barichello/godot-ci:4.8` (verify the tag on Docker Hub)
  - a setup step that moves the export templates
  - `godot --headless --export-release "<preset>" <path>`
  - upload-artifact, plus an optional GitHub Pages deploy of the Web build

## 10. Assets and licences

**Process:** find, check the licence, record a row in `CREDITS.md` (asset, URL, author, licence, date, changes), restyle to the palette, import, commit.

| Need | Sources (check every licence) |
|---|---|
| 3D models | Kenney (CC0), Quaternius (CC0 packs), Poly Pizza, OpenGameArt, Sketchfab (downloadable CC0/CC-BY only) |
| Textures / skies | Poly Haven, ambientCG (CC0) |
| Animation | Quaternius animation packs; Mixamo (free under Adobe terms, not open source) |
| Sound effects | Kenney audio (CC0), Freesound (per-file licence, avoid NC), Sonniss GDC bundles (read terms) |
| Music | FreePD (public domain), Incompetech (CC-BY, credit required), or compose in LMMS |
| Shaders | godotshaders.com (licence per shader), Godot docs |
| Fonts | Google Fonts (OFL) |
| Learning | Godot docs, GDQuest, Godot demo projects, Kenney starter kits |

**Rules**
- Never extract assets from commercial games; your screenshots are mood references only.
- Never use non-commercial or unknown licences.
- Honour attribution terms (CC-BY, Sky3D star map).
- Restyle checklist: simplify to budget, drop textures for palette colours, fix normals, unify scale and origin.

## 11. Risk register

| Risk | Mitigation | Trigger to act |
|---|---|---|
| Vehicle feel never converges | Phase 2 lab, live tuning, bot harness, car-first fallback | 5 failed tuning sessions |
| Web build not viable | S1 spike, baked-mesh demo, desktop-only fallback | Spike fails |
| Style drift | Style bible, shared materials, screenshot regression | Two assets that look different |
| Scope creep | Gates, "not yet" lists | Any new feature before a gate |
| Licence problem | `CREDITS.md`, audit at each gate | Unknown or NC licence found |
| Poor performance on low-end hardware | Budgets from Phase 0, Compatibility renderer, profiling at each gate | Budget miss |
| Precision jitter far from origin | Region size cap, origin shifting spike | Jitter beyond about 4 km |
| Addon and engine version mismatch | Pin versions, check release notes, upgrade only between phases | Addon errors after an upgrade |
| Mac-only testing hides Windows bugs | Test Windows/Linux CI artifacts on real hardware or a VM before release | Before alpha |
| Web audio limits | Sample-based engine sounds, early Web tests | Audio errors in the Web build |

## 12. Prompt library

Every task prompt assumes the Master Context Block was pasted first. Tips: one task per chat; paste real code and errors; make the AI state assumptions; verify APIs against the docs; commit after each accepted change; never accept code you haven't run.

### 12.0 Master Context Block (paste first)

```text
You are a senior game developer and technical artist helping me build "{{GAME_NAME}}": a single-player, stylised open-world travel game in Godot 4.8 (GDScript only; no C#, no GDExtensions).

GAME: relaxed exploration on foot and by vehicle (motorbike first, then car, bus, truck, trailer) across varied climates. Pillars: great-feeling arcade-sim vehicles; screenshot-worthy stylised visuals; calm exploration with no fail states; small fast install; consistency over quantity.

LOCKED DECISIONS
- Godot 4.8 stable (pinned). Primary platform macOS desktop; small Web demo if viable; Windows/Linux via CI.
- Renderer: Compatibility on every platform (Web = WebGL2). No normal/roughness buffer, volumetric fog, SSR, TAA/FXAA/SMAA, CompositorEffects. Use MSAA. Depth and screen textures are available.
- Physics: Jolt. Vehicles = custom raycast-wheel controller on RigidBody3D with VehicleConfig resources (not VehicleBody3D).
- Style: flat-colour low-poly, faceted normals, 3-band toon, cool tinted ambient, optional thin ink outline (inverted hull, screen-space width), gradient sky + depth fog, locked palette (docs/STYLE_BIBLE.md). Global shader uniforms: outline_width, outline_color, toon_band_1, toon_band_2, toon_mid_level, toon_softness.
- Addons (MIT, pinned): Terrain3D, Road Generator, Sky3D, ProtonScatter. No other native extensions.
- World: streamed regions (each within ~8x8 km of origin; origin shifting beyond).
- Web-safe code: no threads, no procedural audio generation, no reliance on AudioEffects.

CONVENTIONS: typed GDScript; snake_case files/vars, PascalCase classes/nodes; @export for tunables; Resources for data; signals up, calls down; no long node-path chains (use unique names or exported paths); physics in _physics_process; no per-frame allocations in hot paths; 1 unit = 1 m, +Y up, forward = -Z; assets as .glb; every asset logged in CREDITS.md (prefer CC0/MIT; never NC).

PROCESS: phased with test gates; budgets in docs/BUDGETS.md; do only what the task asks; ask at most 3 clarifying questions if truly blocked, otherwise state assumptions.

OUTPUT: complete runnable files with paths, a short explanation, exact test steps with expected results, then risks/limitations. No "...rest of code" placeholders. Use only Godot 4.8 APIs; if unsure, say so and name the doc page to verify.
```

### 12.1 Blank template

```text
[Master Context Block]
TASK ID: {{id}}   PHASE: {{n}}
GOAL: {{one sentence}}
INPUTS: {{existing files, scenes, assets, constraints}}
REQUIREMENTS: {{bullets}}
OUT OF SCOPE: {{bullets}}
DELIVERABLES: {{files and paths}}
ACCEPTANCE TESTS: {{observable checks}}
FORMAT: complete files, then test steps, then risks.
```

### 12.2 Phase 0 prompts

**P0-A: Repo, project settings, VS Code**
```text
TASK P0-A: Create the project skeleton. No gameplay code.
Deliver: folder tree from the MCB layout; project.godot (Compatibility renderer everywhere, Jolt physics, MSAA 3D 4x, physics 60 Hz, window 1280x720, shader globals outline_width=2.0, outline_color=#2B2438, toon_band_1=0.35, toon_band_2=0.70, toon_mid_level=0.45, toon_softness=0.02, DebugOverlay autoload on F3); .gitignore (.godot/, build/ with build/.gdignore kept); .gitattributes (Git LFS for .blend .kra .psd .wav .flac .exr .hdr); .editorconfig (tabs for .gd); README (setup, controls); CREDITS.md (empty table: asset, source URL, author, licence, date, changes); docs/DECISIONS.md seeded with D-01..D-11; .vscode settings.json, launch.json (run project, run current scene) and extensions.json (Godot Tools).
Constraints: macOS paths for the Godot executable; commit .uid and .import files.
Acceptance: project opens in Godot 4.8 with no errors; F5 from VS Code launches it; git status is clean after the first import.
```

**P0-B: Export presets and CI**
```text
TASK P0-B: Export presets and CI.
Create export_presets.cfg with presets "Web" (single-thread, no extensions support, desktop VRAM compression), "macOS" (zip, universal, bundle id com.{{studio}}.{{game}}), "Windows Desktop" (x86_64, exe + pck, modify_resources off), "Linux" (x86_64), exporting to build/<platform>/.
Create .github/workflows/build.yml based on godot-ci: on push, one job per platform, checkout with lfs: true, container barichello/godot-ci:4.8 (verify the tag exists), move export templates, godot --headless --export-release, upload-artifact; optional GitHub Pages deploy of the Web build on tags only.
Explain: installing export templates locally, testing the Web build with Godot's serve.py, and the known Web limits.
Acceptance: YAML validates; local Web and macOS exports succeed; artifact names documented.
```

**P0-C: Style bible and budgets**
```text
TASK P0-C: Write docs/STYLE_BIBLE.md (one page) and docs/BUDGETS.md.
Inputs: my reference screenshots (attached or described).
Extract: palette (max 28 colours, hex, grouped), shape language, lighting and shadow rules, outline rules, sky and fog rules, mountains and foliage rules, UI style, audio mood.
Encode: flat-colour low-poly, faceted normals, 3 toon bands, cool tinted ambient, optional thin ink outline, triangle budgets per asset class, units/axes/naming, Blender-to-glTF export checklist, Godot import settings.
Also propose performance budgets (FPS, draw calls, triangles, VRAM, download size) for Apple Silicon, a mid Windows laptop and a Web demo, labelled as proposals.
Acceptance: another artist could produce a matching asset using only these documents.
```

**P0-D: Shader kit**
```text
TASK P0-D: Write Compatibility-safe shaders in shaders/ plus palette materials.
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

### 12.3 Phase 1 prompts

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
TASK P1-B: 0.5–1 km Terrain3D map.
Steps: install Terrain3D (pinned version), region size 256, import or sculpt a heightmap, 3–5 flat-colour ground textures from the palette, dynamic collision, instancer for grass, trees and rocks with LOD and visibility ranges, wind sway (grass.gdshader plus a tree variant), ProtonScatter for hand-placed clusters.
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

### 12.4 Phase 2 prompts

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
Camera: spring-arm chase with speed-based FOV, look-around (mouse and right stick), collision avoidance, smoothing, reset-behind.
Input: InputMap for keyboard and gamepad (analog steering, throttle, brake; dead zones; smoothing; invert options; remapping hooks).
Tuning panel (F4): sliders bound to VehicleConfig fields, save/load .tres, copy values to the clipboard, a small telemetry graph (speed, slip).
Acceptance: values change live without restart; saved configs reload identically.
```

**P2-E: Vehicle audio and effects**
```text
TASK P2-E: Vehicle audio and effects (Web-safe).
Audio: engine loops by RPM band (3–4 loops crossfaded with pitch_scale), load layer, gear-shift thump, wind by speed, tyre squeal by slip, suspension bottom-out and collision impacts by impulse. No AudioStreamGenerator and no audio-effect dependence.
FX: dust and skid particles in flat palette colours (GPUParticles3D within Compatibility limits), headlight, brake light, indicators, horn.
Deliver: VehicleAudio and VehicleFX components plus an AudioSet resource.
Acceptance: smooth RPM transitions; no clicks at loop points; FX cost within budget.
```

### 12.5 Phase 3 prompts

**P3-A: Region blockout, roads, village**
```text
TASK P3-A: First region (about 2x2 km).
Steps: define RegionConfig (id, bounds, biome); sculpt terrain with clear landmarks and a main loop road; build roads with Road Generator (flatten Terrain3D, markings, junctions); place a village from a modular kit (5–8 building variants, props, walls, fences); spawn points and fast-travel markers.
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
TASK P3-C: HUD and music/ambience layers.
HUD: speedometer (km/h), optional gear/RPM, compass strip, mini-map or map, interaction prompts, toasts; scales with resolution; follows the style-bible theme; accessible contrast.
Audio: music manager with layers driven by area, time and speed (stems, with a Web-safe fallback); ambience beds per zone.
Acceptance: HUD readable at 720p and 1080p; music transitions without gaps.
```

**P3-D: Performance pass and interactive details**
```text
TASK P3-D: Performance pass and interactive details.
Profile (Godot profiler, monitors, debug overlay) on macOS and Web; apply MultiMesh, visibility ranges, mesh LOD, shadow distance tuning, texture and audio compression, background loading for adjacent chunks.
Interactive details: grass bending near vehicle and character (shader uniform), splash and dust particles, flag/cloth sway shader.
Deliver: before/after metrics table and change list.
Acceptance: budgets met; no regression in gate tests.
```

### 12.6 Phase 4 prompts

**P4-A: Car**
```text
TASK P4-A: Car on the shared VehicleBase.
Add a VehicleConfig for a small hatchback: 4 wheels, steering curve (or Ackermann), handbrake drift, automatic gearbox, weight transfer; model per style bible; seats, visual-only doors, horn and lights; camera settings; audio set.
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

### 12.7 Phase 5 prompts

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
WorldStreamer autoload: load and unload regions by distance with background loading; seamless road boundaries; origin shift when the player is more than 2 km from the origin (move all world roots and physics bodies in one frame, keep velocities, handle particles and audio listeners); positions saved in global coordinates. First run a spike to verify Terrain3D behaviour under origin shifting. Web fallback: a single region.
Acceptance: cross region borders at 150 km/h with no hitch, jitter or physics glitch; memory growth under 5% over 30 minutes.
```

### 12.8 Phase 6 prompts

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

### 12.9 Phase 7 prompts

**P7-A: Settings, accessibility, robustness**
```text
TASK P7-A: Final settings and robustness.
Graphics presets (Low/Medium/High via render scale, shadow distance, foliage density, MSAA); key rebinding and gamepad mapping UI; accessibility (camera shake, motion intensity, FOV, subtitles, colour-safe HUD, hold/toggle options); localisation hooks (TranslationServer); save versioning with migrations; crash and error logging to user://logs; telemetry off by default.
Acceptance: settings persist; invalid configs recover; logs rotate.
```

**P7-B: Optimisation**
```text
TASK P7-B: Final optimisation against docs/BUDGETS.md.
Profile CPU, GPU and memory. Reduce draw calls (MultiMesh, palette materials), mesh LOD, visibility ranges, shadow cascades, physics tick and vehicle-count limits, texture (VRAM) and audio (Ogg) compression, startup time. Web: trim the build and test in Chrome and Firefox.
Deliver: a before/after metrics table and the top 10 remaining hotspots.
```

**P7-C: Packaging and release**
```text
TASK P7-C: Packaging and release checklist.
macOS: export .app/.dmg, icon, bundle id, hardened runtime, signing and notarisation steps (needs an Apple Developer account) or unsigned instructions. Windows: exe + pck, optional installer (Inno Setup or NSIS), SmartScreen note. Linux: tar.gz or AppImage. Web: index.html bundle and hosting (itch.io or GitHub Pages) with headers and PWA notes.
Also: version numbering, changelog, licence audit against CREDITS.md, store-page copy, screenshot and trailer shot list, a clean-machine install test script.
Acceptance: every checklist item passes; installers tested on clean machines.
```

### 12.10 Cross-cutting prompts

**X-1: Blender asset**
```text
TASK X-1: Model a {{asset}} in Blender for the style bible.
Spec: class {{prop|vehicle|character|building}}, triangle budget {{n}}, palette colours {{list}}, scale {{m}}, origin {{base-centre|ground-between-axles|feet}}, parts {{list incl. separate wheels, handlebar, etc.}}.
Steps: blockout, low-poly, flat-colour materials from the palette (vertex colours or a 256x256 palette texture), smoothed outline normals baked to vertex colour (if using the hull outline), apply transforms, snake_case names with collision hints, export .glb (+Y up).
Give: a Blender-Python script for repetitive steps, the naming list, Godot import settings, and a QA checklist.
```

**X-2: Restyle a CC0 asset**
```text
TASK X-2: Restyle a CC0 asset ({{name, URL, licence}}) to the style bible.
Steps: licence check and CREDITS.md row; simplify to budget; replace textures with palette colours; fix normals; unify scale and origin; test with toon and outline materials; export .glb; list what changed.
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
Produce: pass/fail per criterion, regressions, the top 5 fixes before the next phase, decisions to log (D-xx), scope to cut, and a tag and changelog entry. Also audit CREDITS.md against project assets for missing, NC or unknown licences.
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

## 13. Sources (checked 2026-12-25)

- Godot Web export: https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html
- Renderers comparison: https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- Jolt physics: https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html
- `VehicleBody3D`: https://docs.godotengine.org/en/stable/classes/class_vehiclebody3d.html
- Large world coordinates: https://docs.godotengine.org/en/stable/tutorials/physics/large_world_coordinates.html
- Godot 4.8 release: https://github.com/godotengine/godot/releases/latest
- Terrain3D: https://github.com/TokisanGames/Terrain3D, platforms https://terrain3d.readthedocs.io/en/stable/docs/platforms.html
- Road Generator: https://github.com/TheDuckCow/godot-road-generator
- Sky3D: https://github.com/TokisanGames/Sky3D
- ProtonScatter: https://github.com/HungryProton/scatter
- Kenney Starter Kit Racing: https://github.com/KenneyNL/Starter-Kit-Racing
- godot-ci: https://github.com/abarichello/godot-ci
- Godot Tools for VS Code: https://github.com/godotengine/godot-vscode-plugin

When you're ready to build, say "start Phase 0" and I'll run P0-A to P0-F in order. I'll stop at each step for you to check before moving on.
