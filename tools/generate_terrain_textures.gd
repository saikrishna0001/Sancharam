extends SceneTree
## Generates the terrain ground textures (Terrain3D format) from the palette:
##   world/surfaces/terrain/<name>_albedo.png  RGB colour, A height (for height blending)
##   world/surfaces/terrain/<name>_normal.png  RGB normal (OpenGL, from the height), A roughness
## Small, soft, tileable textures: the style uses low-contrast detail, not photo textures.
##   godot --headless --path . -s tools/generate_terrain_textures.gd

const SIZE: int = 512
const OUT: String = "res://world/surfaces/terrain/"

## name: [base colour, dark variation, light variation, detail scale, speckle amount, roughness, normal strength]
const SURFACES: Dictionary = {
	"grass": [Color("#6F8A5A"), Color("#5C764A"), Color("#879C6C"), 6.0, 0.25, 0.95, 1.2],
	"grass_dry": [Color("#9A9868"), Color("#837F56"), Color("#ADA77A"), 6.0, 0.3, 0.95, 1.2],
	"dirt": [Color("#8E6E4E"), Color("#755A40"), Color("#A3825F"), 5.0, 0.45, 0.9, 2.0],
	"rock": [Color("#8A847C"), Color("#6F6A64"), Color("#A8A097"), 3.0, 0.2, 0.85, 3.5],
	"gravel": [Color("#9C9284"), Color("#7E766A"), Color("#B5AC9E"), 10.0, 0.8, 0.9, 2.5],
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var seed_value: int = 1
	for key: String in SURFACES:
		var spec: Array = SURFACES[key]
		_make(key, spec, seed_value)
		seed_value += 17
	quit()


func _noise(seed_value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency
	n.fractal_octaves = octaves
	return n


## Tileable sample: blend four offset copies so the texture wraps seamlessly.
func _tile(n: FastNoiseLite, x: float, y: float) -> float:
	var s: float = float(SIZE)
	var u: float = x / s
	var v: float = y / s
	var a: float = n.get_noise_2d(x, y)
	var b: float = n.get_noise_2d(x - s, y)
	var c: float = n.get_noise_2d(x, y - s)
	var d: float = n.get_noise_2d(x - s, y - s)
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)


func _make(key: String, spec: Array, seed_value: int) -> void:
	var base: Color = spec[0]
	var dark: Color = spec[1]
	var light: Color = spec[2]
	var detail: float = spec[3]
	var speckle: float = spec[4]
	var rough: float = spec[5]
	var strength: float = spec[6]
	var big: FastNoiseLite = _noise(seed_value, 0.004 * detail, 3)
	var fine: FastNoiseLite = _noise(seed_value + 1, 0.03 * detail, 2)
	var spot: FastNoiseLite = _noise(seed_value + 2, 0.09 * detail, 1)
	var heights := PackedFloat32Array()
	heights.resize(SIZE * SIZE)
	var albedo := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y: int in SIZE:
		for x: int in SIZE:
			var b: float = _tile(big, x, y) * 0.5 + 0.5
			var f: float = _tile(fine, x, y) * 0.5 + 0.5
			var sp: float = _tile(spot, x, y) * 0.5 + 0.5
			var col: Color = base.lerp(dark, clampf((0.5 - b) * 1.6, 0.0, 1.0))
			col = col.lerp(light, clampf((b - 0.55) * 1.6, 0.0, 1.0))
			col = col.lerp(dark if f < 0.5 else light, absf(f - 0.5) * 0.5)
			var pebble: float = smoothstep(0.62, 0.72, sp) * speckle
			col = col.lerp(light, pebble * 0.6)
			var h: float = clampf(b * 0.45 + f * 0.35 + pebble * 0.4, 0.0, 1.0)
			heights[y * SIZE + x] = h
			albedo.set_pixel(x, y, Color(col.r, col.g, col.b, h))
	var normal := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y: int in SIZE:
		for x: int in SIZE:
			var hl: float = heights[y * SIZE + posmod(x - 1, SIZE)]
			var hr: float = heights[y * SIZE + posmod(x + 1, SIZE)]
			var hu: float = heights[posmod(y - 1, SIZE) * SIZE + x]
			var hd: float = heights[posmod(y + 1, SIZE) * SIZE + x]
			var nrm := Vector3((hl - hr) * strength, (hu - hd) * strength, 1.0).normalized()
			# OpenGL convention (green up), as Terrain3D expects.
			var r: float = rough + (heights[y * SIZE + x] - 0.5) * 0.08
			normal.set_pixel(x, y, Color(nrm.x * 0.5 + 0.5, -nrm.y * 0.5 + 0.5, nrm.z * 0.5 + 0.5, clampf(r, 0.0, 1.0)))
	albedo.save_png(OUT + key + "_albedo.png")
	normal.save_png(OUT + key + "_normal.png")
	print("textures: ", key)
