// Toon surface for props, vehicles, characters and terrain.
// What you should see: flat palette colour, hard-edged facets, 3 light bands
// (lilac-tinted shadow, mid, lit), no shine. Pair with outline.tres as next_pass.
shader_type spatial;
render_mode specular_disabled;

#include "res://shared/shaders/toon_light.gdshaderinc"

uniform vec4 albedo : source_color = vec4(1.0);
// Multiply albedo by mesh vertex colours (terrain, baked palette meshes).
uniform bool use_vertex_color = false;
// Facet normals from screen-space derivatives: low-poly look on any mesh.
uniform bool faceted = true;

void fragment() {
	vec3 col = albedo.rgb;
	if (use_vertex_color) {
		col *= COLOR.rgb;
	}
	ALBEDO = col;
	if (faceted) {
		vec3 n = cross(dFdx(VERTEX), dFdy(VERTEX));
		float len = length(n);
		if (len > 1e-8) {
			n /= len;
			// Make the facet face the camera regardless of derivative orientation.
			if (dot(n, -VERTEX) < 0.0) {
				n = -n;
			}
			NORMAL = n;
		}
	}
}
