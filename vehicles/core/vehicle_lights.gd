class_name VehicleLights
extends Node
## Lamps of any vehicle (D-53). VehicleBase adds one; it finds the vehicle's lamps by name:
##   Headlight, HeadlightL, HeadlightR   glow while the headlights are on
##   Tail, TailL, TailR                  always glow; much brighter while braking (or handbrake)
##   IndicatorFL/FR/RL/RR (any name starting "Indicator" and ending L or R)   flash amber
##   HeadBeam* (SpotLight3D)             the light thrown ahead: off, low beam, high beam
## The bike's beam and front indicators sit on "Body/Steer", so they turn with the bars.
## Controls (PlayerVehicleInput): L headlights off -> low -> high -> off; Q / E left / right
## indicator (again to cancel; it also cancels itself once the turn is done); H hazards.
## Lamps swap between shared palette materials (pal_lamp_*), nothing is made per frame. Only
## the driven vehicle's beam casts shadows; beams fade out beyond 90-120 m.

enum Beam { OFF, LOW, HIGH }
enum Indicate { NONE, LEFT, RIGHT }

const BLINK_PERIOD: float = 0.7  ## s per flash (about 85 a minute)
const HEAD_OFF: Material = preload("res://shared/materials/pal_lamp_head_off.tres")
const HEAD_ON: Material = preload("res://shared/materials/pal_lamp_head_on.tres")
const TAIL: Material = preload("res://shared/materials/pal_lamp_tail.tres")
const TAIL_BRAKE: Material = preload("res://shared/materials/pal_lamp_tail_brake.tres")
const IND_OFF: Material = preload("res://shared/materials/pal_lamp_indicator_off.tres")
const IND_ON: Material = preload("res://shared/materials/pal_lamp_indicator_on.tres")
const CANCEL_TURN: float = 0.4  ## share of full lock that counts as having turned
const CANCEL_STRAIGHT: float = 0.12  ## back under this share: the indicator cancels

@export_group("Low beam")
@export var low_range: float = 45.0
@export var low_angle: float = 26.0
@export var low_energy: float = 5.0
@export var low_pitch_deg: float = -2.5  ## brightest about 10-30 m ahead, past the bonnet
@export var low_attenuation: float = 0.75  ## distance falloff
@export_group("High beam")
@export var high_range: float = 80.0
@export var high_angle: float = 22.0
@export var high_energy: float = 12.0
@export var high_attenuation: float = 0.55  ## distance falloff (low beam 1.0): it carries further
@export var high_pitch_deg: float = -0.8
@export_group("")
@export var beam_color: Color = Color(1.0, 0.95, 0.84)

var beam: Beam = Beam.OFF
var indicate: Indicate = Indicate.NONE
var hazard: bool = false
var braking: bool = false
var force_brake: bool = false  ## brake lamps held on (screenshots)
var flash_on: bool = false  ## the indicators' flash phase (also while none are on)

var _vehicle: VehicleBase
var _heads: Array[MeshInstance3D] = []
var _tails: Array[MeshInstance3D] = []
var _ind_left: Array[MeshInstance3D] = []
var _ind_right: Array[MeshInstance3D] = []
var _beams: Array[SpotLight3D] = []
var _beam_rest: Array[Basis] = []  ## each beam's mounting, aimed by `*_pitch_deg` on top
var _turned: bool = false
var _shown: int = -1  ## packed state last applied to the lamps
var _shadows: bool = false  ## beams cast shadows: only while someone drives this vehicle


func _ready() -> void:
	_vehicle = get_parent() as VehicleBase
	if _vehicle == null:
		return
	for n: Node in _vehicle.find_children("*", "", true, false):
		var mesh := n as MeshInstance3D
		var nm: String = n.name
		if mesh:
			if nm == "Headlight" or nm == "HeadlightL" or nm == "HeadlightR":
				_heads.append(mesh)
			elif nm == "Tail" or nm == "TailL" or nm == "TailR":
				_tails.append(mesh)
			elif nm.begins_with("Indicator"):
				(_ind_left if nm.ends_with("L") else _ind_right).append(mesh)
		elif n is SpotLight3D and nm.begins_with("HeadBeam"):
			var spot := n as SpotLight3D
			_beams.append(spot)
			_beam_rest.append(spot.transform.basis)
			spot.light_color = beam_color
			spot.shadow_enabled = false  # only the driven vehicle's beam (see _physics_process)
			spot.distance_fade_enabled = true  # another vehicle's beams far away cost nothing
			spot.distance_fade_begin = 90.0
			spot.distance_fade_length = 30.0
	_apply(true)


## L: off -> low -> high -> off.
func cycle_beam() -> void:
	beam = ((beam + 1) % Beam.size()) as Beam
	_apply_beam()


func set_beam(new_beam: Beam) -> void:
	beam = new_beam
	_apply_beam()


## Q / E: that side on, or off if it was already on.
func toggle_indicator(side: Indicate) -> void:
	indicate = Indicate.NONE if indicate == side else side
	_turned = false


func toggle_hazard() -> void:
	hazard = not hazard


## Which flashers are lit right now: Vector2i(left, right), 0 or 1.
func lit_indicators() -> Vector2i:
	if not flash_on:
		return Vector2i.ZERO
	return Vector2i(1 if hazard or indicate == Indicate.LEFT else 0, 1 if hazard or indicate == Indicate.RIGHT else 0)


static func beam_name(b: Beam) -> String:
	return ["", "LOW BEAM", "HIGH BEAM"][b]


func _physics_process(_delta: float) -> void:
	if _vehicle == null:
		return
	var input: VehicleInput = _vehicle.input
	if input and _vehicle.occupied:
		if input.lights_pressed:
			cycle_beam()
		if input.indicator_left_pressed:
			toggle_indicator(Indicate.LEFT)
		if input.indicator_right_pressed:
			toggle_indicator(Indicate.RIGHT)
		if input.hazard_pressed:
			toggle_hazard()
	_self_cancel()
	if _vehicle.occupied != _shadows:
		# A shadowed spot draws the scene again round it: worth it for the beam the player
		# looks along, not for every parked vehicle left with its lights on.
		_shadows = _vehicle.occupied
		for spot: SpotLight3D in _beams:
			spot.shadow_enabled = _shadows
	braking = force_brake or _vehicle.brake_pressure > 0.05 or (input != null and input.handbrake and _vehicle.occupied)
	flash_on = fmod(Time.get_ticks_msec() / 1000.0, BLINK_PERIOD) < BLINK_PERIOD * 0.5
	_apply(false)


## Like a real indicator stalk: once the wheel has turned that way and come back, it clicks off.
func _self_cancel() -> void:
	if indicate == Indicate.NONE or _vehicle.config == null:
		return
	var lock: float = maxf(deg_to_rad(_vehicle.config.max_steer_deg), 0.01)
	var share: float = _vehicle.steer_angle / lock * (1.0 if indicate == Indicate.LEFT else -1.0)  # + = left
	if share > CANCEL_TURN:
		_turned = true
	elif _turned and share < CANCEL_STRAIGHT:
		indicate = Indicate.NONE
		_turned = false


func _apply(force: bool) -> void:
	var lit: Vector2i = lit_indicators()
	var state: int = int(beam != Beam.OFF) | (int(braking) << 1) | (lit.x << 2) | (lit.y << 3)
	if state == _shown and not force:
		return
	_shown = state
	for m: MeshInstance3D in _heads:
		m.material_override = HEAD_ON if beam != Beam.OFF else HEAD_OFF
	for m: MeshInstance3D in _tails:
		m.material_override = TAIL_BRAKE if braking else TAIL
	for m: MeshInstance3D in _ind_left:
		m.material_override = IND_ON if lit.x == 1 else IND_OFF
	for m: MeshInstance3D in _ind_right:
		m.material_override = IND_ON if lit.y == 1 else IND_OFF
	if force:
		_apply_beam()


func _apply_beam() -> void:
	var high: bool = beam == Beam.HIGH
	for i: int in _beams.size():
		var spot: SpotLight3D = _beams[i]
		spot.visible = beam != Beam.OFF
		spot.spot_range = high_range if high else low_range
		spot.spot_angle = high_angle if high else low_angle
		var power: float = _vehicle.config.headlight_power if _vehicle and _vehicle.config else 1.0
		spot.light_energy = (high_energy if high else low_energy) * power
		spot.spot_attenuation = high_attenuation if high else low_attenuation
		spot.transform.basis = _beam_rest[i] * Basis(Vector3.RIGHT, deg_to_rad(high_pitch_deg if high else low_pitch_deg))
