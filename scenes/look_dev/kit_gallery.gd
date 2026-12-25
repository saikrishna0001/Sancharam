@tool
extends Node3D
## Lays out every model in `kit_dir` in a row with palette materials applied, for reviewing
## Blender exports in the game's lighting. Open scenes/look_dev/kit_gallery.tscn.

@export_dir var kit_dir: String = "res://world/kits/nature"
@export var spacing: float = 4.5
@export var per_row: int = 7


func _ready() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var files: PackedStringArray = DirAccess.get_files_at(kit_dir)
	var n: int = 0
	for file: String in files:
		if not file.ends_with(".glb"):
			continue
		var mesh: Mesh = PaletteMaterials.load_mesh(kit_dir.path_join(file))
		if mesh == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = file.get_basename()
		mi.mesh = mesh
		mi.position = Vector3((n % per_row) * spacing, 0.0, (n / per_row) * spacing * 1.6)
		add_child(mi)
		n += 1
