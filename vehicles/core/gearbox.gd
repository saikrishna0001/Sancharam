class_name Gearbox
extends RefCounted
## Automatic gearbox with hysteresis: shifts up above `shift_up_rpm` at full throttle (earlier
## at part throttle, down to `shift_down_rpm` + `light_shift_margin`, but only when the next
## gear keeps the engine clear of the downshift point), down below `shift_down_rpm`, never twice within `shift_time` + a short lockout, and cuts drive
## while a shift is in progress. Gear 0 is neutral, -1 is reverse, 1.. are forward gears.

var ratios: PackedFloat32Array
var final_drive: float = 3.7
var shift_up_rpm: float = 5600.0
var shift_down_rpm: float = 2600.0
var shift_time: float = 0.25
var light_shift_margin: float = 1200.0  ## rpm above shift_down_rpm for part-throttle upshifts
var gear: int = 1
var shifting: float = 0.0  ## seconds left in the current shift
var _lockout: float = 0.0


func _init(config_ratios: PackedFloat32Array = PackedFloat32Array([3.4, 2.1, 1.45, 1.1, 0.88]),
		final: float = 3.7) -> void:
	ratios = config_ratios
	final_drive = final


func top_gear() -> int:
	return ratios.size()


## Overall ratio from engine to wheel for the current gear (negative in reverse).
func total_ratio(reverse_ratio: float = 3.2) -> float:
	if gear > 0:
		return ratios[gear - 1] * final_drive
	if gear < 0:
		return -reverse_ratio * final_drive
	return 0.0


## Drive is cut while shifting.
func drive_factor() -> float:
	return 0.0 if shifting > 0.0 else 1.0


## Picks the gear for this tick. `rpm` is the engine speed the current gear gives,
## `want_reverse` asks for reverse (only granted when nearly stopped).
func update(rpm: float, speed_forward: float, throttle: float, want_reverse: bool, delta: float) -> void:
	shifting = maxf(shifting - delta, 0.0)
	_lockout = maxf(_lockout - delta, 0.0)
	if want_reverse and absf(speed_forward) < 1.0:
		_set_gear(-1)
		return
	if gear <= 0:
		if throttle > 0.05 or speed_forward > 1.0:
			_set_gear(1)
		return
	if _lockout > 0.0:
		return
	var up_rpm: float = lerpf(shift_down_rpm + light_shift_margin, shift_up_rpm, clampf(throttle, 0.0, 1.0))
	if rpm > up_rpm and gear < top_gear() and throttle > 0.05 \
			and rpm * ratios[gear] / ratios[gear - 1] > shift_down_rpm + 300.0:
		_set_gear(gear + 1)
	elif rpm < shift_down_rpm and gear > 1:
		_set_gear(gear - 1)


func _set_gear(next: int) -> void:
	if next == gear:
		return
	gear = next
	shifting = shift_time
	_lockout = shift_time + 0.35
