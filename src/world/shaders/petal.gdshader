shader_type spatial;
// Modelled blossoms (Foliage.Part.rose). They move with the leaves round them. COLOR: r from the deep
// colour in the heart to the light one at the rim, g how far the wind moves it, b tone.
render_mode cull_disabled, diffuse_lambert_wrap;

#include "sway.gdshaderinc"

uniform vec3 dark : source_color;
uniform vec3 light : source_color;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * sway_at(w, MODEL_MATRIX[3].xyz)) * COLOR.g;
}

void fragment() {
	float v = clamp(COLOR.r, 0.0, 1.0);
	ALBEDO = mix(dark, light, v) * mix(0.9, 1.06, COLOR.b);
	BACKLIGHT = light * 0.2 * v;
	AO = 0.45 + 0.55 * v;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = 0.75;
	SPECULAR = 0.2;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
