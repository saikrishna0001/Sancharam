class_name TimeOfDayPreset
extends Resource
## One look of the day (dawn, noon, golden hour, night): light, ambient, sky, fog and lamps.
## TimeOfDay holds a preset between `hold_from` and `hold_to` (clock hours, may wrap past
## midnight) and blends to the next preset in between. Values start from the tuned look-dev
## lighting (docs/STYLE_BIBLE.md section 4).

@export var id: StringName = &"noon"
@export_range(0.0, 24.0, 0.05) var hold_from: float = 12.0
@export_range(0.0, 24.0, 0.05) var hold_to: float = 12.0

@export_group("Light")
@export var light_color: Color = Color(1.0, 0.94, 0.85)
@export var light_energy: float = 1.3
@export var ambient_energy: float = 0.35
@export var ambient_color: Color = Color.WHITE
@export_range(0.0, 1.0) var ambient_sky_contribution: float = 1.0
@export var exposure: float = 0.85
## Shadow softness of the sun or moon. Day: soft edges that hide the exact outline (D-29).
## Night: the moon gives only a faint, very blurred shadow; lamps keep theirs.
@export_range(0.0, 1.0) var shadow_opacity: float = 1.0
@export_range(0.0, 10.0, 0.1) var shadow_blur: float = 2.6
@export_range(0.0, 10.0, 0.1) var shadow_angular_distance: float = 1.6

@export_group("Sky")
@export var zenith_color: Color = Color(0.322, 0.580, 0.851)
@export var horizon_color: Color = Color(0.800, 0.886, 0.941)
@export var ground_color: Color = Color(0.55, 0.6, 0.52)
@export var disc_color: Color = Color(1.0, 0.914, 0.659)
@export var disc_size: float = 0.03
@export var disc_halo: float = 0.25
@export var cloud_color: Color = Color(0.98, 0.97, 0.95)
@export var cloud_shadow_color: Color = Color(0.82, 0.86, 0.94)
@export_range(0.0, 1.0) var cloud_coverage: float = 0.38
@export_range(0.0, 1.0) var star_intensity: float = 0.0

@export_group("Fog")
@export var fog_color: Color = Color(0.82, 0.88, 0.94)
@export var fog_density: float = 0.0016
@export var fog_aerial_perspective: float = 0.5
@export var fog_sun_scatter: float = 0.0

@export_group("Lamps")
@export_range(0.0, 1.0) var lamp_level: float = 0.0  ## street, porch and window lights


## Writes the blend of a and b at t (0 = a, 1 = b) into this preset (no allocation).
func blend_from(a: TimeOfDayPreset, b: TimeOfDayPreset, t: float) -> void:
	light_color = a.light_color.lerp(b.light_color, t)
	light_energy = lerpf(a.light_energy, b.light_energy, t)
	ambient_energy = lerpf(a.ambient_energy, b.ambient_energy, t)
	ambient_color = a.ambient_color.lerp(b.ambient_color, t)
	ambient_sky_contribution = lerpf(a.ambient_sky_contribution, b.ambient_sky_contribution, t)
	exposure = lerpf(a.exposure, b.exposure, t)
	shadow_opacity = lerpf(a.shadow_opacity, b.shadow_opacity, t)
	shadow_blur = lerpf(a.shadow_blur, b.shadow_blur, t)
	shadow_angular_distance = lerpf(a.shadow_angular_distance, b.shadow_angular_distance, t)
	zenith_color = a.zenith_color.lerp(b.zenith_color, t)
	horizon_color = a.horizon_color.lerp(b.horizon_color, t)
	ground_color = a.ground_color.lerp(b.ground_color, t)
	disc_color = a.disc_color.lerp(b.disc_color, t)
	disc_size = lerpf(a.disc_size, b.disc_size, t)
	disc_halo = lerpf(a.disc_halo, b.disc_halo, t)
	cloud_color = a.cloud_color.lerp(b.cloud_color, t)
	cloud_shadow_color = a.cloud_shadow_color.lerp(b.cloud_shadow_color, t)
	cloud_coverage = lerpf(a.cloud_coverage, b.cloud_coverage, t)
	star_intensity = lerpf(a.star_intensity, b.star_intensity, t)
	fog_color = a.fog_color.lerp(b.fog_color, t)
	fog_density = lerpf(a.fog_density, b.fog_density, t)
	fog_aerial_perspective = lerpf(a.fog_aerial_perspective, b.fog_aerial_perspective, t)
	fog_sun_scatter = lerpf(a.fog_sun_scatter, b.fog_sun_scatter, t)
	lamp_level = lerpf(a.lamp_level, b.lamp_level, t)
