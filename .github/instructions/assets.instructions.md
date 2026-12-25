---
description: "Use when adding or editing assets: .glb models, Blender exports, import settings, materials, audio files, fonts, CREDITS.md licence entries."
applyTo: "**/*.{glb,gltf,blend,png,svg,ogg,wav,ttf,otf,tres,import}"
---
- Style rules, palette and triangle budgets: docs/STYLE_BIBLE.md and docs/BUDGETS.md.
- 1 unit = 1 m; +Y up; models face -Z. Transforms applied (scale 1). Origins: props base-centre, vehicles ground between axles, characters at feet.
- Flat palette colours only (vertex colours or a <=256x256 palette texture). No PBR maps, no embedded textures.
- Moving parts (wheels, handlebar, doors) are separate child nodes; collision via Godot import-hint suffixes (`-col`, `-convcolonly`).
- File names lowercase snake_case. Asset lives next to the scene that uses it; shared ones in shared/.
- Licences: prefer CC0/MIT; never non-commercial or unknown. Add a CREDITS.md row (asset, URL, author, licence, date, changes) in the same commit.
- Fictional brands only: no real makes, logos, plates, radio brands or music.
- Never extract assets from commercial games; reference/ screenshots are private mood references.
- Heavy binaries (.blend, .kra, .psd, .wav, .exr, .hdr) are Git LFS; keep LFS files few.
