shader_type spatial;
// Tufts of grass and daisies (grass.gd): each instance keeps its place on a grid of tiles and shows
// in the one nearest the camera. The colour is the lawn's at the root, so the blades melt into it.
render_mode cull_disabled, diffuse_lambert_wrap;

uniform sampler2D lawn : filter_linear, repeat_disable;
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloud : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 area;
uniform float reach = 20.0;
uniform float ground = 0.17;
uniform bool flower = false;

varying vec2 root;
varying float tip;

vec3 to_linear(vec3 c) {
	c = max(c, vec3(0.0)); // on hair-thin blades it is extrapolated below zero
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	vec2 tile = vec2(reach * 2.0);
	vec2 cam = INV_VIEW_MATRIX[3].xz;
	// the shadow pass has its own camera, but these cast none
	vec2 at = MODEL_MATRIX[3].xz;
	at += floor((cam - at) / tile + 0.5) * tile;
	root = at;
	float d = distance(at, cam);
	float on = texture(lawn, (at - area.xy) / area.zw).r;
	float grow = step(0.75, on) * (1.0 - smoothstep(reach * 0.55, reach * 0.98, d));
	float patch_ = textureLod(cloud, at * 0.05, 0.0).g;
	if (flower) {
		grow *= step(0.55, textureLod(cloud, at * 0.031 + 0.2, 0.0).g);
		// far flowers are bigger, or they would flicker as single pixels
		grow *= 1.0 + d * 0.05;
	} else {
		grow *= 0.75 + 0.7 * patch_;
	}
	vec3 v = mat3(MODEL_MATRIX) * VERTEX * grow;
	tip = UV.y;
	float wind = sin(TIME * 1.7 + at.x * 0.6 + at.y * 0.35) * 0.5 + sin(TIME * 3.9 + at.x * 2.0) * 0.2;
	v.x += wind * 0.016 * tip * tip * grow;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at.x + v.x, ground + v.y - 0.005, at.y + v.z, 1.0)).xyz;
	if (grow <= 0.001) {
		VERTEX = vec3(0.0, -1000.0, 0.0);
	}
}

void fragment() {
	vec2 p = root;
	float macro = texture(cloud, p * 0.021).g * 0.6 + texture(cloud, p * 0.11 + 0.3).g * 0.4 - 0.5;
	vec3 c = mix(vec3(0.27, 0.39, 0.15), vec3(0.50, 0.61, 0.27), clamp(0.12 + tip * 0.62 + 0.4 * (COLOR.r - 0.35), 0.0, 1.0));
	c = mix(c, c * vec3(1.12, 1.02, 0.86), smoothstep(-0.05, 0.25, macro));
	c = mix(c, c * vec3(0.80, 0.90, 0.80), smoothstep(0.05, -0.22, macro));
	if (flower) {
		c = mix(c, vec3(0.97, 0.96, 0.92), COLOR.g);
		c = mix(c, vec3(0.96, 0.76, 0.12), COLOR.b);
	}
	ALBEDO = to_linear(c);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	BACKLIGHT = ALBEDO * 0.25;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
