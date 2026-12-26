shader_type spatial;
// The pond: green-brown and see-through at the edge, darker toward the middle, rippled by the wind,
// with the sky, its clouds and the trees round the park mirrored in it.
render_mode specular_schlick_ggx, shadows_disabled;

uniform sampler2D clouds : source_color, filter_linear, repeat_enable;
uniform sampler2D ripples : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec3 pond; // x, z, radius

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 sky_at(vec3 d) {
	float h = clamp(d.y, 0.0, 1.0);
	vec3 c = mix(vec3(0.60, 0.77, 0.92), vec3(0.17, 0.42, 0.80), 1.0 - exp(-h * 5.5));
	c = mix(c, vec3(0.045, 0.17, 0.50), smoothstep(0.12, 1.0, h));
	float a = atan(d.x, -d.z) / TAU;
	vec4 k = textureLod(clouds, vec2(fract(a + 1.0), 1.0 - asin(h) / (PI * 0.5)), 1.0);
	c = mix(c, k.rgb, k.a);
	// the ring of trees round the pond
	float edge = 0.20 + 0.16 * textureLod(noise_map, vec2(a * 3.0, 0.3), 2.0).g + 0.05 * textureLod(noise_map, vec2(a * 19.0, 0.7), 1.0).r;
	vec3 leaf = mix(vec3(0.03, 0.07, 0.02), vec3(0.10, 0.18, 0.05), textureLod(noise_map, vec2(a * 40.0, d.y * 6.0), 0.0).r);
	return mix(leaf, c, smoothstep(edge - 0.03, edge + 0.03, d.y));
}

void fragment() {
	vec2 p = wpos.xz;
	float shore = pond.z - distance(p, pond.xy);
	float gust = texture(noise_map, p * 0.03 + TIME * 0.012).g;
	vec2 n1 = texture(ripples, p * 0.16 + vec2(TIME * 0.021, TIME * 0.013)).xy * 2.0 - 1.0;
	vec2 n2 = texture(ripples, p.yx * 0.27 + vec2(-TIME * 0.017, TIME * 0.026)).xy * 2.0 - 1.0;
	vec2 n = (n1 + n2) * (0.05 + 0.11 * smoothstep(0.35, 0.7, gust));
	vec3 wn = normalize(vec3(n.x, 1.0, n.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 r = reflect(-v, wn);
	r.y = abs(r.y);
	float fres = 0.03 + 0.97 * pow(1.0 - clamp(dot(v, wn), 0.0, 1.0), 5.0);
	vec3 bed = mix(vec3(0.20, 0.19, 0.11), vec3(0.028, 0.075, 0.062), smoothstep(0.0, 2.6, shore + (gust - 0.5) * 0.8));
	bed *= 0.8 + 0.5 * texture(noise_map, p * 0.4 + n * 0.4).r;
	// a thin bright line where the ripples lick the stones
	float lick = smoothstep(0.10, 0.02, shore - 0.03 * sin(TIME * 1.3 + atan(p.y - pond.y, p.x - pond.x) * 9.0) - 0.04);
	ALBEDO = vec3(0.0);
	EMISSION = mix(bed, sky_at(r), fres) + vec3(0.18, 0.2, 0.2) * lick;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
}
