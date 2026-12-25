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
| 0: Look-dev (now) | The look-dev scene (opens automatically with F5) | Does the look match your references? Colours, lighting, shadows, haze, proportions of the house, truck, bike, trees, road | Left-drag: orbit. Wheel: zoom. F3: overlay. F12: screenshot (saved to `~/Library/Application Support/Godot/app_userdata/Sancharam/screenshots/`) |
| 1: Walk a small world | Main scene: a character on a ~1 km map | Walking feel, camera, terrain, day/night, footsteps, menus, save/load | WASD or left stick, mouse or right stick, Space jump, Esc menu |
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
