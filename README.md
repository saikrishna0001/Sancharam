# Sancharam

A relaxed open-world travel game with a low-poly, realistically lit look (working title, see D-12). Walk or ride a motorbike, later a car, bus, truck and trailer, through varied climates. Built with Godot 4.8 and GDScript.

Status: **Phase 0: foundation, look-dev, spikes.** See [ROADMAP.md](ROADMAP.md) and [docs/PLAN.md](docs/PLAN.md).

## Setup (macOS)

Full runbook: [docs/PRACTICES.md](docs/PRACTICES.md) part 3.

1. Install **Godot 4.8-stable** (pinned; see [docs/DECISIONS.md](docs/DECISIONS.md)) at `/Applications/Godot.app`, plus the matching 4.8 export templates (Editor > Manage Export Templates).
2. Install **Git LFS** (see [docs/TOOLS.md](docs/TOOLS.md)) and run `git lfs install` once, before committing any `.blend`, `.kra`, `.psd`, `.wav`, `.flac`, `.exr` or `.hdr`.
3. Open the folder in **VS Code** and install the recommended extensions (Godot Tools). The Godot path is set in `.vscode/settings.json`.
4. Open `project.godot` in Godot once so it imports the project, then press **F5** in VS Code ("Run project") or in the editor.

Command line:

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
$GODOT --headless --path . --import             # import / smoke check
$GODOT --path . -- --shot=build/look_dev.png    # render the look-dev scene to a PNG and quit
```

## Controls (look-dev scene)

| Input | Action |
| --- | --- |
| Left mouse drag | Orbit camera |
| Mouse wheel | Zoom |
| F3 | Debug overlay |
| F12 | Save screenshot to `user://screenshots/` |

How to run builds and give feedback: [docs/PLAYTEST.md](docs/PLAYTEST.md).

## Project layout

Feature folders, assets next to the scene that uses them; see [docs/PLAN.md](docs/PLAN.md) section 6.1. All files Godot loads are lowercase `snake_case`.

## Docs

- [docs/PLAN.md](docs/PLAN.md): master plan, decisions, roadmap, budgets
- [docs/PROMPTS.md](docs/PROMPTS.md): prompt library
- [docs/PRACTICES.md](docs/PRACTICES.md): practices and new-Mac runbook
- [docs/STYLE_BIBLE.md](docs/STYLE_BIBLE.md), [docs/BUDGETS.md](docs/BUDGETS.md), [docs/DECISIONS.md](docs/DECISIONS.md)
- [docs/REFERENCES.md](docs/REFERENCES.md): art reference packs and the Blender asset build list
- [docs/TRACKING.md](docs/TRACKING.md): progress per phase and every build test result
- [docs/PLAYTEST.md](docs/PLAYTEST.md): how to run each build and give feedback
- [docs/TOOLS.md](docs/TOOLS.md): everything installed and what it is for
- [docs/EXPORTING.md](docs/EXPORTING.md): export presets and CI
- [CREDITS.md](CREDITS.md): every third-party asset and its licence
- [AGENTS.md](AGENTS.md): always-on rules for AI assistants
