// Shared 3-band toon light() for the Sancharam style.
// Half-lambert, shadows via ATTENUATION, no specular. Ambient comes from the Environment
// (cool lilac tint), so the shadow band reads as tinted, never grey.
// Band thresholds are global uniforms (project.godot [shader_globals]).

global uniform float toon_band_1;
global uniform float toon_band_2;
global uniform float toon_mid_level;
global uniform float toon_softness;

float toon_level(float intensity) {
	float s = max(toon_softness, 1e-4);
	float to_mid = smoothstep(toon_band_1 - s, toon_band_1 + s, intensity);
	float to_lit = smoothstep(toon_band_2 - s, toon_band_2 + s, intensity);
	return mix(mix(0.0, toon_mid_level, to_mid), 1.0, to_lit);
}

void light() {
	float half_lambert = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float intensity = half_lambert * ATTENUATION;
	// LIGHT_COLOR is pre-multiplied by PI in Godot 4; divide to keep energy 1.0 == albedo.
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * toon_level(intensity);
}
