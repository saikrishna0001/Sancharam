# Exporting and CI

Presets live in `export_presets.cfg` (no credentials in Godot 4.1+). All exports go to `build/<platform>/` (git-ignored).

**Update 2026-12-25 (D-21):** the project now uses Forward+ and the Web demo is dropped. The Web preset is kept only for reference; CI no longer exports it, and a Web export would fall back to the Compatibility renderer and look different. The Web sections below describe the Phase 0 tests.

| Preset | Output | Artifact name in CI | Notes |
| --- | --- | --- | --- |
| Web | `build/web/index.html` + `.wasm/.pck/.js` | `sancharam-web` | single-thread, no GDExtension support, desktop VRAM compression |
| macOS | `build/macos/sancharam.zip` (`Sancharam.app`) | `sancharam-macos` | Universal 2, ad-hoc signed, notarization off, Disable Library Validation on |
| Windows Desktop | `build/windows/sancharam.exe` + `.pck` | `sancharam-windows` | x86_64, `modify_resources` off (no rcedit/Wine yet) |
| Linux | `build/linux/sancharam.x86_64` + `.pck` | `sancharam-linux` | x86_64 |

## Install export templates (once per machine)

They must match the editor exactly (4.8-stable). Either Editor > Manage Export Templates > Download, or by hand:

```bash
curl -LO https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz
shasum -a 512 Godot_v4.8-stable_export_templates.tpz   # compare with SHA512-SUMS.txt on the release page
D="$HOME/Library/Application Support/Godot/export_templates/4.8.stable"
mkdir -p "$D" && unzip -q Godot_v4.8-stable_export_templates.tpz -d /tmp/tpl && mv /tmp/tpl/templates/* "$D"/
```

## Export from the command line

```bash
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
$GODOT --headless --path . --export-release "macOS" build/macos/sancharam.zip
$GODOT --headless --path . --export-release "Web" build/web/index.html
$GODOT --headless --path . --export-release "Windows Desktop" build/windows/sancharam.exe
$GODOT --headless --path . --export-release "Linux" build/linux/sancharam.x86_64
```

A DMG is only possible when exporting from macOS: change the macOS export path to `.dmg`.

## Test the Web build locally

The single-thread build needs no special headers, so any static server works:

```bash
cd build/web && python3 -m http.server 8060 --bind 127.0.0.1
# open http://127.0.0.1:8060/index.html in Chrome and Firefox
```

Godot's own `serve.py` (in the engine repo under `platform/web/`) also sets cross-origin isolation headers, needed only for thread or GDExtension builds (spike S1, Terrain3D).

**Known Web limits (Godot 4.8 docs):** Compatibility renderer only (WebGL2); audio in sample mode (no AudioEffects, reverb, doppler or generators; positional audio may misbehave); fullscreen and mouse capture need a click; gamepads appear after a button press; background tabs pause; `user://` saves need IndexedDB/cookies; Safari has WebGL2 issues. itch.io does not gzip, GitHub Pages does.

## Gatekeeper (macOS builds shared with others)

The app is ad-hoc signed, so it runs on the Mac that built it. A copy downloaded by someone else is quarantined and blocked by Gatekeeper. Testers can right-click > Open (or System Settings > Privacy & Security > Open Anyway), or run `xattr -dr com.apple.quarantine Sancharam.app`. Proper signing and notarisation need a paid Apple Developer ID; CI can then use the `GODOT_MACOS_*` environment variables with repository secrets.

## CI (`.github/workflows/build.yml`)

- **Every push to a branch:** import / smoke check (fails on `ERROR` lines) and the lowercase-path check. No LFS checkout.
- **Pull requests, `v*` tags, manual runs:** export macOS, Windows and Linux, uploaded as artifacts (kept 14 days).
- Checkout uses plain git by ref name because the repository uses SHA-256 object ids (D-22).
- Image: `barichello/godot-ci:4.8` (tag verified on Docker Hub 2026-12-25).
- Private repos have limited free Actions minutes and LFS bandwidth: keep full exports to PRs and tags.

## Verified locally (2026-12-25, MacBook Air M5)

| Build | Result |
| --- | --- |
| macOS export | Universal 2 (arm64 + x86_64), ad-hoc signed, runs, renders the look-dev scene identically (`-- --shot=`) |
| Web export | Chrome (headless, WebGL2): loads, renders identically, 60 FPS rAF-capped, no console errors. `index.wasm` 32 MB raw / 9.5 MB gzip |
| Windows, Linux | export without errors; untested on real hardware (D-04) |
| Firefox, Safari | not tested yet (Firefox not installed) |
