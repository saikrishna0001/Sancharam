extends SceneTree
## Builds the Terrain3D data for the 1 km valley from ValleyLayout and saves it:
##   world/regions/valley/terrain/        region files (heights, texture control, colour)
##   world/regions/valley/valley_assets.tres    the 5 ground textures
##   world/regions/valley/valley_material.tres  terrain material settings
##   godot --headless --path . -s tools/build_valley.gd
## Re-running overwrites hand sculpting done in the editor: run it only to regenerate.

const DIR: String = "res://world/regions/valley/"
const TEX: String = "res://world/surfaces/terrain/"
## name, uv scale (bigger = smaller pattern), roughness modifier
const TEXTURES: Array = [
	["grass", 0.12, 0.0],
	["grass_dry", 0.12, 0.0],
	["dirt", 0.18, 0.0],
	["rock", 0.08, 0.0],
	["gravel", 0.2, 0.0],
]


func _initialize() -> void:
	_build.call_deferred()


func _build() -> void:
	var t0: int = Time.get_ticks_msec()
	var layout := ValleyLayout.new()
	var n: int = ValleyLayout.SIZE
	var origin := Vector2(-ValleyLayout.HALF, -ValleyLayout.HALF)
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	for j: int in n:
		for i: int in n:
			heights[j * n + i] = layout.height(origin.x + i, origin.y + j)
	var height_img := Image.create_empty(n, n, false, Image.FORMAT_RF)
	var control_img := Image.create_empty(n, n, false, Image.FORMAT_RF)
	var color_img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	var macro: FastNoiseLite = ValleyLayout._noise(99, 0.02, 2)
	for j: int in n:
		for i: int in n:
			var x: float = origin.x + i
			var z: float = origin.y + j
			var h: float = heights[j * n + i]
			height_img.set_pixel(i, j, Color(h, 0.0, 0.0, 1.0))
			# Slope from neighbouring heights (1 m spacing).
			var hx: float = heights[j * n + mini(i + 1, n - 1)] - heights[j * n + maxi(i - 1, 0)]
			var hz: float = heights[mini(j + 1, n - 1) * n + i] - heights[maxi(j - 1, 0) * n + i]
			var slope: float = Vector2(hx, hz).length() * 0.5  # rise per metre
			control_img.set_pixel(i, j, Color(_control(layout, x, z, slope), 0.0, 0.0, 1.0))
			var m: float = macro.get_noise_2d(x, z) * 0.06
			color_img.set_pixel(i, j, Color(0.97 + m, 0.97 + m, 0.97 + m * 0.5, 0.5))
	print("valley: maps built in %d ms" % (Time.get_ticks_msec() - t0))

	var terrain := Terrain3D.new()
	terrain.region_size = Terrain3D.SIZE_256
	root.add_child(terrain)
	terrain.assets = _assets()
	terrain.material = _material()
	terrain.data.import_images([height_img, control_img, color_img], Vector3(origin.x, 0.0, origin.y), 0.0, 1.0)
	var dir: String = DIR + "terrain"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(f)))
	terrain.data.save_directory(dir)
	ResourceSaver.save(terrain.assets, DIR + "valley_assets.tres")
	ResourceSaver.save(terrain.material, DIR + "valley_material.tres")
	print("valley: %d regions saved, height range %s, total %d ms" % [
		terrain.data.get_region_count(), str(terrain.data.get_height_range()), Time.get_ticks_msec() - t0])
	quit()


## Texture control per pixel: grass or dry grass base, rock overlay on slopes, dirt path,
## gravel in the clearing. Encoded with Terrain3DUtil (bit-packed uint stored as float).
func _control(layout: ValleyLayout, x: float, z: float, slope: float) -> float:
	var base: int = ValleyLayout.TEX_GRASS
	var overlay: int = ValleyLayout.TEX_GRASS_DRY
	var blend: float = layout.dry_patch(x, z) * 0.6 * (1.0 - ValleyLayout.hill_factor(x, z) * 0.5)
	var rock: float = smoothstep(0.55, 0.85, slope) + ValleyLayout.rim_factor(x, z) * smoothstep(0.35, 0.6, slope)
	if rock > blend:
		overlay = ValleyLayout.TEX_ROCK
		blend = clampf(rock, 0.0, 1.0)
	var path: float = 1.0 - smoothstep(ValleyLayout.PATH_HALF_WIDTH - 0.4, ValleyLayout.PATH_HALF_WIDTH + 0.6, ValleyLayout.path_offset(x, z))
	if path > 0.0:
		base = ValleyLayout.TEX_DIRT
		overlay = ValleyLayout.TEX_GRASS
		blend = 1.0 - path
	var d: float = Vector2(x, z).distance_to(layout.clearing_center)
	if d < 14.0:
		base = ValleyLayout.TEX_GRAVEL
		overlay = ValleyLayout.TEX_GRASS
		blend = smoothstep(9.0, 14.0, d)
	# Test grounds: a dirt pad, gravel along the water crossing's lane, grass at the edges.
	if ValleyLayout.in_test_grounds(x, z, 2.0):
		var edge: float = 1.0 - ValleyLayout.test_ground_factor(x, z)
		base = ValleyLayout.TEX_GRAVEL if absf(x - ValleyLayout.FORD_X) < ValleyLayout.FORD_HALF_WIDTH + 0.5 \
				and ValleyLayout.in_test_grounds(x, z) else ValleyLayout.TEX_DIRT
		overlay = ValleyLayout.TEX_GRASS
		blend = smoothstep(0.0, 0.6, edge) if not ValleyLayout.in_test_grounds(x, z) else 0.0
	var bits: int = Terrain3DUtil.enc_base(base) | Terrain3DUtil.enc_overlay(overlay) | Terrain3DUtil.enc_blend(int(clampf(blend, 0.0, 1.0) * 255.0))
	return Terrain3DUtil.as_float(bits)


func _assets() -> Terrain3DAssets:
	var assets := Terrain3DAssets.new()
	for k: int in TEXTURES.size():
		var spec: Array = TEXTURES[k]
		var tex := Terrain3DTextureAsset.new()
		tex.name = spec[0]
		tex.id = k
		tex.albedo_texture = load(TEX + spec[0] + "_albedo.png")
		tex.normal_texture = load(TEX + spec[0] + "_normal.png")
		tex.uv_scale = spec[1]
		tex.roughness = spec[2]
		tex.detiling_rotation = 0.2
		assets.set_texture_asset(k, tex)
	return assets


func _material() -> Terrain3DMaterial:
	var mat := Terrain3DMaterial.new()
	mat.auto_shader_enabled = false
	# Terrain3D's macro variation tints the ground (greenish by default); the colour map adds
	# our own subtle variation instead.
	mat.macro_variation_enabled = false
	mat.world_background = Terrain3DMaterial.NONE
	return mat
