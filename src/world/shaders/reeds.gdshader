shader_type spatial;
// Reeds and water lilies (pond.gd). COLOR is the colour, UV.x how far a corner gives way to the wind.
render_mode cull_disabled, diffuse_lambert_wrap;

uniform float water_y = 0.2;
varying float low;
varying vec3 up;

vec3 to_linear(vec3 c) {
	c = max(c, vec3(0.0)); // on hair-thin blades it is extrapolated below zero
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	up = NORMAL;
	vec2 p = VERTEX.xz;
	float gust = sin(TIME * 0.9 + p.x * 0.5 + p.y * 0.3);
	float wind = 0.05 + 0.04 * gust + 0.03 * sin(TIME * 2.6 + p.x * 3.1 + p.y * 2.3);
	VERTEX.x += wind * UV.x;
	VERTEX.z += 0.5 * wind * UV.x;
	// the lilies ride on the ripples
	VERTEX.y += (1.0 - step(0.0001, UV.x)) * 0.004 * sin(TIME * 1.4 + p.x * 2.0 + p.y * 1.7) * step(water_y, VERTEX.y);
	low = smoothstep(0.0, 0.5, VERTEX.y - water_y);
}

void fragment() {
	ALBEDO = to_linear(COLOR.rgb) * mix(0.6, 1.0, max(low, 1.0 - step(0.0001, UV.x)));
	// lit from above on both sides: a leaf lets the light through
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	BACKLIGHT = ALBEDO * 0.35;
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
}
