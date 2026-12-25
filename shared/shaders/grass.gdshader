// Grass blades (MultiMesh). Base-to-tip colour gradient, world-space wind sway,
// double-sided, standard PBR lighting like everything else, fog-compatible.
// What you should see: a soft field going from dark green at the root to light green
// at the tips, rippling in slow waves. Blade height comes from mesh UV.y (0 root, 1 tip).
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform vec4 base_color : source_color = vec4(0.29, 0.39, 0.2, 1.0);      // #4A6333
uniform vec4 tip_color : source_color = vec4(0.55, 0.62, 0.33, 1.0);     // #8C9E54
uniform float wind_strength = 0.18;
uniform float wind_speed = 1.3;
uniform float wind_scale = 0.12;
uniform vec2 wind_direction = vec2(1.0, 0.35);
// Per-instance colour (MultiMesh use_colors) is blended in by this amount.
uniform float instance_tint : hint_range(0.0, 1.0) = 0.5;

varying float v_tip;

void vertex() {
	v_tip = UV.y;
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 wdir = normalize(wind_direction + vec2(1e-4));
	float phase = dot(world.xz, wdir) * wind_scale * 6.2831 - TIME * wind_speed;
	float gust = sin(phase) * 0.7 + sin(phase * 2.3 + 1.7) * 0.3;
	float bend = gust * wind_strength * v_tip * v_tip;
	// Convert the world-space push into model space so instance rotation doesn't matter.
	// Instances use rotation + uniform scale, so inverse(m) == transpose(m) / scale^2.
	mat3 m = mat3(MODEL_MATRIX);
	float inv_scale_sq = 1.0 / max(dot(m[0], m[0]), 1e-6);
	vec3 push_world = vec3(wdir.x, 0.0, wdir.y) * bend;
	VERTEX += transpose(m) * push_world * inv_scale_sq;
	// Soft up-facing normal: blades shade like the ground they grow from.
	NORMAL = normalize(transpose(m) * vec3(0.0, 1.0, 0.0));
}

void fragment() {
	vec3 col = mix(base_color.rgb, tip_color.rgb, v_tip);
	col = mix(col, col * COLOR.rgb, instance_tint);
	ALBEDO = col;
	ROUGHNESS = 0.9;
	// Darken the roots slightly: cheap contact shadow inside the clump.
	AO = mix(0.55, 1.0, v_tip);
	AO_LIGHT_AFFECT = 0.4;
	// Undo Godot's back-face normal flip: both sides of a blade shade like the ground.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
