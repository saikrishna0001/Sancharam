shader_type canvas_item;
// Blurs the game picture behind the pause menu (soft Gaussian over a blurred mip level)
// and shades it a little so white menu text stays readable. `amount` fades it in and out.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float blur_lod : hint_range(0.0, 6.0) = 3.2;
uniform float radius : hint_range(0.0, 0.05) = 0.012;
uniform vec4 shade : source_color = vec4(0.03, 0.04, 0.07, 0.30);

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0);
	vec3 sum = vec3(0.0);
	float total = 0.0;
	// 13 taps: centre plus two rings of six.
	for (int ring = 0; ring <= 2; ring++) {
		int taps = ring == 0 ? 1 : 6;
		float w = ring == 0 ? 0.24 : (ring == 1 ? 0.16 : 0.07);
		for (int i = 0; i < taps; i++) {
			float a = float(i) * 1.0471976 + float(ring) * 0.5236;
			vec2 offset = vec2(cos(a), sin(a)) * radius * float(ring) * aspect;
			sum += textureLod(screen_tex, SCREEN_UV + offset * amount, blur_lod * amount).rgb * w;
			total += w;
		}
	}
	vec3 blurred = sum / total;
	vec3 col = mix(blurred, shade.rgb, shade.a * amount);
	COLOR = vec4(col, amount);
}
