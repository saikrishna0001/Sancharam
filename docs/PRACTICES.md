# Sancharam: Practices and New-Mac Addendum (v1.1)

Companion to `PLAN.md` and `PROMPTS.md`. Items marked "(docs)" were checked against the Godot 4.8 docs or VS Code's customization reference. "(proposed)" marks recommendations.

Contents:

- Part 1: Game development best practices
- Part 2: Using AI without wasting usage
- Part 3: Addendum for starting on a different Mac

---

# Part 1: Game development best practices

## 1.1 Process and scope

- **Grey-box first.** Prove the fun with primitives and palette materials, then swap in final art.
- **Vertical slice before breadth.** Introduce one new risk at a time. A new addon, a new physics feature and new art should never land together.
- **Timebox every spike.** Decide the stop condition before you start, log the result, and drop what misses its gate.
- **Keep a weekly playable build,** even a rough one. Playtest early with fresh eyes.
- **Limit work in progress** to 1-2 work packages. New ideas go to a parking-lot list, not the roadmap.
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
- **Organise by feature.** Keep assets next to the scene that uses them. Shared items go in `shared/`, third-party code in `addons/`. Use lowercase `snake_case` for every file and folder (macOS and Windows are case-insensitive, but Linux CI and Godot's PCK are case-sensitive). Use `PascalCase` for node names. Put an empty `.gdignore` in folders Godot shouldn't import (`source_art/`, `reference/`, `build/`); ignored folders can't be loaded with `load()` or `preload()`.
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
- **Sanity-check realism with a few numbers** (0-100 km/h time, braking distance, lateral g). Then tune for fun.
- **Start at 60 Hz physics.** Move to 120 Hz only if feel demands it and the budget allows (proposed).

## 1.4 Art pipeline

- **The style bible is law.** Every new asset passes a side-by-side check in the look-dev scene before entering the world.
- **Palette-locked materials, global style uniforms, few shaders.**
- **Modular grid and fixed pivots for kits.** Put one human-scale reference model in every Blender file.
- **Import `.glb` with LOD generation on.** No embedded textures.
- **Restyle CC0 assets before use,** and log the credit when you download them.
- **Pick one outline method.** Hull outlines need smoothed normals. Decide hull versus depth-edge in spike S3 and don't mix them.
- **Fictional brands only.** No real vehicle makes, logos or plates.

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

- **Build the gameplay spine first** (the main road). Add a point of interest every 30-60 s of riding, about 0.8-1.7 km at 100 km/h (proposed). Alternate open vistas, tight forest and villages.
- **Use soft boundaries** (sea, cliffs, fog), never invisible walls.
- **Tile the world and stream on demand.** Shift the origin to keep play near `(0,0,0)` (docs). Save positions as region id plus local coordinates.
- **Spike streaming and origin shifting with a dummy world** before content depends on them.
- **Procedural variation uses explicit seeds.** Keep generation separate from placement data.

## 1.7 Audio

- **Fix the bus layout early.** Duck music under key effects and randomise footstep pitch and volume.
- **Seamless loops, RPM-layered engines, Ogg for music and ambience.**
- **Set loudness targets and keep to them** (proposed: effect peaks around -3 dBFS, music about -18 LUFS).
- **Test Web audio every milestone** (sample-mode limits).

## 1.8 Source control, CI, release

- **One logical change per commit.** A branch per work package, CI on version tags and pull requests, a tag at each gate.
- **Ignore `.godot/` and `*.translation`; commit `.uid` and `.import` files.** In Godot 4.1+, `export_presets.cfg` no longer holds credentials. Keep signing keys and certificates out of the repo anyway and use CI secrets (docs).
- **Set up Git LFS before the first binary commit** (docs). Godot's sample `.gitattributes` tracks most binary types, including `.glb`, `.png` and `.ogg`. GitHub's free LFS quota is small, so track only heavy files (`.blend`, `.psd`, `.kra`, `.wav`, large textures) or use a host with a bigger quota (proposed).
- **Mind CI cost.** Private repos have limited free Actions minutes and LFS bandwidth (check your plan), and the godot-ci template checks out with `lfs: true` in every job. Run full exports on tags and pull requests, and only a quick import/smoke check on normal pushes (proposed).
- **Back up `source_art` separately** (Time Machine or an external disk).
- **Pin Godot and addon versions** in the README, `docs/DECISIONS.md` and CI. Read release notes first and upgrade only between phases.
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

---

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

Do this first in Phase 0 (prompt P0-0 in `PROMPTS.md`) and every later prompt gets shorter.

| File              | Location                                                                  | Role                                                                                        |
| ----------------- | ------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| Always-on rules   | `.github/copilot-instructions.md` or `AGENTS.md` (pick one, not both) | MCB-lite (see `PROMPTS.md` section 0.1); at most about 150 words; sent with every request |
| Scoped rules      | `.github/instructions/*.instructions.md`                                | Loaded when you create or edit matching files                                               |
| Task prompts      | `.github/prompts/*.prompt.md`                                           | One task each, run with `/name`                                                           |
| User-level copies | `~/Library/Application Support/Code/User/prompts/`                      | Work in any workspace; roam with Settings Sync                                              |
| Reference docs    | `docs/STYLE_BIBLE.md`, `BUDGETS.md`, `DECISIONS.md`, `ROADMAP.md` | Linked, read only when needed                                                               |

Rules (VS Code docs):

- Link to docs instead of copying them into instruction files.
- Give each scoped file a keyword-rich `description` ("Use when...") and a narrow `applyTo`. Never use `applyTo: "**"`, because it is injected into every request.
- Keep one concern per instruction file and one task per prompt file. Prompts reference instruction files rather than repeating them.
- Quote `description` values that contain colons, or the frontmatter fails silently.
- Create prompt files just in time: Phase 0 prompts now, later phases when each phase starts.
- Optional: a hook that runs `gdformat` after edits, so formatting costs no tokens.

**Scoped instruction file example:**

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

**Prompt file example** (`<...>` marks the model names to fill in from your model list):

```markdown
---
description: "Phase 2 P2-B: build VehicleBase, Wheel and VehicleConfig (raycast-wheel vehicle on RigidBody3D)."
agent: "agent"
model: ['<strongest model>', '<fallback model>']
argument-hint: "slice number or extra constraints"
---
Follow [project rules](../copilot-instructions.md) and [vehicle rules](../instructions/vehicles.instructions.md).
TASK P2-B: <body of P2-B from docs/PROMPTS.md, without the context block>
Work in slices. Stop after each slice and wait.
```

## 2.4 Per-task workflow

1. Pick the task ID and gate. Write a 3-line brief: goal, constraint delta, acceptance test.
2. Choose the mode and model (section 2.7).
3. Attach only what's needed: one file, a selection or a line range. Check what chat auto-attaches (such as the active file) before sending.
4. State the output format: "unified diff only, no recap, at most 5 explanation bullets".
5. For anything multi-file, ask for a 5-8 bullet plan first (Plan mode). Edit it, then implement one slice at a time with a stop condition.
6. Run it. Paste only the relevant 10-30 lines of error, or a telemetry summary.
7. **Three strikes.** After two failed attempts, stop. Start a fresh chat with the handoff note (`PROMPTS.md` section 0.4), escalate the model, or read the docs.
8. When it works: read the diff, commit, log decisions, close the chat.

## 2.5 Token-saving rules

**Input**

- Reference, don't paste: "follow docs/STYLE_BIBLE.md section 5.1".
- Send the function, its signature and the error, not the whole file.
- Never attach `.godot/`, `build/`, logs, `.import` files or large `.tscn` files.
- Crop screenshots and send 1-3, not 18.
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
- Copy long documents (like this plan) by hand; don't have the AI retype them.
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

| Task                                                                                        | Mode                 | Model tier     | Prompt IDs                                            |
| ------------------------------------------------------------------------------------------- | -------------------- | -------------- | ----------------------------------------------------- |
| Boilerplate, UI, settings, docs, tests, renames                                             | Agent                | Fast and cheap | P0-A, P0-B, P1-D, P3-C, P7-A, X-8                     |
| Shaders, terrain and foliage setup, audio systems                                           | Agent                | Mid            | P0-D, P1-B, P2-E, P5-B                                |
| Core vehicle physics, bike balance, streaming and origin shifting, trailer, save migrations | Plan, then Agent     | Strongest      | P2-B, P2-C, P4-C, P5-C                                |
| Diagnosis, reviews, gate decisions                                                          | Ask, in a fresh chat | Strongest      | X-5, X-6, X-7                                         |
| Quick concept questions                                                                     | Ask                  | Fast           | n/a                                                   |
| No AI                                                                                       | n/a                  | n/a            | licence checks, profiling, scene wiring in the editor |

## 2.8 Portability across tools

- Keep one source of truth in the repo: instruction files and docs. Prompt IDs stay the same everywhere.
- If you use more than one assistant, make `AGENTS.md` the shared always-on file. Give tool-specific files (for example Claude Code's `CLAUDE.md`) a 2-line pointer, and check each tool's docs for import syntax.
- For tools without instruction-file support, paste MCB-lite once per chat, not the long Master Context Block.

## 2.9 Track what works

- Keep a tiny log: prompt ID, model and mode, attempts, outcome. Rewrite or slice smaller any prompt that needs more than 2 attempts.
- Add a "known pitfalls" bullet to the right instruction file whenever the same mistake occurs twice.

---

# Part 3: Addendum for starting on a different Mac

## 3.1 The failed `git clone` (exit 128)

128 is git's generic "fatal" code. The line printed just above it says which cause applies.

| Message                                                               | Cause                                                                                                                                          | Fix                                                                                                                                |
| --------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- |
| `Unable to read current working directory`                          | The shell's folder was deleted or never existed (`AWS_CLI/Sancharam` does not exist on disk)                                                 | `cd ~`, then clone into a real folder such as `~/Projects/Sancharam`                                                           |
| `Repository not found`                                              | The repo doesn't exist yet, the name is wrong, or it is private and you aren't signed in as the owner (GitHub shows the same message for both) | Create it (private) at github.com/new, or run `gh auth login` then `gh repo create saikrishna0001/Sancharam --private --clone` |
| `could not read Username` or `Authentication failed`              | HTTPS needs a token or `gh` login, not a password                                                                                            | `gh auth login`, or use an SSH key                                                                                               |
| `Repository not found` although the repo exists                     | A cached credential for another GitHub account (for example a work one) is being used                                                          | Delete the `github.com` entry in Keychain Access, then sign in with the personal account                                         |
| `Could not resolve host` or `SSL certificate problem`             | Network, proxy or TLS inspection on this machine                                                                                               | Try the other Mac or network                                                                                                       |
| `destination path ... already exists and is not an empty directory` | The target folder isn't empty                                                                                                                  | Clone into a new folder                                                                                                            |

- Cloning an empty repo succeeds with a warning.
- Don't clone inside another repo or workspace such as `AWS_CLI`. Use `~/Projects/Sancharam` on the new Mac.

## 3.2 What to carry to the other Mac

- **These three files.** They live in `AWS_CLI/docs/` for now: `PLAN.md`, `PROMPTS.md`, `PRACTICES.md`. Copy the whole `docs` folder to the new Mac with AirDrop, a USB drive, or your private GitHub repo. Don't use employer-managed OneDrive or email. Delete the copy in `AWS_CLI` afterwards if you don't want it there.
- **Your 18 reference screenshots.** Put them in a local `reference/` folder that is git-ignored and has an empty `.gdignore`. They come from commercial games, so never publish them.
- **Nothing else transfers.** Chat history and assistant notes stay on this Mac.
- **Keep the game separate from work.** Use personal accounts and hardware, and put no work credentials, repos or data in prompts or in the game repo. If either Mac is employer-managed, check your side-project and IP policy.

## 3.3 Day-0 runbook for the other Mac

**1. Check the machine.**

- Run `uname -m` and `sw_vers -productVersion`.
- Godot 4.8 editor minimums (docs):
  - Apple Silicon needs macOS 13.
  - Intel needs macOS 11 for the Compatibility renderer, which this project uses.
  - RAM is 4 GB minimum and 8 GB recommended.
- Keep at least 20 GB free (proposed). The export templates download is about 1.26 GB.

**2. Install the tools.** Install Xcode Command Line Tools with `xcode-select --install`, and Homebrew from brew.sh. Then:

```bash
brew install git git-lfs gh
brew install --cask godot blender visual-studio-code
git lfs install
git config --global user.name "<your name>"
git config --global user.email "<your personal email>"
gh auth login
```

If you download Godot manually instead, pick the arm64 or x86_64 editor build to match the CPU. Exported games are Universal 2 and run on both.

**3. Install export templates** in Godot: Editor > Manage Export Templates. They must match 4.8.x exactly.

**4. Set up VS Code.**

- Sign in with your personal GitHub account (for Copilot and Settings Sync).
- Install Godot Tools (`geequlim.godot-tools`) and the Copilot extensions.
- Set `godotTools.editorPath.godot4` to `/Applications/Godot.app/Contents/MacOS/Godot`.
- In Godot's Editor Settings (these are per machine, so repeat on every Mac):
  - Text Editor > External: use the external editor, exec path `/Applications/Visual Studio Code.app/Contents/MacOS/Electron`, flags `{project} --goto {file}:{line}:{col}`.
  - Enable Auto Reload Scripts on External Change, Save on Focus Loss and Import Resources When Unfocused.

**5. Clone outside any other repo**, with LFS installed first:

```bash
gh repo clone saikrishna0001/Sancharam ~/Projects/Sancharam
```

**6. Verify:**

```bash
uname -m; sw_vers -productVersion; df -h ~ | tail -1
git --version; git lfs version; gh auth status
/Applications/Godot.app/Contents/MacOS/Godot --version
code --version
/Applications/Blender.app/Contents/MacOS/Blender --version | head -1
python3 --version
```

If `code` isn't found, run "Shell Command: Install 'code' command in PATH" from the VS Code command palette.

**7. Gatekeeper.** If macOS blocks a downloaded app or the Terrain3D binaries, right-click > Open. Terrain3D's docs give an `xattr -dr com.apple.quarantine` fix for its binaries.

## 3.4 Plan v1.1 additions (already applied in `PLAN.md` and `PROMPTS.md`)

- **D-12 Name, licence, distribution.** Check that "Sancharam" is free on itch.io, Steam, app stores, domains and trademark databases before building an audience. Decide your code licence and free versus paid. Keep the repo private until the X-7 licence audit passes.
- **D-13 Fictional brands only.** No real vehicle makes, models, logos, licence plates, radio brands or music.
- **D-14 Version pins.** Record the exact Godot patch version and addon commits in `docs/DECISIONS.md`, and use the same on every Mac and in CI. In spike S1, re-check Terrain3D v1.1.0 against 4.8. Sky3D v2.1 predates 4.8, and its `main` branch has a 4.8 initialization fix, so pin a commit after it.
- **File naming (docs).** Lowercase `snake_case` for every file and folder Godot loads. macOS and Windows are case-insensitive by default, while Linux and Godot's PCK are case-sensitive, so a wrong-case path works on your Mac and breaks Linux CI and Web exports. Root docs such as `README.md` are fine. As a check, `git ls-files | grep -E '[A-Z]'` should list only root docs.
- **Layout (docs).** Assets live next to the scene that uses them; shared items in `shared/`; third-party in `addons/`; empty `.gdignore` in `source_art/`, `reference/` and `build/`.
- **macOS export (docs).** Universal 2 `.app`; ZIP from any host, DMG only from macOS. Bundle ID uses only letters, digits, hyphens and periods (no underscores). Without a Developer ID certificate, set Codesign to "Built-in (ad-hoc only)" and Notarization to "Disabled", and enable the "Disable Library Validation" entitlement (needed for GDExtensions such as Terrain3D and for ad-hoc signing). Apps downloaded by other people still hit Gatekeeper; real signing and notarisation need a paid Apple Developer ID.
- **CI cost control (proposed).** Run full 4-platform exports on version tags and pull requests; only an import/smoke check on normal pushes. Keep LFS-tracked files few.
- **Hardware baselines (proposed).** Record each Mac's chip, RAM, macOS version and display in `docs/BUDGETS.md`. Use the weaker Mac as the performance baseline. Profile plugged in, at a fixed window size and render scale. Add a simple render-scale option by Phase 3.
- **Localisation.** If you plan Telugu, Hindi or other UI languages, choose OFL fonts that cover those scripts now and test text rendering (including Web) in Phase 1. Otherwise defer.
- **AI account.** Sign in to Copilot with the personal account on the new Mac and check its usage limits and model list.
- **Optional regional flavour.** The name means journey or travel. If you want regional landscapes and fictional local-style vehicles as a differentiator, add them as biome and vehicle content later. The plan structure doesn't change.

## 3.5 First session on the new Mac

1. Bootstrap and verify (section 3.3).
2. Clone the repo to `~/Projects/Sancharam` and run `git lfs install` first.
3. Copy the three docs into the repo's `docs/` folder by hand.
4. Open the folder in VS Code and sign in to Copilot.
5. Run P0-0, then P0-A to P0-F in order. Use one chat per task, commit after each, and push.
6. Run X-7 as the gate review and tag `v0.0`.

The new Mac is ready when the verify block prints every version, `gh auth status` shows the personal account, Godot opens with templates installed, and the repo is cloned outside any other repo.
