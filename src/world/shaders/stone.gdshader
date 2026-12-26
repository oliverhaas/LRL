shader_type spatial;
// Field stones (pond.gd): the colour of each comes with its corners, grain and lichen from the noise.
uniform sampler2D noise_map : filter_linear_mipmap_anisotropic, repeat_enable;

uniform float water_y = 0.0;

varying vec3 wpos;
varying vec3 wn;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = NORMAL;
}

vec3 grain(float scale) {
	vec3 w = pow(abs(normalize(wn)), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(noise_map, wpos.zy * scale).rgb * w.x + texture(noise_map, wpos.xz * scale).rgb * w.y
		+ texture(noise_map, wpos.xy * scale).rgb * w.z;
}

void fragment() {
	vec3 big = grain(0.35);
	vec3 small = grain(1.7);
	vec3 c = COLOR.rgb * (0.72 + 0.35 * big.g + 0.30 * small.r);
	float lichen = smoothstep(0.60, 0.72, big.g * 0.6 + small.g * 0.4) * smoothstep(0.2, 0.7, wn.y);
	c = mix(c, vec3(0.42, 0.42, 0.24), lichen * 0.45);
	// wet where the water licks at it
	float wet = smoothstep(0.075, 0.02, wpos.y - water_y - 0.05 * (big.g - 0.5));
	ALBEDO = c * mix(1.0, 0.48, wet);
	ROUGHNESS = mix(0.88, 0.35, wet);
	SPECULAR = 0.3;
}
