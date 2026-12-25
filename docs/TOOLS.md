# Tools and installs

Everything installed for Sancharam, what it is for, where it lives, and how it was installed. Update this file whenever something is installed, upgraded or removed. Versions must match `docs/DECISIONS.md` (version pins).

Machine: MacBook Air (Mac17,4), Apple M5, 16 GB, macOS 27.3.

## Installed

| Tool | Version | Used for | Location | Installed how / when |
| --- | --- | --- | --- | --- |
| Godot Engine (editor) | 4.8-stable (`4.8.stable.official.6b1d9928d`) | The game engine: editing scenes, running the game, exporting builds | `/Applications/Godot.app` | Downloaded from the official GitHub release, SHA-512 checked, 2026-12-25 |
| Godot export templates | 4.8-stable | Needed to export the game as a macOS app (and Windows/Linux builds). Must match the editor version exactly | `~/Library/Application Support/Godot/export_templates/4.8.stable/` | Official release `.tpz`, SHA-512 checked, 2026-12-25 |
| Visual Studio Code | 1.151.1 | Code editor for GDScript, docs and CI files | `/Applications/Visual Studio Code.app` | Already installed |
| Godot Tools (VS Code extension `geequlim.godot-tools`) | 2.7.1 | GDScript language support, F5 run/debug from VS Code | VS Code extensions | `code --install-extension`, 2026-12-25 |
| Git | 2.54.0 (Apple Git-157) | Version control | `/usr/bin/git` (Xcode Command Line Tools) | Already installed |
| Python 3 | 3.9.6 | Small helper scripts; a local web server for tests | `/usr/bin/python3` | Already installed (Xcode CLT) |
| Node.js | 26.15.1 | Only for automated browser screenshot tests (spike S1); not needed to play | `/usr/local/bin/node` | Already installed |
| Google Chrome | system | Web build tests during Phase 0 (Web is now dropped, D-21) | `/Applications/Google Chrome.app` | Already installed |

## Pending (need your admin password once)

| Tool | Used for | Command |
| --- | --- | --- |
| Homebrew | Package manager for macOS: installs and updates the tools below | `/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"` then follow the "Next steps" it prints (adds `/opt/homebrew/bin` to PATH) |
| Git LFS | Stores large binary files (`.blend`, `.wav`, `.psd`, ...) outside normal git history. Must be set up before the first such file is committed | `brew install git-lfs && git lfs install` |
| GitHub CLI (`gh`) | Check CI runs, pull requests and releases from the terminal | `brew install gh && gh auth login` |
| Blender | 3D modelling and animation for game assets, exported as `.glb` | `brew install --cask blender` |

Note on Git LFS: this repository uses SHA-256 object ids (D-22). Check that `git lfs` works with it (commit a small test `.wav` on a throwaway branch) before relying on it.

## Optional later

| Tool | Used for | When |
| --- | --- | --- |
| Krita / GIMP / Inkscape | Textures, icons, UI art | Phase 1+ (UI, palette textures) |
| Audacity / LMMS | Sound editing, music | Phase 1 (footsteps, ambience), Phase 2 (engine sounds) |
| Terrain3D addon (v1.1.0) | Large terrain on desktop | Phase 1 (P1-B); goes in `addons/` and CREDITS.md |
| Sky3D, ProtonScatter, Road Generator addons | Day/night, prop scattering, roads | Phase 1-3 |
| GUT or gdUnit4 | Unit tests for game logic | Phase 1 (save/load tests) |

## Not installed on purpose

- C# / .NET Godot build: the project is GDScript only (D-01).
- Any Unreal Engine content (e.g. the Assetsville pack): Unreal-only licence; used as a style reference only.
