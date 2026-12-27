// Tyre marks (vehicles/core/tyre_marks.gd): one strip per instance.
// INSTANCE_CUSTOM: x = birth time, y = life (s), z = strength 0..1, w = random seed.
// COLOR: the surface's mark colour. Marks fade over the second half of their life.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;

uniform float now = 0.0;

varying float v_alpha;
varying float v_seed;

void vertex() {
	float age = now - INSTANCE_CUSTOM.x;
	float life = max(INSTANCE_CUSTOM.y, 0.01);
	v_alpha = INSTANCE_CUSTOM.z * (1.0 - smoothstep(life * 0.4, life, age));
	v_seed = INSTANCE_CUSTOM.w;
}

void fragment() {
	// Soft edges across the tyre, and a faint tread pattern along it.
	float edge = smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
	float tread = 0.85 + 0.15 * step(0.5, fract(UV.y * 3.0 + v_seed));
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	ALPHA = clamp(v_alpha * edge * tread, 0.0, 0.9);
}
