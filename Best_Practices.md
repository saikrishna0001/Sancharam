I'll check the current Godot best-practice docs and VS Code's AI customization options first, so the advice matches what's supported. This is read-only; nothing is created.     









Fetched 2 resources

Fetched https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html

Fetched https://docs.godotengine.org/en/stable/tutorials/best_practices/version_control_systems.html

Fetched 2 resources

Read skill `agent-customization`

Read skill `agent-customization`: 

Read skill `agent-customization`: 

Read skill `agent-customization`: 

No files were created and nothing was built. Items marked "(docs)" were checked against the Godot 4.8 docs or VS Code's customization reference. "(proposed)" marks my own recommendations.

# Part 1: Game development best practices

## 1.1 Process and scope
- **Grey-box first.** Prove the fun with primitives and palette materials, then swap in final art.
- **Vertical slice before breadth.** Introduce one new risk at a time. A new addon, a new physics feature and new art should never land together.
- **Timebox every spike.** Decide the stop condition before you start, log the result, and drop what misses its gate.
- **Keep a weekly playable build,** even a rough one. Playtest early with fresh eyes.
- **Limit work in progress** to 1–2 work packages. New ideas go to a parking-lot list, not the roadmap.
- **Define "done" as something observable:** a test, a number or a screenshot.

## 1.2 Godot architecture (docs)
- **Scenes with no external dependencies.** The parent injects what they need:
  - signals to react to events
  - method calls or `Callable` properties to start behaviour
  - node references or `NodePath`s assigned by the parent
- **Signals up, calls down.** Name signals in the past tense.
- **Structure:** a `Main` node with `World` and `GUI` children. Use autoloads only for self-contained global systems (settings, save, audio, streaming). Systems that modify other systems' data should be normal scenes or scripts.
- **Parent-child only when the child is truly an element of the parent.** Keep the vehicle camera rig a sibling that follows with smoothing. Use `top_level` when a child must not inherit the transform.
- **Self-documenting scenes.** In `@tool` scripts, implement `_get_configuration_warnings()` so the editor says what a scene needs.
- **Typed GDScript, `@export` tunables, Resources for data.** Don't mutate shared resources; `duplicate()` them.
- **Use `InputMap` actions, never raw keycodes,** so rebinding and gamepad support come free later.
- **Composition over deep inheritance.** No framework before a second use case needs it.
- **Add debug aids early:** `assert`, `push_warning`/`push_error` at boundaries, debug drawing, F-key overlays.

## 1.3 Physics and vehicle feel
- **Physics interpolation.** Enable it (Project Settings > Physics > Common) and move things only in `_physics_process`. Call `reset_physics_interpolation()` after spawning, teleporting or origin shifts, or you get streaking (docs).
- **Tune from telemetry,** one parameter at a time, and save presets. The test arena and bot-drive harness are the referee.
- **Guard rails.** Clamp forces and velocities, check for NaN, and add flip/stuck recovery (it fits the no-fail-state pillar).
- **Keep dynamic colliders simple and convex.** Use heightmap or trimesh only for static terrain. Avoid extreme mass ratios between linked bodies (truck and trailer).
- **Don't parent the camera to the vehicle body.** Smooth position and rotation separately.
- **Sanity-check realism with a few numbers** (0–100 km/h time, braking distance, lateral g). Then tune for fun.
- **Start at 60 Hz physics.** Move to 120 Hz only if feel demands it and the budget allows (proposed).

## 1.4 Art pipeline
- **The style bible is law.** Every new asset passes a side-by-side check in the look-dev scene before entering the world.
- **Palette-locked materials, global style uniforms, few shaders.**
- **Modular grid and fixed pivots for kits.** Put one human-scale reference model in every Blender file.
- **Import `.glb` with LOD generation on.** No embedded textures.
- **Restyle CC0 assets before use,** and log the credit when you download them.
- **Pick one outline method.** Hull outlines need smoothed normals. Decide hull versus depth-edge in spike S3 and don't mix them.

## 1.5 Performance on Compatibility and Web (docs)
- **Measure first** with the overlay, profiler and monitors, on the weakest target. Budgets are gates.
- **Use `MultiMesh` for repeated props and grass.** Automatic instancing is Forward+ only, so Compatibility doesn't get it. Share palette materials to cut state changes.
- **Use few transparent objects.** Split transparent sections into their own surface and prefer alpha-clipped foliage.
- **LOD:**
  - mesh LOD on import
  - visibility ranges
  - Distance Fade for lights and decals
  - billboards or imposters for far trees
- **Lights:** one dynamic sun. Make local lights static where possible (Compatibility allows 8 omni/spot lights per mesh by default). Bake only if profiling says so.
- **Occlusion culling needs occlusion opportunities in the level design.** Test whether open terrain benefits before investing.
- **Lower the update rate of distant animated characters** with `VisibleOnScreenEnabler3D`.
- **Warm up materials and particles at load** to avoid first-use hitches. See Godot's "Reducing stutter from shader (pipeline) compilations" page.
- **Web:** trim the export template and download size once content stabilises (docs).

## 1.6 World design and streaming
- **Build the gameplay spine first** (the main road). Add a point of interest every 30–60 s of riding, about 0.8–1.7 km at 100 km/h (proposed). Alternate open vistas, tight forest and villages.
- **Use soft boundaries** (sea, cliffs, fog), never invisible walls.
- **Tile the world and stream on demand.** Shift the origin to keep play near `(0,0,0)` (docs). Save positions as region id plus local coordinates.
- **Spike streaming and origin shifting with a dummy world** before content depends on them.
- **Procedural variation uses explicit seeds.** Keep generation separate from placement data.

## 1.7 Audio
- **Fix the bus layout early.** Duck music under key effects and randomise footstep pitch and volume.
- **Seamless loops, RPM-layered engines, Ogg for music and ambience.**
- **Set loudness targets and keep to them** (proposed: effect peaks around −3 dBFS, music about −18 LUFS).
- **Test Web audio every milestone** (sample-mode limits).

## 1.8 Source control, CI, release
- **One logical change per commit.** A branch per work package, CI on every push, a tag at each gate.
- **Ignore `.godot/` and `*.translation`; commit `.uid` and `.import` files.** In Godot 4.1+, `export_presets.cfg` no longer holds credentials. Keep signing keys and certificates out of the repo anyway and use CI secrets (docs).
- **Set up Git LFS before the first binary commit** (docs). Godot's sample `.gitattributes` tracks most binary types, including `.glb`, `.png` and `.ogg`. GitHub's free LFS quota is small, so track only heavy files (`.blend`, `.psd`, `.kra`, `.wav`, large textures) or use a host with more quota (proposed).
- **Back up `source_art` separately** (Time Machine or an external disk).
- **Pin Godot and addon versions** in the README and CI. Read release notes first and upgrade only between phases.
- **Keep `CREDITS.md` current** and audit licences at every gate.

## 1.9 Testing and QA
- **Layers:** logic unit tests, bot-drive and smoke scenes, performance runs on fixed camera paths, then human playtests.
- **Shader errors only show in windowed runs and Web builds.** Headless runs use a dummy renderer, so include a windowed smoke run in your checklist.
- **Playtests:** watch silently, ask 3 questions and record the screen. Cover:
  - a fresh profile and a corrupted save
  - keyboard and gamepad
  - the weakest machine
  - Chrome and Firefox
- **Triage order:** crash or data loss, then broken progression, then feel, then cosmetic.

## 1.10 Comfort, security, privacy
- **Offer FOV, camera-shake and motion-reduction options** from the first playable build.
- **No secrets in the repo.** Telemetry is off by default, and the Web demo stores only local saves.

# Part 2: Using AI without wasting usage

## 2.1 Where usage goes
Every request re-sends the always-on instructions, attached files, chat history and your prompt. In agent mode it also re-sends tool results. Cost grows with:
- long chats
- big attachments
- long always-on text
- agent tool loops
- long outputs

Depending on your plan, usage is counted in tokens or in requests. Heavier models and agent mode often count more. The rules below cut both.

## 2.2 Principles
1. Stable knowledge lives in files, not in chat.
2. One task, one chat, one acceptance test.
3. Give the smallest context that makes the task unambiguous.
4. Ask for the smallest output that solves it: diffs, not rewrites.
5. Verify by running, and iterate on evidence.
6. Escalate model or mode deliberately.

## 2.3 One-time setup (VS Code customization)
Do this first in Phase 0 and every later prompt gets shorter. Say "start" and I'll create these files.

| File | Location | Role |
|---|---|---|
| Always-on rules | `.github/copilot-instructions.md` or `AGENTS.md` (pick one, not both) | At most about 150 words; sent with every request |
| Scoped rules | `.github/instructions/*.instructions.md` | Loaded when you create or edit matching files |
| Task prompts | `.github/prompts/*.prompt.md` | One task per file, run with `/name` |
| User-level copies | `~/Library/Application Support/Code/User/prompts/` | Work in any workspace; roam with Settings Sync |
| Reference docs | `docs/STYLE_BIBLE.md`, `BUDGETS.md`, `DECISIONS.md`, `ROADMAP.md` | Linked, read only when needed |

Rules (VS Code docs):
- Link to docs instead of copying them into instruction files.
- Give each scoped file a keyword-rich `description` ("Use when…") and a narrow `applyTo`. Never use `applyTo: "**"`, because it is injected into every request.
- Keep one concern per instruction file and one task per prompt file. Prompts reference instruction files rather than repeating them.
- Quote `description` values that contain colons, or the frontmatter fails silently.
- Optional: a hook that runs `gdformat` after edits, so formatting costs no tokens.

**Always-on file ("MCB-lite", about 120 words):**
```markdown
# {{GAME_NAME}} rules
- Godot 4.8, typed GDScript only. Compatibility renderer everywhere (Web must stay possible): no normal/roughness buffer, volumetric fog, TAA/FXAA/SMAA or CompositorEffects; MSAA only.
- Jolt physics. Vehicles: custom raycast-wheel RigidBody3D + VehicleConfig resources, never VehicleBody3D.
- Style, budgets, decisions: docs/STYLE_BIBLE.md, docs/BUDGETS.md, docs/DECISIONS.md.
- Conventions: snake_case files/vars, PascalCase classes; @export tunables; signals up, calls down; no long node paths; physics in _physics_process; no per-frame allocations; Web-safe (no threads, no procedural audio).
- Godot 4 API only: @export, @onready, await, signal.connect(callable), instantiate(), CharacterBody3D.velocity + move_and_slide(), Node3D/MeshInstance3D, source_color, randf_range.
- Output: minimal diffs, no recap, state assumptions, give test steps. Do not run builds, tests or exports unless asked.
```

**Scoped instruction file:**
```markdown
---
description: "Use when writing or editing GDScript: typing, naming, signals, performance rules for Godot 4.8."
applyTo: "**/*.gd"
---
- Type every variable, parameter and return. @export for tunables, @onready for node refs.
- Signals up, calls down; past-tense signal names; no get_node chains (use %Unique names or exported NodePaths).
- Physics in _physics_process; cache lookups; no allocations in hot paths.
- Resources for data; never mutate shared resources, duplicate() instead.
```

**Prompt file** (`<...>` marks the model names to fill in from your model list):
```markdown
---
description: "Phase 2 P2-B: build VehicleBase, Wheel and VehicleConfig (raycast-wheel vehicle on RigidBody3D)."
agent: "agent"
model: ['<strongest model>', '<fallback model>']
argument-hint: "slice number or extra constraints"
---
Follow [project rules](../copilot-instructions.md) and [vehicle rules](../instructions/vehicles.instructions.md).
TASK P2-B: <body of P2-B from the plan, without the context block>
Work in slices. Stop after each slice and wait.
```

**First prompt to run in Phase 0 (P0-0):**
```text
TASK P0-0: Set up AI context files. No gameplay code.
Create .github/copilot-instructions.md (MCB-lite, max 150 words), .github/instructions/{gdscript,shaders,vehicles,assets}.instructions.md (keyword-rich description, narrow applyTo, max 40 lines each), and one .github/prompts/<id>.prompt.md per task in the plan (one task per file; description, agent, model fallback; link to instruction files instead of repeating them). Link docs instead of copying them. No applyTo "**".
Acceptance: in a fresh chat, running /p2-b with one file attached loads the right rules and nothing else.
```

## 2.4 Per-task workflow
1. Pick the task ID and gate. Write a 3-line brief: goal, constraint delta, acceptance test.
2. Choose the mode and model (§2.7).
3. Attach only what's needed: one file, a selection or a line range. Check what chat auto-attaches (such as the active file) before sending.
4. State the output format: "unified diff only, no recap, at most 5 explanation bullets".
5. For anything multi-file, ask for a 5–8 bullet plan first (Plan mode). Edit it, then implement one slice at a time with a stop condition.
6. Run it. Paste only the relevant 10–30 lines of error, or a telemetry summary.
7. **Three strikes.** After two failed attempts, stop. Start a fresh chat with the handoff note (§2.8), escalate the model, or read the docs.
8. When it works: read the diff, commit, log decisions, close the chat.

## 2.5 Token-saving rules

**Input**
- Reference, don't paste: "follow docs/STYLE_BIBLE.md §5.1".
- Send the function, its signature and the error, not the whole file.
- Never attach `.godot/`, `build/`, logs, `.import` files or large `.tscn` files.
- Crop screenshots and send 1–3, not 18.
- Use imperative bullets. Skip pleasantries and backstory.
- Start a new chat when the topic changes or the AI starts forgetting or contradicting itself.

**Output**
- Ask for diffs or changed functions only, and cap explanations.
- For long outputs (Blender scripts, big shaders), ask for a skeleton first.
- Ask for one deliverable per response.

**Process**
- Use deterministic tools for deterministic jobs: formatters, linters, find/replace, editor renames, Blender scripts.
- Look up API details in Godot's built-in docs (F1) before asking.
- Batch related micro-edits, but never unrelated tasks.
- Give a failing test or exact repro instead of a description.
- Edit big `.tscn` files in the Godot editor. Ask the AI for scripts and small scenes only.
- When the same mistake happens twice (for example Godot 3 APIs), add it once to the instruction files, not to every prompt.

**Modes**
- Don't use agent mode for Q&A. It makes many tool calls and re-reads files.
- Limit tools: "Do not run builds, exports or tests; I will."
- Set stop conditions: "If more than 3 files need changes, stop and ask."

## 2.6 Quality rules
- Always state versions and constraints: Godot 4.8, Compatibility renderer, Web-safe, typed GDScript.
- Keep the Godot 3-versus-4 API list in the always-on file. It is the biggest source of wrong code.
- Ask for assumptions and unknowns. For any API the AI is unsure of, require the Godot class page name so you can verify it.
- Require "how to test and the expected result" every time.
- For physics, streaming and save code, ask for failure modes and edge cases. Then run a second-pass review in a fresh chat (prompt X-6).
- For physics tuning, give data (a telemetry summary plus the target behaviour) and ask for one parameter change with a predicted effect.
- For visuals, give a screenshot, the reference and the style-bible rule. Ask for specific uniform changes, not a rewrite.
- Paste one good existing script (60 lines or fewer) as the style example.
- State what not to do: no new dependencies, no refactors outside scope, no API renames.
- Read every diff and run it before committing.
- Never paste secrets into prompts, and check the licence of any suggested asset or snippet.

## 2.7 Mode and model by task (proposed)

| Task | Mode | Model tier | Prompt IDs |
|---|---|---|---|
| Boilerplate, UI, settings, docs, tests, renames | Agent | Fast and cheap | P0-A, P0-B, P1-D, P3-C, P7-A, X-8 |
| Shaders, terrain and foliage setup, audio systems | Agent | Mid | P0-D, P1-B, P2-E, P5-B |
| Core vehicle physics, bike balance, streaming and origin shifting, trailer, save migrations | Plan, then Agent | Strongest | P2-B, P2-C, P4-C, P5-C |
| Diagnosis, reviews, gate decisions | Ask, in a fresh chat | Strongest | X-5, X-6, X-7 |
| Quick concept questions | Ask | Fast | n/a |
| No AI | n/a | n/a | licence checks, profiling, scene wiring in the editor |

## 2.8 Templates

**Micro-prompt** (when instruction files are set up):
```text
Goal: <one sentence>
Files: <paths or attached selection>
Do: <2-5 bullets>
Don't: <2-3 bullets>
Output: <diff only | full file | plan only>; max 5 explanation bullets
Done when: <observable test>
```

**Handoff note** (to start a fresh chat):
```text
State: <what exists, with paths>
Done: <last accepted change>
Problem: <one symptom + repro + the 10-30 relevant lines>
Tried: <2 bullets>
Next: <the single ask>
```

## 2.9 Portability across tools
- Keep one source of truth in the repo: instruction files and docs. Prompt IDs stay the same everywhere.
- If you use more than one assistant, make `AGENTS.md` the shared always-on file. Give tool-specific files (for example Claude Code's `CLAUDE.md`) a 2-line pointer, and check each tool's docs for import syntax.
- For tools without instruction-file support, paste MCB-lite once per chat, not the long Master Context Block.

## 2.10 Track what works
- Keep a tiny log: prompt ID, model and mode, attempts, outcome. Rewrite or slice smaller any prompt that needs more than 2 attempts.
- Add a "known pitfalls" bullet to the right instruction file whenever the same mistake occurs twice.

Say "start Phase 0" and I'll set up the AI context files (P0-0) first, then run P0-A to P0-F.
