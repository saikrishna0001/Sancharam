extends Node3D
## The 1 km valley region (WP1.2): Terrain3D ground, scattered nature kit, the farmstead
## (WP1.3b), grass around the player. Terrain collision is generated around the player (dynamic mode).
## Also answers "what surface is here?" for footsteps (group "surface_provider").

const SURFACE_BY_TEXTURE: Array[StringName] = [&"grass", &"grass", &"dirt", &"rock", &"gravel"]

@onready var _terrain: Terrain3D = $Terrain3D
@onready var _grass: GrassField = $GrassField
@onready var _farm: ValleyFarm = $Farm

var _layout := ValleyLayout.new()


func _ready() -> void:
	add_to_group(&"surface_provider")
	if Engine.is_editor_hint():
		return
	# The player registers itself in its own _ready, which runs after ours: look it up next frame.
	_attach_player.call_deferred()
	_grass.height_fn = func(x: float, z: float) -> float:
		return _terrain.data.get_height(Vector3(x, 0.0, z))
	_grass.density_fn = _grass_density
	_grass.dryness_fn = _layout.dry_patch


func _attach_player() -> void:
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if player:
		_terrain.collision_target = player
		_grass.target = player
	else:
		push_warning("Valley: no node in group 'player'; grass and terrain collision follow the camera")


## Terrain height at a world position (NaN outside the terrain).
func height_at(x: float, z: float) -> float:
	return _terrain.data.get_height(Vector3(x, 0.0, z))


## Ground surface for footsteps at a world position.
func surface_at(pos: Vector3) -> StringName:
	var test: StringName = ValleyLayout.test_surface(pos.x, pos.z)
	if test != &"":
		return test
	var tex: Vector3 = _terrain.data.get_texture_id(pos)
	if not tex.is_finite():
		return &"grass"
	var id: int = int(tex.x) if tex.z < 0.5 else int(tex.y)  # base, or overlay when it dominates
	return SURFACE_BY_TEXTURE[clampi(id, 0, SURFACE_BY_TEXTURE.size() - 1)]


func _grass_density(x: float, z: float) -> float:
	if ValleyLayout.path_offset(x, z) < ValleyLayout.PATH_HALF_WIDTH + 0.3:
		return 0.0
	if Vector2(x, z).distance_to(_layout.clearing_center) < 13.0:
		return 0.0
	if _farm.blocks_grass(x, z):
		return 0.0
	if ValleyLayout.in_test_grounds(x, z, 1.0):
		return 0.0
	var nrm: Vector3 = _terrain.data.get_normal(Vector3(x, 0.0, z))
	var flat: float = smoothstep(0.75, 0.92, nrm.y) if nrm.is_finite() else 0.0
	var shade: float = 1.0 - _layout.forest_density(x, z) * 0.6
	var edge: float = smoothstep(ValleyLayout.PATH_HALF_WIDTH, ValleyLayout.PATH_HALF_WIDTH + 3.0, ValleyLayout.path_offset(x, z))
	return flat * shade * lerpf(0.5, 1.0, edge) * (1.0 - ValleyLayout.rim_factor(x, z))
