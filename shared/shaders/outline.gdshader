// Inverted-hull ink outline with constant screen-space width.
// What you should see: a thin ink-purple (#2B2438) line around silhouettes, the same
// thickness near and far. Width = global outline_width in pixels at 1080p; 0 hides it.
// Limits: on hard-edged meshes (cubes) normal extrusion splits at corners. Use
// extrude_mode 1 (radial) for convex blobs, or bake smoothed normals into vertex
// colour in Blender and use extrude_mode 2.
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, fog_disabled;

global uniform float outline_width;
global uniform vec4 outline_color;

// Per-material multiplier on the global width.
uniform float width_scale = 1.0;
// 0 = mesh normals, 1 = radial from the mesh origin, 2 = smoothed normals in COLOR.rgb.
uniform int extrude_mode : hint_range(0, 2) = 0;

void vertex() {
	vec3 dir = NORMAL;
	if (extrude_mode == 1) {
		dir = VERTEX;
	} else if (extrude_mode == 2) {
		dir = COLOR.rgb * 2.0 - 1.0;
	}
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	float px = outline_width * width_scale * VIEWPORT_SIZE.y / 1080.0;
	if (px <= 0.0) {
		// Push every vertex outside the clip volume: nothing is drawn.
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		vec3 view_dir = (MODELVIEW_MATRIX * vec4(dir, 0.0)).xyz;
		vec2 screen_dir = (PROJECTION_MATRIX * vec4(view_dir, 0.0)).xy * VIEWPORT_SIZE;
		float len = length(screen_dir);
		vec2 offset = len > 1e-5 ? screen_dir / len : vec2(0.0);
		clip.xy += offset * px * 2.0 / VIEWPORT_SIZE * clip.w;
		POSITION = clip;
	}
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
