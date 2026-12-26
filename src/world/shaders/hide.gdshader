shader_type spatial;
// The hide of the elephant and the snail (Elephant.skin): the colours come with the corners, the folds and the
// blotches from noise in the space of the model, so they walk along with it.
uniform sampler2D noise_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rough = 0.78;

varying vec3 opos;
varying vec3 onor;

void vertex() {
	opos = VERTEX;
	onor = NORMAL;
}

vec3 grain(vec3 p) {
	vec3 w = pow(abs(normalize(onor)), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(noise_map, p.zy).rgb * w.x + texture(noise_map, p.xz).rgb * w.y + texture(noise_map, p.xy).rgb * w.z;
}

void fragment() {
	vec3 big = grain(opos * 0.35);
	vec3 folds = grain(opos * vec3(0.5, 1.1, 0.5) + 0.3);
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2));
	c *= 0.84 + 0.22 * big.g + 0.12 * folds.r;
	// thin dark folds where the noise crosses its middle
	c *= 1.0 - 0.16 * (1.0 - smoothstep(0.0, 0.035, abs(folds.g - 0.5)));
	// dust from the road on the back
	c = mix(c, vec3(0.34, 0.28, 0.22), 0.22 * smoothstep(0.45, 0.75, big.r) * smoothstep(0.3, 0.9, onor.y));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.32;
	RIM = 0.12;
}
