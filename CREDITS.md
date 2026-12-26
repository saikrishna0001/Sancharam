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
| Interface Sounds: `click_002`, `select_002`, `back_002`, `toggle_001`, `confirmation_001`, `error_004` (`shared/audio/ui/`) | https://kenney.nl/assets/interface-sounds | Kenney (www.kenney.nl) | CC0 1.0 | 2026-12-26 | none |

| Nunito (variable font, `shared/fonts/nunito/nunito_variable.ttf`, licence in `shared/fonts/nunito/ofl.txt`) | https://github.com/googlefonts/nunito | The Nunito Project Authors | SIL Open Font License 1.1 | 2026-12-26 | Renamed file; weights 650 to 900 picked in the UI theme |

Made for this project (no third-party content): wind, crickets and bird calls (`world/atmosphere/audio/`) and the placeholder music loop (`shared/audio/music/valley_calm_loop.ogg`), synthesised by `source_art/audio/build_ambience.py`.

## Addons

| Addon | Source URL | Author | Licence | Commit / version | Date added |
| --- | --- | --- | --- | --- | --- |
| Terrain3D | https://github.com/TokisanGames/Terrain3D | Cory Petkovsek, Roope Palmroos and contributors | MIT (`addons/terrain_3d/LICENSE.txt`) | v1.1.0-stable release zip; Android, iOS, Web and Windows-ARM binaries and the C# folder removed; local patches: notes moved out of `terrain.gdextension` key lines, `src/double_slider.gd` guards a missing editor setting (marked "Sancharam patch") | 2026-12-25 |
