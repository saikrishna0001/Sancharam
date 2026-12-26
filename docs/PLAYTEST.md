# How to run each build and give feedback

You can test everything on your own Mac. There are three ways to run a build; pick whichever is easiest.

## A. In the Godot editor (best for quick looks)

1. `git checkout dev && git pull` in `~/Sancharam/Sancharam` (or wherever the repo is).
2. Open `/Applications/Godot.app`, click **Import**, choose the repo's `project.godot`, then **Import & Edit**. The first import takes a minute.
3. Press **F5** (or the ▶ button, top right) to run the game. Press **F6** to run only the scene you have open.
4. Close the game window (or press **Esc** then quit, once menus exist) to stop.

## B. From VS Code

Open the repo folder in VS Code (the Godot Tools extension is installed), open the Run and Debug panel, pick **Run project**, and press **F5**. The first time, also open the project once in the Godot editor (step A2) so it is imported.

## C. As a real macOS app (what players get)

From the repo folder in Terminal:

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
$GODOT --headless --path . --export-release "macOS" build/macos/sancharam.zip
cd build/macos && ditto -x -k sancharam.zip . && open Sancharam.app
```

Or download the `sancharam-macos` artifact from a pull-request or tag run in the GitHub Actions tab. Apps downloaded from the internet are blocked by Gatekeeper: right-click `Sancharam.app` > Open, or run `xattr -dr com.apple.quarantine Sancharam.app`.

## What to test in each phase

Every build also has the debug overlay on **F3** (FPS, frame time, draw calls, memory). Please include an F3 screenshot with performance feedback.

| Phase | What you run | What to look at | Controls |
| --- | --- | --- | --- |
| 0: Look-dev (done) | The look-dev scene (open `scenes/look_dev/look_dev.tscn`, then F6) | Does the look match your references? Colours, lighting, shadows, haze, proportions of the house, truck, bike, trees, road | Left-drag: orbit. Wheel: zoom. F3: overlay. F12: screenshot (saved to `~/Library/Application Support/Godot/app_userdata/Sancharam/screenshots/`) |
| 1: Walk a small world (now: WP1.4 day/night) | **F5** runs the main scene: the 1 km valley. Open `scenes/main/country_road.tscn` (F6) for the earlier road world, and `scenes/test_arena/walk_test.tscn` for ramps, stairs, jump boxes and a tunnel | WP1.4: press **T** (or D-pad right) to blend through dawn, noon, golden hour and night; the clock also runs on its own (one day = 24 minutes; F3 shows the time). Check that the blends are smooth, night stays readable, and the farm lamps and windows light up. WP1.7: the traveller character. Walk, run, stop and jump: do the feet keep pace with the ground (no sliding), do footsteps land on each foot, does the fall pose show in the air? Open `scenes/look_dev/character_gallery.tscn` (F6) to see all outfits, skins and hair colours; on the player, pick the `Traveller` node under `Model` and change Outfit / Skin / Hair / Backpack in the Inspector. WP1.2-1.3: follow the dirt path, climb the hills (steep rim slopes should stop you), walk into trees and rocks (they should block you; bushes do not), the farm east of the path (house, barn, silo, fences, power line): walls and fences block you, the porch is reachable through the gate and up the steps, grass around you, distant forest and mountains popping in, frame rate. WP1.1: walking and running feel, camera, gamepad. Later: terrain, day/night, footsteps you can hear, menus, save/load | See README "Controls": WASD/left stick, Shift run, Space jump, mouse/right stick camera, Esc frees the mouse |
| 2: Vehicle Lab | Test arena with the motorbike | Riding feel (keyboard and gamepad), stability, sounds, camera | Keys/gamepad listed in the README for that build |
| 3: Vertical slice | One 2x2 km region | "Would I ride here for 20 minutes?" Performance on your Mac | |
| 4-7 | As listed in ROADMAP.md | Each phase's gate questions | |

## How to give feedback

Put feedback in a GitHub issue (best) or in chat. Useful feedback has:

1. **Build**: the commit (bottom-right of F3 overlay shows the Godot version; `git log -1 --oneline` shows the commit) or the artifact name.
2. **What you did**: e.g. "orbited to the barn side, zoomed out".
3. **What you saw versus what you expected**, with a screenshot (F12 or Cmd+Shift+4). For look feedback, put your reference image next to it.
4. **Severity**: crash / broken / feels wrong / looks wrong / nice-to-have.

Issue labels: `feel`, `perf`, `art`, `audio`, `bug`, `design`, `infra`. Every result also goes into `docs/TRACKING.md`.
