# Sancharam style bible (draft v0.1)

Status: **draft, not signed off.** Lock at the Phase 0 gate after a side-by-side check of `docs/images/look_dev_v0.png` against your private reference screenshots (`reference/`, never committed). Art direction B (D-02): flat-colour low-poly, faceted, 3-band toon, cool tinted shadows, thin ink outline, gradient sky and depth fog.

Reference render: ![look-dev v0](images/look_dev_v0.png)

## 1. Shape language

- Chunky, simplified, slightly exaggerated proportions; rounded silhouettes read at 50 m.
- Minimal detail: one idea per shape. A tree is a trunk plus 1-3 blobs or cones, never leaves.
- Mountains: big faceted cones and ridges (5-7 sides), layered in silhouettes, snow caps as a separate flat colour, softened by fog.
- Vehicles and characters: blocky primitives with bevel-free edges; wheels 10-16 sides.
- Facets must be visible: no smoothing groups, no subdivision.

## 2. Colour and surfaces

- Flat palette colour only (material `albedo`, vertex colour, or a <=256x256 palette texture). No PBR maps, no photo textures, no gradients baked into textures.
- Variation comes from small per-face lightness jitter (+-3.5%), never from new hues.
- Palette (28, proposed, `shared/materials/pal_<name>.tres`):

| Group | Colours |
| --- | --- |
| Plants | grass_light `#8DBE4F`, grass_mid `#5F9F3F`, grass_dark `#3F7A3C`, pine `#2F7A5A`, foliage_round `#69B04F`, autumn `#E0903A`, trunk `#8A5A3C` |
| Earth and rock | dirt `#C98F5B`, sand `#E6C07B`, rock_light `#A8A097`, rock_dark `#6E6A78`, snow `#F2F6FA` |
| Water and sky | water_shallow `#49B7C9`, water_deep `#2B6F9E`, sky_zenith `#4C9BE0`, sky_horizon `#CBEAF2`, sun `#FFE9A8` |
| Buildings and vehicles | wall_cream `#F2E4C4`, roof_terracotta `#D2663F`, paint_red `#D64541`, paint_teal `#2BB3A3`, paint_yellow `#F2B632`, rubber `#34303D`, metal `#B8BCC8` |
| Characters and ink | skin_light `#E0A47C`, skin_mid `#B97A57`, skin_dark `#7A4B35`, ink `#2B2438` |

New colours need a decision-log entry. Biome palettes (desert, snow, coast) are subsets plus at most 4 additions each.

## 3. Lighting and shadow

- Shader: `shared/shaders/toon.gdshader` (shared light function `toon_light.gdshaderinc`). Half-lambert, 3 bands, no specular.
- Global uniforms (project.godot): `toon_band_1` 0.35, `toon_band_2` 0.70, `toon_mid_level` 0.45, `toon_softness` 0.02.
- Shadows are never grey: the shadow band shows only the Environment ambient `#8E9CD0` (lilac-blue).
- **Measured defaults (look-dev, 2026-12-25):** sun `#FFF1D6` energy **0.4**, ambient `#8E9CD0` energy **0.5**, linear tonemap, MSAA 4x, directional shadows to 100 m, shadow bias 0.08 / normal bias 2.5. These replace the plan's first guess (sun 1.0, ambient 0.6), which washed lit faces out: in Godot 4.8 Compatibility sun and ambient add up, and at these values lit faces sit close to the palette colours.
- Max 1 dynamic sun + 4 local lights on desktop, 2 on Web.

## 4. Outline

- Inverted hull (`shared/shaders/outline.gdshader`, `shared/materials/outline.tres` as `next_pass`), ink `#2B2438`, `outline_width` 2 px at 1080p, constant screen-space width.
- On props, vehicles, characters and buildings. Never on terrain, grass, water or distant mountains.
- Imported meshes with hard edges: bake smoothed normals into vertex colour in Blender and set `extrude_mode = 2` on a per-asset outline material.
- Hull versus depth-edge is decided by spike S3; do not mix methods.

## 5. Sky, fog, atmosphere

- Sky shader `sky_gradient.gdshader`: zenith `#4C9BE0` to horizon `#CBEAF2` (curve 0.55), sun disc `#FFE9A8` with a soft halo, flat-shape clouds (cream with a pale-blue underside, crisp edges, slow drift).
- Depth fog: exponential, density 0.004, colour = horizon, sky unaffected. Fog provides aerial perspective: distant mountains fade toward the horizon colour.
- Each biome gets a sky/fog/ambient preset (Phase 1 time-of-day: dawn, noon, golden hour, night).

## 6. Foliage and ground

- Grass: 1-triangle blades, root `#3F7A3C` to tip `#8DBE4F`, slow world-space wind waves, no shadows cast, double-sided.
- Trees: pines are 3 stacked 6-sided cones on a trunk; round trees are 1-2 low-poly spheres (7x4). Max 300 triangles.
- Rocks: jittered low spheres in rock_light / rock_dark, max 100 triangles. Bushes max 80.
- Ground: faceted triangles, colour by height and slope (grass_light low, grass_mid mid/slopes, grass_dark high, rock_light on steep faces), dirt paths.

## 7. Motion, UI, audio mood

- Motion: gentle sway, flat-colour particles (dust, splash), no motion blur, mild speed FOV.
- UI: rounded, chunky, high contrast, OFL fonts, minimal HUD; panels in ink `#2B2438` at ~80% with cream `#F2E4C4` text.
- Audio: warm, soft, calm; layered engine loops; one ambience bed per biome.

## 8. Technical conventions

- 1 unit = 1 m; +Y up; models face -Z. Origins: props base-centre, vehicles on the ground between the axles, characters at the feet.
- Triangle budgets: see `docs/BUDGETS.md`.
- Names: lowercase snake_case files and objects; moving parts (wheels, handlebar, doors) as separate child objects.

### Blender to glTF checklist

1. Human-scale reference model in the file; units metric, scale 1.0.
2. Flat shading (no auto smooth); polycount under budget.
3. Materials named after palette entries (`pal_paint_red`); base colour only, or vertex colours.
4. Hull outline: bake smoothed normals into a vertex colour layer.
5. Apply all transforms; origin per section 8; facing -Y in Blender (becomes -Z in Godot with +Y up).
6. Collision as separate simple meshes with Godot suffixes (`-col`, `-convcolonly`).
7. Export `.glb`, +Y up, apply modifiers, no embedded textures, selected objects only.

### Godot import settings

- Meshes: generate LODs on; shadow meshes on; lightmap UV off.
- Materials: replace imported materials with `pal_*.tres` (external materials or per-surface overrides).
- Textures (palette strip only): filter Nearest, mipmaps off, VRAM compressed.
- Audio: Ogg Vorbis for music and ambience, loop points set in the importer.
