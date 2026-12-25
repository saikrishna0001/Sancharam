# Sancharam style bible (draft v0.2)

Status: **draft, direction approved, details not signed off.** v0.2 (2026-12-25) replaces the v0.1 toon look (D-20). Target look: **Assetsville Town** (Fab listing by Assetsville) as a *mood reference only*: its assets are not used (licensed for Unreal Engine projects; see D-10, D-23). Reference images: `docs/references/`; reference packs and the Blender build list: `docs/REFERENCES.md` (D-24).

| Version | Render |
| --- | --- |
| v0 toon (rejected) | `docs/images/look_dev_v0.png` |
| v1 low-poly, realistically lit (current) | `docs/images/look_dev_v1.png` |

## 1. The look in one line

Simple, chunky low-poly shapes under believable, soft daylight: like a tidy miniature of a real place. Realism comes from light, proportion and detail placement; simplicity comes from geometry.

## 2. Shape language

- Real-world proportions (houses, cars, poles, fences at true scale), simplified to few polygons.
- Hard, flat-shaded facets on props, rocks and foliage; smooth shading on terrain.
- Detail through **parts**, not texture: window frames, sills, porch rails, corner boards, chimneys, bumpers, mirrors, mailboxes, power lines.
- Trees: a trunk plus 4-7 faceted foliage clusters in two greens (deciduous), or 3-4 stacked 8-sided cones (pines).
- Characters: blocky, slightly stylised (box-ish heads and limbs), realistic proportions.
- Vehicles: recognisable real-world archetypes (pickup, sedan, bus, truck), fictional brands only (D-13), clean low-poly panels.
- Mountains: big faceted cones with a forested lower skirt and snow caps, softened by aerial haze.

## 3. Materials and colour

- `StandardMaterial3D` palette materials in `shared/materials/pal_<name>.tres`: albedo + roughness (0.85 default), paint 0.45, metal 0.6/0.45, chrome 0.85/0.25, glass 0.2/0.08, emissive lamps.
- Mostly flat colour. Small tiling textures are allowed later for large surfaces where flat colour looks fake (brick, wood floor, road wear, roof shingles): <= 512 px, palette-matched, log every texture in CREDITS.md.
- Terrain: smooth vertex-coloured ground (grass with low-frequency variation, gravel shoulders, dirt yards); Terrain3D textures on desktop later (Phase 1).
- Saturation: natural and slightly muted, like the Assetsville references. Greens are olive, not lime; asphalt is neutral grey. Avoid neon.
- Palette (45 entries, proposed):

| Group | Entries |
| --- | --- |
| Plants | grass_light `#8FA25A`, grass_mid `#6E8748`, grass_dark `#4F6A3A`, pine `#33503D`, foliage_round `#5F8240`, foliage_dark `#40602F`, autumn `#E0903A`, trunk `#6E4E36` |
| Earth and rock | dirt `#A47A55`, sand `#E6C07B`, gravel `#9C9284`, rock_light `#A8A097`, rock_dark `#6F6A64` (warm grey), snow `#F2F6FA` |
| Road and town | asphalt `#58595B` (neutral grey, not blue), road_line_yellow `#E8C547`, road_line_white `#EDEDE8`, concrete `#B9B9B4`, wood_pole `#6B5440`, siding_blue `#9FB1BE`, siding_cream `#E9DFC8`, brick `#A2473A`, roof_dark `#3E4652`, trim_white `#F4F4F0` |
| Water and sky | water_shallow `#49B7C9`, water_deep `#2B6F9E`, sky_zenith `#6FA8DC`, sky_horizon `#DDEBF2`, sun `#FFE9A8` |
| Vehicles and props | wall_cream `#F2E4C4`, roof_terracotta `#D2663F`, paint_red `#B8322E`, paint_teal `#2BA39A`, paint_yellow `#F2B632`, paint_cream `#E8DCC0`, rubber `#2A2A2E`, metal `#B8BCC8`, chrome `#D8DCE2`, glass `#2E3A4A`, lamp_glass `#FFF3C4` |
| Characters | skin_light `#E0A47C`, skin_mid `#B97A57`, skin_dark `#7A4B35`, cloth_dark `#3A3F4B`, ink `#2B2438` |

New entries need a decision-log line.

## 4. Lighting (Forward+, measured defaults from look-dev v1)

| Setting | Value |
| --- | --- |
| Sun | `#FFF0D9`, energy 1.3, angular distance 1.5, PSSM 4 splits, 220 m, blur 0.6 (crisp, readable shadows like the references); shadow map 4096 |
| Sky | `sky_gradient.gdshader`: zenith `#5294D9`, horizon `#CCE2F0`, soft white clouds, sun disc. No TIME |
| Ambient / reflections | from the sky, ambient energy 0.35 (keep shadows readable) |
| Tonemap | ACES, exposure 0.85, white 6 |
| SSAO | radius 1.2, intensity 1.6, power 1.5 (quality: high) |
| SSIL | radius 4, intensity 0.8 |
| Glow | intensity 0.35, bloom 0.04 |
| Fog | exponential 0.0016, colour `#D1E0F0`, aerial perspective 0.5 (distant hills go blue-grey), sky unaffected |
| Adjustments | contrast 1.12, saturation 1.0 (muted olive greens come from the palette, not from desaturating) |
| AA | MSAA 4x |

Times of day (Phase 1) are presets over these values.

## 5. Foliage and ground

- Grass: small 1-triangle blades (0.3 m), dense tall clumps along road shoulders and fences, sparse on lawns, slow wind sway, no shadow casting, root darkening.
- Trees and pines as in section 2; max 300 triangles at LOD0 per tree is relaxed to **600** for hero trees near roads (update BUDGETS.md when real assets arrive).
- Roads: asphalt ribbon with double yellow centre line and white edge lines, gravel shoulders, flattened corridor.

## 6. Motion, UI, audio mood

- Motion: gentle wind sway, dust and splash particles, subtle speed FOV, optional light motion blur later (off by default).
- UI: clean, rounded, readable, high contrast; minimal HUD.
- Audio: warm and calm; layered engine loops; one ambience bed per biome.

## 7. Technical conventions

- 1 unit = 1 m; +Y up; models face -Z. Origins: props base-centre, vehicles on the ground between the axles, characters at the feet.
- Triangle budgets: `docs/BUDGETS.md`.
- Names: lowercase snake_case files and objects; moving parts (wheels, doors, handlebar) as separate child objects.

### Blender to glTF checklist

1. Human-scale reference model in the file; metric units, scale 1.0.
2. Flat shading on props (no auto smooth); smooth only where the style says (terrain, car body curves if needed).
3. Materials named after palette entries (`pal_paint_red`); base colour + roughness only.
4. Apply transforms; origin per section 7; facing -Y in Blender (becomes -Z in Godot).
5. Collision as separate simple meshes with Godot suffixes (`-col`, `-convcolonly`).
6. Export `.glb`, +Y up, apply modifiers, no embedded textures.

### Godot import settings

- Meshes: generate LODs on, shadow meshes on.
- Materials: replace imported materials with `pal_*.tres`.
- Textures (when used): mipmaps on, VRAM compressed, filter linear with anisotropy.
- Audio: Ogg Vorbis for music and ambience, loop points in the importer.
