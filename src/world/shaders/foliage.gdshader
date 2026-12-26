shader_type spatial;
// Leaf cards (foliage.gd). The normals come from the round crown, not from the cards, so the light
// falls on it softly. COLOR: r how much light reaches the leaf, g how far the wind moves it, b tone.
render_mode cull_disabled, diffuse_lambert_wrap, alpha_to_coverage;

#include "sway.gdshaderinc"

uniform sampler2D leaves : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 dark : source_color;
uniform vec3 light : source_color;

varying float tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * sway_at(w, root)) * COLOR.g;
	tint = fract(sin(dot(floor(root.xz * 2.0), vec2(12.99, 78.23))) * 43758.55);
}

void fragment() {
	vec4 t = texture(leaves, UV);
	// cards thin out in the smaller mipmaps: thicken them again, so far trees stay full
	vec2 size = vec2(textureSize(leaves, 0));
	vec2 dx = dFdx(UV * size);
	vec2 dy = dFdy(UV * size);
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	// a card seen from its edge is only a streak: let it go
	vec3 flat_n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float edge_on = smoothstep(0.20, 0.48, abs(dot(flat_n, VIEW)));
	ALPHA = clamp(t.a * (1.0 + mip * 0.28), 0.0, 1.0) * edge_on;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.35;
	ALPHA_TEXTURE_COORDINATE = UV * size;
	float v = clamp(COLOR.r * (0.42 + 0.95 * t.r), 0.0, 1.0);
	vec3 c = mix(dark, light, v);
	c *= mix(vec3(0.90, 0.96, 1.04), vec3(1.10, 1.02, 0.84), clamp(0.5 * t.g + 0.25 * COLOR.b + 0.4 * tint - 0.05, 0.0, 1.0));
	ALBEDO = c;
	AO = 0.35 + 0.65 * COLOR.r;
	AO_LIGHT_AFFECT = 0.35;
	BACKLIGHT = light * 0.32 * COLOR.r;
	ROUGHNESS = 0.8;
	SPECULAR = 0.18;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
