class_name CharacterAnimator
extends Node
## Interface between the Player and whatever animates its model. The Player calls
## `update_motion` every physics tick (calls down); the animator reports foot contacts
## with `foot_planted` (signals up), which the Player turns into footstep events.
## Implementations: PlaceholderAnimator (primitive model, procedural). A rigged character
## from Blender gets an AnimationTree-based animator with the same interface (WP1.7).

signal foot_planted(side: int)  ## 0 = left, 1 = right

const LEFT: int = 0
const RIGHT: int = 1


## speed: horizontal speed in m/s. speed_ratio: 0 at rest, 1 at run speed.
## state: Player.State value. on_floor: grounded this tick.
func update_motion(_speed: float, _speed_ratio: float, _state: int, _on_floor: bool, _delta: float) -> void:
	pass


## Called once when the player lands; impact is 0..1 (1 = hard landing).
func on_landed(_impact: float) -> void:
	pass
