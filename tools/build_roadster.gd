extends SceneTree
## Builds vehicles/roadster/roadster.tscn (WP2.8): a second motorbike, the Roadster. It reuses
## the hero bike's rig from vehicles/bike/bike.tscn (physics, wheels, collision, rider seat,
## IK markers, shocks, kickstand, pegs) and puts the Roadster model from
## vehicles/roadster/roadster_parts.glb (source_art/vehicles/build_roadster.py) in place of its
## primitive meshes. The hero bike is not changed.
## Part meshes are saved to vehicles/roadster/meshes/<part>.res (they use the shared palette
## materials). The Roadster's own tuning lives in vehicles/roadster/roadster_config.tres
## (made once from the hero bike's; later runs keep it).
##   godot --headless --path . -s tools/build_roadster.gd

const SRC_SCENE: String = "res://vehicles/bike/bike.tscn"
const SRC_CONFIG: String = "res://vehicles/bike/bike_config.tres"
const PARTS: String = "res://vehicles/roadster/roadster_parts.glb"
const OUT_DIR: String = "res://vehicles/roadster/"
## The hero bike's meshes the model replaces.
const REMOVE: Array[String] = ["Body/Frame", "Body/Engine", "Body/Tank", "Body/@MeshInstance3D@2",
	"Body/FenderRear", "Body/Exhaust", "Body/Tail", "Body/IndicatorRL", "Body/IndicatorRR",
	"Body/Steer/ForkLeft", "Body/Steer/ForkRight", "Body/Steer/Handlebar", "Body/Steer/GripLeft",
	"Body/Steer/GripRight", "Body/Steer/Headlight", "Body/Steer/IndicatorFL", "Body/Steer/IndicatorFR",
	"WheelFront/Visual/WheelFront", "WheelFront/Visual/HubFront", "WheelRear/Visual/WheelRear",
	"WheelRear/Visual/HubRear"]
## Model part -> the rig node it rides on (as a child named "Model").
const MODELS: Dictionary = {"body": "Body", "steer": "Body/Steer", "wheel_front": "WheelFront/Visual",
	"wheel_rear": "WheelRear/Visual", "swingarm": "Body/Swingarm"}
## Fork lower legs: the rig moves these nodes with the front axle, so they take the mesh.
const SLIDERS: Dictionary = {"slider_l": "Body/Steer/ForkSliderL", "slider_r": "Body/Steer/ForkSliderR"}
## Lamps keep their names (VehicleLights finds them) under the same frame as in the model.
const LAMPS: Dictionary = {"Headlight": "Body/Steer", "IndicatorFL": "Body/Steer", "IndicatorFR": "Body/Steer",
	"Tail": "Body", "IndicatorRL": "Body", "IndicatorRR": "Body"}
## The hero bike's own shocks and kickstand stay (the rig moves them); repainted to match.
const REPAINT: Dictionary = {"Body": "pal_paint_black", "Rod": "pal_chrome", "Coil": "pal_chrome",
	"Leg": "pal_paint_black", "Foot": "pal_paint_black"}
## Shadow-only stand-ins (each a merge of the parts on that node): every visible mesh of the
## Roadster casts no shadow of its own, so the shadow maps cost 2 draws a cascade, not ~60.
const SHADOWS: Dictionary = {"shadow_body": "Body", "shadow_steer": "Body/Steer"}
## Kept for the rig only: their box length sets the swingarm's reach (Motorbike).
const HIDE: Array[String] = ["Body/Swingarm/ArmL", "Body/Swingarm/ArmR"]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR + "meshes")
	var cfg_path: String = OUT_DIR + "roadster_config.tres"
	if not FileAccess.file_exists(cfg_path):
		var cfg: VehicleConfig = (load(SRC_CONFIG) as VehicleConfig).duplicate()
		_check(ResourceSaver.save(cfg, cfg_path), cfg_path)
	var root := (load(SRC_SCENE) as PackedScene).instantiate() as Motorbike
	root.scene_file_path = ""  # a scene of its own, not an instance of the hero bike
	root.name = "Roadster"
	root.config = load(cfg_path) as VehicleConfig
	for path: String in REMOVE:
		var n: Node = root.get_node_or_null(path)
		if n == null:
			push_error("build_roadster: %s not found in the hero bike" % path)
			continue
		n.get_parent().remove_child(n)
		n.free()
	for holder: String in ["Body/ShockL", "Body/ShockR", "Body/Kickstand"]:
		for child: Node in root.get_node(holder).get_children():
			var mesh := child as MeshInstance3D
			var key: String = String(child.name).rstrip("0123456789")
			if mesh and REPAINT.has(key):
				mesh.material_override = load("res://shared/materials/%s.tres" % REPAINT[key])
	for path: String in HIDE:
		(root.get_node(path) as Node3D).visible = false
	var parts: Node = (load(PARTS) as PackedScene).instantiate()
	for part: String in MODELS:
		var mi := MeshInstance3D.new()
		mi.name = "Model"
		mi.mesh = _save_mesh(parts, part)
		_attach(root, MODELS[part], mi)
	for part: String in SLIDERS:
		var slider := root.get_node(SLIDERS[part]) as MeshInstance3D
		slider.mesh = _save_mesh(parts, part)
		slider.material_override = null
		for i: int in slider.get_surface_override_material_count():
			slider.set_surface_override_material(i, null)
	for lamp: String in LAMPS:
		var src := parts.find_child(lamp, true, false) as MeshInstance3D
		var mi := MeshInstance3D.new()
		mi.name = lamp
		mi.mesh = _save_mesh(parts, lamp)
		mi.transform = src.transform  # relative to its part, which sits on the same rig node
		_attach(root, LAMPS[lamp], mi)
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: String in SHADOWS:
		var mi := MeshInstance3D.new()
		mi.name = "Shadow"
		mi.mesh = _save_mesh(parts, part)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_attach(root, SHADOWS[part], mi)
	var packed := PackedScene.new()
	_check(packed.pack(root), "pack")
	_check(ResourceSaver.save(packed, OUT_DIR + "roadster.tscn"), OUT_DIR + "roadster.tscn")
	parts.free()
	root.free()
	quit()


func _save_mesh(parts: Node, part: String) -> Mesh:
	var src := parts.find_child(part, true, false) as MeshInstance3D
	if src == null:
		push_error("build_roadster: part %s missing from %s" % [part, PARTS])
		return null
	var path: String = OUT_DIR + "meshes/%s.res" % part.to_snake_case()
	var mesh: Mesh = src.mesh.duplicate()
	_check(ResourceSaver.save(mesh, path), path)
	return load(path) as Mesh


func _attach(root: Node, parent_path: String, node: Node3D) -> void:
	root.get_node(parent_path).add_child(node)
	node.owner = root


func _check(err: Error, what: String) -> void:
	if err != OK:
		push_error("build_roadster: %s: %s" % [what, error_string(err)])
