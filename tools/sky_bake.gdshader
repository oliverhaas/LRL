shader_type canvas_item;
render_mode blend_disabled, unshaded;
// One tile of the cloud panorama, see make_sky.gd.

uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 sun = vec3(0.4, 0.8, 0.2);

const float BASE = 900.0;
const float TOP = 1750.0;
const int STEPS = 110;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 hash3(vec3 p) {
	return vec3(hash(p), hash(p + 17.3), hash(p + 41.9));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float worley(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float d = 1.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 g = vec3(float(x), float(y), float(z));
		vec3 r = g + hash3(i + g) - f;
		d = min(d, dot(r, r));
	}
	return 1.0 - sqrt(d);
}

float density(vec3 p, bool fine) {
	float h = (p.y - BASE) / (TOP - BASE);
	if (h < 0.0 || h > 1.0) return 0.0;
	vec3 q = p / 1000.0;
	// where clouds are at all: islands of different size with clear sky between them
	float cover = noise(vec3(q.x * 0.55 + 3.1, 0.5, q.z * 0.55 + 7.7)) * 0.6 + noise(vec3(q.x * 1.5, 4.5, q.z * 1.5)) * 0.4;
	cover = smoothstep(0.50, 0.80, cover);
	if (cover <= 0.0) return 0.0;
	// flat below, heaped above: the bigger the island, the higher it towers
	float shape = cover * 1.25 - pow(h, 0.8) * 1.0;
	shape = min(shape, smoothstep(0.0, 0.05, h) * 2.0 - 0.6);
	float billow = worley(q * 3.4) * 0.6 + worley(q * 7.5 + 5.0) * 0.4;
	// round heaps; at the rim of an island they grow less, or they would tear off as scraps
	float d = shape + (billow - 0.62) * mix(0.35, 0.95, smoothstep(0.0, 0.45, cover)) - 0.10 * (1.0 - smoothstep(0.0, 0.3, cover));
	if (fine) {
		d += (worley(q * 15.0) - 0.5) * 0.24 + (worley(q * 31.0) - 0.5) * 0.05;
	}
	return clamp(d * 5.0, 0.0, 1.0);
}

void fragment() {
	vec2 uv = part.xy + UV * part.zw;
	float az = uv.x * TAU;
	float el = (1.0 - uv.y) * PI * 0.5;
	vec3 dir = vec3(cos(el) * sin(az), sin(el), -cos(el) * cos(az));
	vec4 result = vec4(0.0);
	if (dir.y > 0.012) {
		float t0 = BASE / dir.y;
		float t1 = min(TOP / dir.y, t0 + 5200.0);
		float dt = (t1 - t0) / float(STEPS);
		float t = t0 + dt * hash(vec3(uv * 9000.0, 1.0));
		float through = 1.0;
		vec3 light = vec3(0.0);
		float mu = dot(dir, sun);
		float phase = 0.75 + 0.5 * pow(max(mu, 0.0), 6.0);
		float depth = 0.0;
		for (int i = 0; i < STEPS; i++) {
			vec3 p = dir * t;
			float d = density(p, true);
			if (d > 0.001) {
				float od = 0.0;
				float ls = 34.0;
				vec3 lp = p;
				for (int k = 0; k < 6; k++) {
					lp += sun * ls;
					od += density(lp, k < 3) * ls;
					ls *= 1.55;
				}
				float h = clamp((p.y - BASE) / (TOP - BASE), 0.0, 1.0);
				float beam = exp(-od * 0.0150) * 0.55 + exp(-od * 0.0019) * 0.45;
				vec3 lit = vec3(1.0, 0.965, 0.90) * beam * 0.60 * phase + mix(vec3(0.66, 0.76, 0.92), vec3(0.74, 0.83, 0.96), h) * 0.76;
				float a = 1.0 - exp(-d * dt * 0.022);
				light += through * a * lit;
				depth += through * a * t;
				through *= 1.0 - a;
				if (through < 0.01) break;
			}
			t += dt;
		}
		float alpha = 1.0 - through;
		// far clouds sink into the haze over the horizon
		float haze = 1.0 - exp(-(depth / max(alpha, 0.001)) / 15000.0);
		light = mix(light, vec3(0.84, 0.91, 0.97) * alpha, haze);
		// stray wisps overhead only look like smudges
		float fade = smoothstep(0.012, 0.075, dir.y) * smoothstep(0.96, 0.75, dir.y);
		result = vec4(light / max(alpha, 0.01), alpha * fade);
	}
	COLOR = clamp(result, 0.0, 1.0);
}
