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

## Controls

Main scene (`scenes/main/main.tscn`, the 1 km valley, runs with F5), the earlier country road world (`scenes/main/country_road.tscn`) and the walk test arena (`scenes/test_arena/walk_test.tscn`):

| Keyboard / mouse | Gamepad | Action |
| --- | --- | --- |
| W A S D or arrow keys | Left stick | Walk (stick: gentle push = slower) |
| Hold Shift | Click left stick or LB | Run |
| Space | A | Jump |
| E | X | Interact (placeholder pose for now) |
| F | Y | Get on the motorbike (next to the start) or into the pickup (by the barn) when the prompt shows; F again to get off (below 12 km/h). While riding, the Vehicle Lab keys below apply, including V for the camera views |
| Mouse | Right stick | Orbit camera |
| Mouse wheel | D-pad up / down | Zoom camera |
| Esc | Start | Pause menu over the blurred game: resume, save (closes the menu, shows GAME SAVED), load, settings (master volume, music, screen, render scale, vsync), quit (asks first). Up/down picks a row, left/right or the sliders change it; B / Esc goes back |
| T | D-pad right | Next time of day (dawn, noon, golden hour, night; valley only) |
| F3 | | Debug overlay (shows the clock) |
| F12 | | Save screenshot to `user://screenshots/` |

Vehicle test grounds in the valley: a flat dirt pad just west of the path, north of the start (about 40 m from the bike; x 5 to 47, z 86 to 146). Five lanes run north from lane posts with coloured caps: rough washboard road (yellow), rocky road (grey), water crossing (teal), snow patch (white), then sand and a mud patch (red). (Wheel dust and splashes are off for now, D-52.)

Look-dev scene (`scenes/look_dev/look_dev.tscn`, F6 when open): left-drag orbits, wheel zooms.

Vehicle Lab (`vehicles/test_lab/vehicle_lab.tscn`, open it and press F6): ride the motorbike (or drive the pickup, Tab) round the test arena.

| Keyboard / mouse | Gamepad | Action |
| --- | --- | --- |
| W / S or up / down | RT / LT | Throttle / brake; hold brake when stopped to reverse (on the bike the rider walks it back with both feet) |
| A / D or left / right | Left stick | Steer |
| Space | B | Handbrake: locks the rear wheels (stops on its own; with steering the rear swings round) |
| L | Click right stick | Headlights: low beam, high beam (throws further), off. Each headlight throws its own beam (two on the pickup); the bike's turns with the bars. They come on by themselves when you get on (or drive on) after dark, never by day; getting off turns them and the indicators off. Tail lamps are always lit and brighten when braking |
| Shift+A / Shift+D (or Shift+Left / Shift+Right) | LB / RB | Left / right indicator, front and rear (again to cancel; it also cancels itself after the turn) |
| P | D-pad up | Parking / hazard lights (all indicators flash) |
| R | D-pad left | Reset the vehicle upright (also automatic after 3 s upside down) |
| Mouse | Right stick | Look around (chase and first-person views; swings back after a moment) |
| V | Back / View | Next camera view, in a loop: chase (default), right side, front, left side (the camera swings round the vehicle between these four), first person (over the bars on the bike; behind the steering wheel and dashboard in the pickup), cinematic (cuts every 4.5 to 7 s between a drone orbit, a roadside pass-by, a low chase, a crossing three-quarter, a wheel-level and an overhead shot), then chase again. The name shows briefly at the top. Reversing turns any view to the front view (looking back over the vehicle) until you drive forward or stop |
| Tab | D-pad down | Lab only: switch between the bike and the pickup |
| F4 | | Wheel rays and tyre forces overlay |

Lab lanes from the start (facing north): the straight at x = 0, the 140 km/h lane at x = 14, slopes at x = 40, the jump at x = 80, mud/sand/ice at x = 150, grip pads for every surface (asphalt, grass, dirt, gravel, mud; then sand, snow, water, ice further north) at x = 200 to 320; bumps (x = -40), kerbs (x = -60) and slalom cones (x = -100) to the west. Start at a lane with `-- --spawn=<straight|high_speed|slope|bumps|kerbs|jump|slalom|surfaces|figure_eight|reverse>`. Drive harness: `$GODOT --headless --path . --fixed-fps 60 res://vehicles/test_lab/vehicle_lab.tscn -- --vehicle=bike --drive-test` (or `--vehicle=pickup`, `--drive-test=slope,jump`, `--drive-test=grip` for the braking and cornering matrix on every surface, `--drive-test=suspension` for squat, dive and body roll, or `--drive-test=handbrake,handbrake_turn`); telemetry CSV goes to `user://telemetry/<vehicle>_<scenario>.csv`. Add `--shot=<png> --shot-at=<s>` (not headless) for a picture mid-run, and `--view=right` (or `left`, `front`, `inside`, `cinematic`) to choose the camera. Ride test in the valley (get on, ride, get off, save/load, both vehicles; also the feet when walking the bike back, the head turning into the bars and both cameras at their lowest angle staying above the ground): `$GODOT --path . scenes/main/main.tscn -- --ride-test` (add `--shots=<dir>` for screenshots). Course test on the test grounds (each vehicle down every lane): `$GODOT --path . scenes/main/main.tscn -- --course-test` (also takes `--shots=<dir>`). Handling (full-lock turns at 30/60/90 km/h: turn-in time, left-to-right time, cornering g, rear slip): `--drive-test=handling`. Motion blur at speed is on by default (pause menu > Settings > MOTION BLUR); `-- --motion-blur=off` turns it off for one run, and `--gpu-time` with `--drive-test` prints the mean GPU frame time above 50 km/h.

Lamp shots in the valley: `-- --shot=<png> --preset=night --lights=<low|high> --indicate=<left|right|hazard> --brake-lights` (also with `--ride-test --shots=<dir>`).

Command-line checks (after `--`): `--walk-test`, `--climb-test --spawn=<x>,<z>`, `--bench=<s>`, `--shot=<png>`, `--max-fps=<n>`; unit tests: `$GODOT --headless --path . -s tests/run_tests.gd`. Input actions are defined in `tools/setup_input.gd`.

Saves: `user://saves/slot_0.json` (with a `.bak` of the previous save); settings: `user://settings.cfg`. On macOS `user://` is `~/Library/Application Support/Godot/app_userdata/Sancharam/`.

Sound: footsteps follow the ground, wind and birds by day, crickets at night, and a quiet music loop. Volumes are saved in `user://settings.cfg` (Master and Music in the pause menu settings). Rebuild sounds: `Blender -b --factory-startup --python source_art/audio/build_ambience.py`, then `$GODOT --headless --path . -s tools/build_audio_sets.gd`.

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
