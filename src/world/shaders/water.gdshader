shader_type spatial;
// The pond: green-brown and see-through at the edge, darker toward the middle, rippled by the wind
// and by the ducks. `mirror` is the town as it looks in the water (pond.gd draws it, upside down);
// far away, where that rests, the sky and a ring of trees are painted instead.
render_mode specular_schlick_ggx, shadows_disabled;

uniform sampler2D clouds : source_color, filter_linear, repeat_enable;
uniform sampler2D ripples : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D mirror : filter_linear, repeat_disable;
uniform float mirrored = 0.0;
uniform float wider = 1.0;
uniform bool basin = false; // the fountain: clear water over pale tiles
uniform float deep = 0.4;
uniform vec3 pond; // x, z, radius
uniform vec4 birds[8]; // x, z, heading: rings and a wake go out from each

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

// Slope of the rings round a bird, and of the wake that spreads behind it.
vec2 wake(vec2 p) {
	vec2 s = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		vec2 d = p - birds[i].xy;
		float r = length(d);
		if (birds[i].w > 0.0 && r < 3.0) {
			vec2 ahead = birds[i].zw - vec2(0.0, 2.0);
			float back = -dot(d, ahead);
			float across = abs(dot(d, vec2(-ahead.y, ahead.x)));
			float rings = sin(r * 17.0 - TIME * 7.0) * exp(-r * 2.4) * smoothstep(0.1, 0.35, r);
			float off = (across - 0.1 - back * 0.36) * 9.0;
			float arm = exp(-off * off) * smoothstep(0.0, 0.3, back) * exp(-back * 1.1);
			s += d / max(r, 0.01) * (rings * 0.10 + arm * 0.16);
		}
	}
	return s;
}

void fragment() {
	vec2 p = wpos.xz;
	float shore = pond.z - distance(p, pond.xy);
	if (shore < 0.0) {
		discard;
	}
	float gust = texture(noise_map, p * 0.03 + TIME * 0.012).g;
	vec2 n1 = texture(ripples, p * 0.16 + vec2(TIME * 0.021, TIME * 0.013)).xy * 2.0 - 1.0;
	vec2 n2 = texture(ripples, p.yx * 0.27 + vec2(-TIME * 0.017, TIME * 0.026)).xy * 2.0 - 1.0;
	vec2 n = (n1 + n2) * (0.022 + 0.085 * smoothstep(0.38, 0.72, gust)) + wake(p);
	vec3 wn = normalize(vec3(n.x, 1.0, n.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	vec3 r = reflect(-v, wn);
	r.y = abs(r.y);
	float fres = 0.03 + 0.97 * pow(1.0 - clamp(dot(v, wn), 0.0, 1.0), 5.0);
	vec3 bed = mix(vec3(0.135, 0.125, 0.065), vec3(0.020, 0.050, 0.036), smoothstep(0.0, 2.2, shore + (gust - 0.5) * 0.8));
	bed *= 0.75 + 0.6 * texture(noise_map, p * 0.4 + n * 0.4).r;
	vec3 seen = sky_at(r);
	if (basin) {
		// the floor, bent by the water, with the light the waves throw on it
		vec2 b = p - v.xz / max(v.y, 0.25) * deep * 0.72 + n * 0.5;
		vec2 q = (b - pond.xy) / 0.16;
		vec2 fw = fwidth(p / 0.16);
		vec2 g = abs(fract(q) - 0.5);
		float joint = max(smoothstep(0.44, 0.48, g.x), smoothstep(0.44, 0.48, g.y)) * clamp(1.4 - max(fw.x, fw.y) * 2.5, 0.0, 1.0);
		float id = fract(sin(dot(floor(q), vec2(127.1, 311.7))) * 43758.55);
		bed = mix(vec3(0.150, 0.400, 0.420), vec3(0.260, 0.540, 0.530), id) * mix(1.0, 0.72, joint);
		float w1 = texture(noise_map, b * 0.55 + vec2(TIME * 0.045, TIME * 0.02)).g;
		float w2 = texture(noise_map, b.yx * 0.62 - vec2(TIME * 0.03, TIME * 0.05)).g;
		float net = pow(clamp(1.0 - abs(w1 - w2) * 7.0, 0.0, 1.0), 3.0);
		bed *= 0.80 + 0.75 * net;
		bed *= mix(0.45, 1.0, smoothstep(0.0, 0.35, pond.z - distance(b, pond.xy)));
	}
	if (mirrored > 0.0) {
		vec3 tilt = (VIEW_MATRIX * vec4(wn - vec3(0.0, 1.0, 0.0), 0.0)).xyz;
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) - 0.5 + vec2(tilt.x, tilt.y - tilt.z) * vec2(0.45, 0.8);
		seen = mix(seen, texture(mirror, clamp(uv / wider + 0.5, 0.002, 0.998)).rgb, mirrored);
	}
	// a thin bright line where the ripples lick the stones
	float lick = basin ? 0.0 : smoothstep(0.10, 0.02, shore - 0.03 * sin(TIME * 1.3 + atan(p.y - pond.y, p.x - pond.x) * 9.0) - 0.30);
	ALBEDO = vec3(0.0);
	EMISSION = mix(bed, seen, fres) + vec3(0.05, 0.055, 0.05) * lick;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ROUGHNESS = 0.12;
	SPECULAR = 0.5;
}
