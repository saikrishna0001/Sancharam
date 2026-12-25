// Gradient sky: zenith-to-horizon blend, flat ground colour below, sun disc from the
// first DirectionalLight3D, optional flat-shape clouds.
// What you should see: clean painterly gradient, a soft-edged pale yellow sun, chunky
// white cloud shapes with soft edges. No TIME: the sky feeds ambient light, and TIME would
// force a radiance update every frame. Drift clouds by animating cloud_offset from a script.
shader_type sky;

uniform vec4 zenith_color : source_color = vec4(0.322, 0.580, 0.851, 1.0);   // #5294D9
uniform vec4 horizon_color : source_color = vec4(0.800, 0.886, 0.941, 1.0);  // #CCE2F0
uniform vec4 ground_color : source_color = vec4(0.55, 0.6, 0.52, 1.0);
uniform float horizon_curve : hint_range(0.1, 4.0) = 0.7;
uniform vec4 sun_color : source_color = vec4(1.0, 0.914, 0.659, 1.0);        // #FFE9A8
uniform float sun_size : hint_range(0.0, 0.5) = 0.03;
uniform float sun_halo : hint_range(0.0, 1.0) = 0.25;
uniform bool clouds_enabled = true;
uniform vec4 cloud_color : source_color = vec4(0.98, 0.97, 0.95, 1.0);
uniform vec4 cloud_shadow_color : source_color = vec4(0.82, 0.86, 0.94, 1.0);
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.38;
uniform float cloud_scale = 1.6;
uniform vec2 cloud_offset = vec2(0.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = EYEDIR;
	float h = dir.y;
	vec3 col;
	if (h >= 0.0) {
		col = mix(horizon_color.rgb, zenith_color.rgb, pow(clamp(h, 0.0, 1.0), horizon_curve));
	} else {
		col = mix(horizon_color.rgb, ground_color.rgb, smoothstep(0.0, 0.08, -h));
	}

	if (clouds_enabled && h > 0.02) {
		// Project onto a flat cloud plane; flat colour with a crisp edge.
		vec2 uv = dir.xz / (h + 0.12) * cloud_scale + cloud_offset;
		float n = fbm(uv);
		float threshold = 1.0 - cloud_coverage;
		float edge = smoothstep(threshold, threshold + 0.06, n);
		float under = smoothstep(threshold + 0.04, threshold + 0.16, n);
		vec3 cloud = mix(cloud_shadow_color.rgb, cloud_color.rgb, under);
		float fade = smoothstep(0.02, 0.18, h);
		col = mix(col, cloud, edge * fade);
	}

	if (LIGHT0_ENABLED) {
		float c = clamp(dot(dir, LIGHT0_DIRECTION), -1.0, 1.0);
		float ang = acos(c);
		float disc = 1.0 - smoothstep(sun_size, sun_size + 0.004, ang);
		float halo = (1.0 - smoothstep(sun_size, sun_size * 4.0 + 0.05, ang)) * sun_halo;
		col = mix(col, sun_color.rgb, clamp(disc + halo, 0.0, 1.0));
	}

	COLOR = col;
}
