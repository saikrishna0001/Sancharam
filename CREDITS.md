# Credits

Every third-party asset, addon and code snippet, with its licence. Prefer CC0/MIT; never non-commercial or unknown licences (D-10). Add the row in the same commit as the asset.

## Engine and tools

| Component | Source URL | Author | Licence | Date added | Changes |
| --- | --- | --- | --- | --- | --- |
| Godot Engine 4.8 | https://godotengine.org | Godot Engine contributors | MIT | 2026-12-25 | none |

## Assets

| Asset | Source URL | Author | Licence | Date added | Changes |
| --- | --- | --- | --- | --- | --- |
| Impact Sounds 1.0: `footstep_grass/carpet/snow/concrete/wood_000-004`, `impactMetal_light_000-004`, `impactSoft_medium_000-004` (renamed `impact_metal_light_*`, `impact_soft_medium_*`) (`player/audio/footsteps/`) | https://kenney.nl/assets/impact-sounds | Kenney (www.kenney.nl) | CC0 1.0 | 2026-12-26 | Files unchanged. Played with random pitch and volume per step; carpet used for dirt, snow for gravel, light metal impacts for metal, soft impacts for landing (`tools/build_audio_sets.gd`) |
| Interface Sounds: `glass_006` (navigate), `select_004` (press), `switch_002` (choice), `tick_004` (slider tick), `maximize_009` / `minimize_009` (menu open / close), `back_002`, `confirmation_001`, `error_004` (`shared/audio/ui/`) | https://kenney.nl/assets/interface-sounds | Kenney (www.kenney.nl) | CC0 1.0 | 2026-12-26 | Files unchanged; slider ticks play at a pitch rising with the value |

| Kenney Fonts: Kenney High Square (`shared/fonts/kenney_high_square/kenney_high_square.ttf`, licence in `license.txt` beside it) | https://kenney.nl/assets/kenney-fonts | Kenney (www.kenney.nl) | CC0 1.0 | 2026-12-26 | Renamed file; letter spacing +2 in the UI theme |
| UAZ 469 1973 (Classic): shapes only, for the Off-roader (`vehicles/offroader/`, D-61) | https://sketchfab.com/3d-models/uaz-469-1973-classic-027fa204ce25452fac61a93ccfb8f1f8 | zhe_kan | CC BY 4.0 | 2026-12-30 | Shapes and proportions measured; our own low-poly rebuild in Blender (`source_art/vehicles/build_offroader.py`); none of its meshes or textures are used or shipped; no badges or plates |

Made for this project (no third-party content): wind, crickets and bird calls (`world/atmosphere/audio/`) and the placeholder music loop (`shared/audio/music/valley_calm_loop.ogg`), synthesised by `source_art/audio/build_ambience.py`.

## Addons

| Addon | Source URL | Author | Licence | Commit / version | Date added |
| --- | --- | --- | --- | --- | --- |
| Terrain3D | https://github.com/TokisanGames/Terrain3D | Cory Petkovsek, Roope Palmroos and contributors | MIT (`addons/terrain_3d/LICENSE.txt`) | v1.1.0-stable release zip; Android, iOS, Web and Windows-ARM binaries and the C# folder removed; local patches: notes moved out of `terrain.gdextension` key lines, `src/double_slider.gd` guards a missing editor setting (marked "Sancharam patch") | 2026-12-25 |
