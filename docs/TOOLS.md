# Tools and installs

Everything installed for Sancharam, what it is for, where it lives, and how it was installed. Update this file whenever something is installed, upgraded or removed. Versions must match `docs/DECISIONS.md` (version pins).

Machine: MacBook Air (Mac17,4), Apple M5, 16 GB, macOS 27.3.

## Installed

| Tool | Version | Used for | Location | Installed how / when |
| --- | --- | --- | --- | --- |
| Godot Engine (editor) | 4.8-stable (`4.8.stable.official.6b1d9928d`) | The game engine: editing scenes, running the game, exporting builds | `/Applications/Godot.app` | Downloaded from the official GitHub release, SHA-512 checked, 2026-12-25 |
| Godot export templates | 4.8-stable | Needed to export the game as a macOS app (and Windows/Linux builds). Must match the editor version exactly | `~/Library/Application Support/Godot/export_templates/4.8.stable/` | Official release `.tpz`, SHA-512 checked, 2026-12-25 |
| Visual Studio Code | 1.151.1 | Code editor for GDScript, docs and CI files | `/Applications/Visual Studio Code.app` | Already installed |
| Godot Tools (VS Code extension `geequlim.godot-tools`) | 2.7.1 | GDScript language support, F5 run/debug from VS Code. `godotTools.lsp.headless` is on, so the extension starts its own background Godot language server (port 6008); the editor does not need to be open | VS Code extensions | `code --install-extension`, 2026-12-25 |
| Git | 2.54.0 (Apple Git-157) | Version control | `/usr/bin/git` (Xcode Command Line Tools) | Already installed |
| Python 3 | 3.9.6 | Small helper scripts; a local web server for tests | `/usr/bin/python3` | Already installed (Xcode CLT) |
| Audio build scripts | n/a | `source_art/audio/build_ambience.py` (run with Blender's Python: it has numpy and writes Ogg Vorbis through audaspace) synthesises the ambience and placeholder music; `tools/build_audio_sets.gd` (Godot headless) builds the footstep sets | in the repo | Written 2026-12-26 |
| Swift | 6.4.4 | Compiles `tools/pdf_pages.swift`, which renders the master reference PDF pages to JPEG with macOS PDFKit (no poppler needed) | `/usr/bin/swiftc` (Xcode CLT) | Already installed |
| Node.js | 26.15.1 | Only for automated browser screenshot tests (spike S1); not needed to play | `/usr/local/bin/node` | Already installed |
| Homebrew | 7.0.22 | Package manager for macOS: installs and updates the tools below | `/opt/homebrew` | Official install script (needed your password), 2026-12-25 |
| Git LFS | 3.8.1 | Stores large binary files (`.blend`, `.kra`, `.psd`, `.wav`, `.flac`, `.exr`, `.hdr`; see `.gitattributes`) outside normal git history | `/opt/homebrew/bin/git-lfs` | `brew install git-lfs && git lfs install`, 2026-12-25. Tested on a SHA-256 clone: pointer stored, `git lfs fsck` OK |
| GitHub CLI (`gh`) | 2.108.0 | Check CI runs, pull requests and releases from the terminal | `/opt/homebrew/bin/gh` | `brew install gh`, 2026-12-25 (sign-in pending) |
| Blender | 5.3.1 | 3D modelling, UVs and animation for all game assets, exported as `.glb` (build list: `docs/REFERENCES.md`) | `/Applications/Blender.app` | `brew install --cask blender`, 2026-12-25 |
| Google Chrome | system | Web build tests during Phase 0 (Web is now dropped, D-21) | `/Applications/Google Chrome.app` | Already installed |

## Still to do

| Item | Who | Command |
| --- | --- | --- |
| Sign `gh` in to GitHub | you (opens a browser) | `gh auth login` (GitHub.com, HTTPS, log in with a web browser) |
| Confirm Git LFS uploads to GitHub | automatic | Happens with the first real `.blend` push; local LFS on this SHA-256 repo already passes |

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
- Any Unreal Engine content (the Assetsville packs): paid and Unreal-only; style references only (D-24).
