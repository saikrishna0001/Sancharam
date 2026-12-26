@tool
extends Node3D
## Lines up the traveller in every outfit, skin and hair colour, each holding one animation
## frame (idle, walk, run, fall), for comparing against the people references in the game's
## lighting. Open scenes/look_dev/character_gallery.tscn.

const TRAVELLER: PackedScene = preload("res://player/character/traveller.tscn")

## [outfit, skin, hair, backpack, animation, time]
const LINEUP: Array = [
	[0, 1, 0, true, &"idle", 0.0],
	[1, 0, 2, false, &"idle", 0.8],
	[2, 2, 0, false, &"idle", 1.6],
	[0, 0, 1, true, &"walk", 0.0],
	[1, 2, 0, false, &"walk", 0.25],
	[2, 1, 1, false, &"run", 0.0],
	[0, 1, 0, true, &"run", 0.38],
	[1, 1, 1, false, &"fall", 0.0],
]

@export var spacing: float = 1.1


func _ready() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	for i: int in LINEUP.size():
		var e: Array = LINEUP[i]
		var c := TRAVELLER.instantiate() as TravellerCharacter
		c.name = "Traveller%d" % i
		add_child(c)
		c.outfit = e[0]
		c.skin = e[1]
		c.hair = e[2]
		c.backpack = e[3]
		c.position = Vector3(i * spacing, 0.0, 0.0)
		var player: AnimationPlayer = c.get_animation_player()
		if player and player.has_animation(e[4]):
			player.play(e[4])
			player.seek(e[5], true)
			player.pause()
