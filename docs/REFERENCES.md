# Art references and Blender build list

The game's final look follows the **Assetsville** style: low-poly, hard-edged shapes with small PBR textures under warm, realistic sunlight (see `docs/STYLE_BIBLE.md`). The packs below are **style references only**. They are paid and Unreal-Engine-only, so none of their files go into the game (D-10, D-20, D-24). Every asset in Sancharam is modelled from scratch in Blender: same style, our own designs, fictional brands.

**Master reference (use every time):** `docs/master_reference/Assetsville Game-Ready Assets - Assetsville Town.pdf` (46 pages: town streets, houses, farm, interiors, people line-up, cars, props, lighting). Look at the matching pages before and after every Blender design, for objects, design, lighting and colour palette. It replaces the online gallery (https://assetsville.artstation.com/projects/KazxAo, which blocks automated fetches with HTTP 403). To view pages: `swiftc -O tools/pdf_pages.swift -o /tmp/pdf_pages && /tmp/pdf_pages "<pdf>" <out_dir>`.

Reference images: `docs/references/` (25 images, committed at your request, D-23) and `docs/new_references/` (90 images in four folders, added 2026-12-25). Treat the PDF and the folders as the target: match them as closely as we can in style, proportions, detail level and colour, with our own models.

### docs/new_references: what each folder drives

| Folder | Images | What we take from it | Builds |
| --- | --- | --- | --- |
| `town/` | 41 | Two-storey lap-siding houses with full porches, white trim and shutters (green, grey-blue, white, tan); red gambrel barns with white X doors and grey standing-seam roofs; white picket and dark post-and-rail fences; wooden power poles with crossarms and sagging wires, steel lattice towers; brick main street shops with awnings and painted signs; diner, gas station, church with steeple, town hall with columns, water tower; 1970s-80s American cars, pickups, vans, wagons, semis, buses; interiors (kitchen, bedroom, store) for later | Phase 1 farm kit (done v1), Phase 3 town and traffic |
| `people/` | 12 | Blocky people: square heads with simple flat faces, box limbs, realistic (not chibi) proportions, outfit colours carry the role (firefighter, paramedic, police, coroner). Night scenes show emissive light bars, street lights and fog | WP1.7 character, Phase 3 townspeople and service vehicles |
| `bikes/` | 26 | Cruiser (chrome V-twin, teardrop tank, deep red), sport bike (full fairing, yellow/orange, red/white), scooter (red step-through), dirt bike (lime/white); helmets (full-face, many colours), rider leathers, workshop (stand, lift, tool chests, tyre racks), the motorcycle shop building (brick, green metal roof, big glass front) | Phase 2 bikes, gear, tools, shop |
| `nature/` | 11 | Tall slender pines with straight bare lower trunks and layered drooping branch tiers; tall thin deciduous trees with open canopies; big angular layered rock slabs; ponds and streams with pebble shores; flowers, ferns and small bushes; strong autumn (orange/red) and snow variants | Nature kit v2 (taller pines and trees, slab rocks, flowers), seasons |


## Reference packs (Fab, all by Assetsville)

| Use for | Pack | Link | Notes |
| --- | --- | --- | --- |
| Bikes, helmets, riders, tools, bike parts | Assetsville Motorcycles | https://www.fab.com/listings/9b1994ec-d212-4ad0-aced-2cfc125ebcbf | 199 models, motorcycle theme; extends the Town universe |
| Town, county roads, houses, barns, people, cars, traffic, parking | Assetsville Town 2 - Modular County | https://www.fab.com/listings/a0eae1b8-588f-4c44-af8a-552ad9a7efc8 | Modular parcels, road kit with crosswalks and sidewalks, power lines, road signs, rigged vehicles, modular characters |
| Cars, trucks, people (service vehicles) | 911 First Responders | https://www.fab.com/listings/f63794ec-65fc-40e3-92c1-cd59a940f4bc | 65 models: police, ambulance, fire, motorcycles, characters |
| Main look target: town, shops, gas station, motel, farm, vehicles | Assetsville Town | https://www.fab.com/listings/fd558d8c-bd7e-461f-8449-a7cc9c277078 | Free on Fab (UE format); source of most images in `docs/references/` |
| Nature: forests, trees, snow, rocks, mountains, rivers | Assetsville Nature Pack - 4 Seasons | https://www.fab.com/listings/52529234-f2de-4f31-a9ff-ae44005a460a | Low-poly natural elements for spring, summer, autumn and winter |

## What to copy from the references (style), and what not (designs)

Copy the style:
- Chunky low-poly silhouettes, flat faces, small bevels on hero edges only.
- Small tiling textures: brick, lap siding, corrugated metal roofs, asphalt, concrete. Not a single flat colour on large surfaces.
- Muted, natural colours: olive greens, neutral grey asphalt, red barns, cream and pale-blue siding, dark roofs.
- Warm sun, crisp shadows, soft sky light, distance haze.
- Dense set dressing: power poles and sagging wires, street lights, signs, mailboxes, bins, fences, parked vehicles, people.

Do not copy:
- Any mesh, texture or logo, and no tracing over screenshots.
- Real brands or look-alike logos. All shops, fuel brands and vehicle makes are fictional.
- One-to-one vehicle designs. Our vehicles are generic types (a 1980s pickup, a 125 cc commuter bike), not replicas.

## How assets are made

Each kit is built by a Blender Python script, so it can be rebuilt and tweaked exactly:

```bash
blender -b --factory-startup --python source_art/nature/build_nature_kit.py
```

- Script and editable `.blend` (Git LFS): `source_art/<kit>/`. Game models: `world/kits/<kit>/*.glb`.
- Materials are named after palette entries (`pal_trunk`); the game swaps in `shared/materials/pal_*.tres` (`core/art/palette_materials.gd`).
- The script refuses to export a model over its triangle budget.
- Surface patterns come from the materials, not the meshes: `tools/generate_surface_textures.gd` writes small tiling textures (lap siding, brick, standing-seam metal, shingles, board and batten, wood) to `shared/textures/surfaces/`, and the `pal_*` materials apply them with object-space triplanar mapping. Models need no UVs, and colour variants (siding green/blue/white) share one texture tinted by `albedo_color`.
- Kits so far: `source_art/nature/build_nature_kit.py`, `source_art/farm/build_farm_kit.py`. Review a kit with `scenes/look_dev/kit_gallery.tscn` (nature) or `kit_gallery_farm.tscn`.
- Review in the game's lighting: open `scenes/look_dev/kit_gallery.tscn` (F6).

## Blender build list

Order follows the roadmap. Budgets per asset class: `docs/BUDGETS.md`. Export: glTF 2.0 (`.glb`), metres, +Y up, -Z forward, applied transforms.

### Phase 1: walk a small world

| Asset | Reference | Variants | Status |
| --- | --- | --- | --- |
| Player character (rigged, walk/run/idle) | Master PDF p.46, `new_references/people` | 1 body, 3 outfits | v1 done: `player/character/traveller.glb` (848 tris max): box head with built face, blocky hair, lofted limbs; field jacket / white shirt / hoodie; backpack; 3 skin and 3 hair colours; idle, walk, run, fall |
| Menus (pause, settings) | `new_references/ui/menu_style_reference.png` (your image, 2026-12-26) | 1 style | v2: blue gradient over the left of the screen, thin white lines with square end dots, black back circle and hexagon title tab, square framed arrow selectors (focused one filled white), double-framed main button with corner brackets, squared pixel font (Kenney High Square, CC0). Layout and text are ours |
| Deciduous tree | Nature 4 Seasons | 3 shapes x summer/autumn | v2 done: `tree_round_a/b/c`, `tree_autumn_a` (282 tris): tall forked trunk, open canopy of 12 leaf clusters |
| Pine | Nature 4 Seasons | 3 heights, snow variant | v2 done: `pine_a/b/c` (12.5-21 m), `pine_snow_a` (245 tris): bare lower trunk, 12 tiers of drooping branch fans; `pine_young_a` (169) |
| Bushes, grass clumps, flowers | Nature 4 Seasons | 4 | v2 done: `bush_a/b` (60 tris), `fern_a` (28), `flowers_red/white/yellow` (42) |
| Rocks and cliff pieces | Nature 4 Seasons | 6 | v2 done: `rock_a/b/c`, `rock_flat_a` (80 tris, flat-topped, lighter), `rock_slab_a` (36, layered outcrop); cliffs todo |
| Fence kit (picket, ranch rail, wire) | Town | 3 | v1 done: `fence_picket` (152 tris), `fence_rail` (28), posts; wire fence todo |
| House, two-storey with porch | Town (house images) | 3 colour/trim sets | v1 done: `house_a_green/blue/white` (1,244 tris): lap siding, porch with railings and steps, shutters, chimney |
| Barn and farm silo | Town (farm image) | 1 + silo | v1 done: `barn_a` (496 tris, gambrel roof, X doors, lean-to, cupola), `silo_a` (154); also `hay_bale`, `mailbox` |
| Power pole and street light | Town | 2 | v1 done: `power_pole`, `power_pole_tx` (transformer), `street_light`; wires are generated in the game |

### Phase 2: ride the motorbike

| Asset | Reference | Variants | Status |
| --- | --- | --- | --- |
| Commuter bike (125 cc) | Motorcycles | 3 paints | todo |
| Scrambler / dirt bike | Motorcycles | 2 paints | todo |
| Touring bike with panniers | Motorcycles | 2 paints | todo |
| Helmets: open-face, full-face | Motorcycles | 4 colours | todo |
| Rider gear: jacket, gloves, boots | Motorcycles | 2 | todo |
| Bike parts: wheel, tyre, exhaust, headlight, mirror, seat, panniers | Motorcycles | swap parts for upgrades | todo |
| Tools: spanner, jack, pump, jerry can, toolbox | Motorcycles | 5 | todo |
| Road kit: straight, curve, junction, crosswalk, sidewalk, kerb | Town 2 | modular | todo |
| Road signs (fictional text) | Town 2 | 10 | todo |
| Fuel station with pumps and canopy | Town (gas station images) | 1 | todo |

### Phase 3 and later: town, traffic, cars, trucks

| Asset | Reference | Variants | Status |
| --- | --- | --- | --- |
| Shop row (brick, two-storey, awnings) | Town (main street images) | 4 fronts | todo |
| Diner, motel, auto service | Town | 1 each | todo |
| Parking lot kit (lines, kerbs, bollards) | Town (parking image) | modular | todo |
| Traffic lights, hydrants, bins, mailboxes, benches | Town, Town 2 | props set | todo |
| Cars: sedan, coupe, hatchback, wagon | Town, 911 | 4 + paints | todo |
| Pickup and van | Town | 2 + paints | todo |
| Bus | Town | 1 | todo |
| Box truck, semi tractor, flatbed trailer | Town (truck image) | 3 | todo |
| Service vehicles (police, ambulance, tow truck) | 911 First Responders | 3 | todo |
| Townspeople (modular bodies, outfits) | Town 2, 911 | 6+ | todo |
| Water tower, church, windmill, courthouse | Town | 1 each | todo |
| Snow, autumn, spring variants of nature set | Nature 4 Seasons | per season | todo |
