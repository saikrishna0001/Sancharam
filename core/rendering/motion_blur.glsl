#[compute]
#version 450

// MotionBlurEffect, pass 2: smears each pixel along its own screen motion.
// Geometry moves by the velocity buffer (camera and object motion together), so what the
// camera follows (the vehicle, its rider) hardly moves on screen and stays sharp. The sky
// writes no velocity: it is infinitely far, so only the camera turning moves it, and that
// is reprojected here. Samples that move much less than the pixel (something in front,
// such as the vehicle) are left out, so the vehicle does not smear into the background.

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image2D color_image;
layout(set = 0, binding = 1) uniform sampler2D source_tex;  // the frame, copied in pass 1
layout(set = 0, binding = 2) uniform sampler2D velocity_tex;  // uv per frame, prev - current
layout(set = 0, binding = 3) uniform sampler2D depth_tex;  // reversed z: 0 = sky

layout(push_constant, std430) uniform Params {
	vec2 size;
	float scale;  // shutter time / frame time x strength
	float max_len;  // longest smear, share of the screen width
	vec4 rot0;  // rows: current view direction -> previous view direction
	vec4 rot1;
	vec4 rot2;
	vec2 proj;  // projection x.x, y.y
	float samples;
	float pad;
} p;

vec2 sky_velocity(vec2 uv) {
	vec2 ndc = uv * 2.0 - 1.0;
	vec3 dir = vec3(ndc.x / p.proj.x, -ndc.y / p.proj.y, -1.0);  // view space is y up
	vec3 prev = vec3(dot(p.rot0.xyz, dir), dot(p.rot1.xyz, dir), dot(p.rot2.xyz, dir));
	if (prev.z > -0.01) {
		return vec2(0.0);
	}
	vec2 prev_ndc = vec2(prev.x * p.proj.x, -prev.y * p.proj.y) / -prev.z;
	return (prev_ndc - ndc) * 0.5;
}

vec2 velocity_at(ivec2 px, vec2 uv) {
	if (texelFetch(depth_tex, px, 0).r <= 0.0) {
		return sky_velocity(uv);
	}
	return texelFetch(velocity_tex, px, 0).xy;
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = ivec2(p.size);
	if (px.x >= size.x || px.y >= size.y) {
		return;
	}
	vec2 uv = (vec2(px) + 0.5) / p.size;
	vec2 vel = velocity_at(px, uv);
	vec2 blur = vel * p.scale;
	float len = length(blur * p.size);
	if (len < 0.75) {
		return;  // under a pixel: the frame stays as it is
	}
	float max_px = p.max_len * p.size.x;
	if (len > max_px) {
		blur *= max_px / len;
	}
	float own = length(vel);
	// Interleaved gradient noise: shifts the taps per pixel so they do not band.
	float noise = fract(52.9829189 * fract(dot(vec2(px), vec2(0.06711056, 0.00583715))));
	int n = int(p.samples);
	vec4 centre = textureLod(source_tex, uv, 0.0);
	vec3 sum = centre.rgb;
	float weight = 1.0;
	for (int i = 0; i < n; i++) {
		float t = (float(i) + noise) / float(n) - 0.5;
		vec2 suv = uv + blur * t;
		ivec2 spx = clamp(ivec2(suv * p.size), ivec2(0), size - 1);
		float w = clamp(length(velocity_at(spx, suv)) / own, 0.0, 1.0);
		sum += textureLod(source_tex, suv, 0.0).rgb * w;
		weight += w;
	}
	imageStore(color_image, px, vec4(sum / weight, centre.a));
}
