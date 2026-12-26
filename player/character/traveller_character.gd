@tool
class_name TravellerCharacter
extends Node3D
## The rigged player character: player/character/traveller.glb, built by
## source_art/characters/build_traveller.py. One body with three outfits and an optional
## backpack; skin and hair colours are swapped with surface material overrides.
## Animations (idle, walk, run, fall) are driven by RiggedAnimator.

enum Outfit { TRAVELLER, CASUAL, HIKER }
enum SkinTone { LIGHT, MID, DARK }
enum Hair { DARK, BROWN, BLOND }

const OUTFIT_NODES: Array[String] = ["outfit_a", "outfit_b", "outfit_c"]
const RECOLOURED_NODES: Array[String] = ["head", "outfit_a", "outfit_b", "outfit_c"]
const SKIN_MATERIALS: Array[Material] = [
	preload("res://shared/materials/pal_skin_light.tres"),
	preload("res://shared/materials/pal_skin_mid.tres"),
	preload("res://shared/materials/pal_skin_dark.tres"),
]
const HAIR_MATERIALS: Array[Material] = [
	preload("res://shared/materials/pal_hair_dark.tres"),
	preload("res://shared/materials/pal_hair_brown.tres"),
	preload("res://shared/materials/pal_hair_blond.tres"),
]

@export var outfit: Outfit = Outfit.TRAVELLER:
	set(value):
		outfit = value
		_apply()
@export var skin: SkinTone = SkinTone.MID:
	set(value):
		skin = value
		_apply()
@export var hair: Hair = Hair.DARK:
	set(value):
		hair = value
		_apply()
@export var backpack: bool = true:
	set(value):
		backpack = value
		_apply()


func _ready() -> void:
	_apply()


func get_animation_player() -> AnimationPlayer:
	return find_child("AnimationPlayer", true, false) as AnimationPlayer


func _apply() -> void:
	if not is_node_ready():
		return
	for i: int in OUTFIT_NODES.size():
		var part: MeshInstance3D = _mesh(OUTFIT_NODES[i])
		if part:
			part.visible = i == outfit
	var pack: MeshInstance3D = _mesh("backpack")
	if pack:
		pack.visible = backpack
	for node_name: String in RECOLOURED_NODES:
		var mi: MeshInstance3D = _mesh(node_name)
		if mi == null or mi.mesh == null:
			continue
		for s: int in mi.mesh.get_surface_count():
			match _material_key(mi.mesh.surface_get_material(s)):
				"pal_skin_mid":
					mi.set_surface_override_material(s, SKIN_MATERIALS[skin])
				"pal_hair_dark":
					mi.set_surface_override_material(s, HAIR_MATERIALS[hair])


func _mesh(node_name: String) -> MeshInstance3D:
	return find_child(node_name, true, false) as MeshInstance3D


## Palette name of an imported surface material: the linked .tres file name, or the glTF name.
static func _material_key(mat: Material) -> String:
	if mat == null:
		return ""
	if not mat.resource_path.is_empty() and not mat.resource_path.contains("::"):
		return mat.resource_path.get_file().get_basename()
	return mat.resource_name.get_slice(".", 0)
