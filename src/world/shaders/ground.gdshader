shader_type spatial;
// Street surfaces in world space, so overlapping pieces match: asphalt (with lane markings on the
// Hauptstraße and the Schulstraße), sidewalk slabs, grass, kerb stone, square pavers, hedge leaves,
// sand, concrete, road paint, the red Radweg with its dashed middle line, gravel, pond water, bench
// wood and the Spielstraße's paving.

// 0 asphalt, 1 slabs, 2 grass, 3 kerb, 4 pavers, 5 hedge, 6 sand, 7 concrete, 8 paint, 9 Radweg,
// 10 gravel, 11 water, 12 wood, 13 Spielstraße
uniform int kind = 0;
uniform int marks = 0; // on a road along X: 1 four lanes, 2 two lanes with a dashed centre line
uniform float road_centre = 0.0;
uniform float road_width = 0.0;
uniform vec2 line_gaps[5]; // no centre line within y of x (crossings, junctions)

varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// 1 on a joint line of a grid with cell size `cell`, fading out where the pattern gets too fine.
float joints(vec2 p, vec2 cell, float w) {
	vec2 q = p / cell;
	vec2 fw = fwidth(q);
	vec2 g = abs(fract(q + 0.5) - 0.5);
	vec2 l = 1.0 - smoothstep(vec2(w) - fw, vec2(w) + fw, g);
	float fade = clamp(1.5 - max(fw.x, fw.y) * 3.0, 0.0, 1.0);
	return max(l.x, l.y) * fade;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 c;
	float rough = 0.92;
	if (kind == 0) {
		float n = noise(p * 1.3) * 0.55 + noise(p * 7.0) * 0.45;
		c = vec3(0.33, 0.34, 0.37) * (0.9 + 0.18 * n);
		if (marks == 1) {
			float a = abs(p.y - road_centre);
			float hw = road_width * 0.5;
			float m = 1.0 - smoothstep(0.06, 0.08, abs(a - 0.2));
			m = max(m, (1.0 - smoothstep(0.06, 0.08, abs(a - hw * 0.5))) * step(fract(p.x / 9.0), 0.4));
			m = max(m, 1.0 - smoothstep(0.08, 0.1, abs(a - (hw - 0.35))));
			c = mix(c, vec3(0.94, 0.94, 0.9), m);
		} else if (marks == 2) {
			float m = (1.0 - smoothstep(0.05, 0.07, abs(p.y - road_centre))) * step(fract(p.x / 9.0), 0.34);
			for (int i = 0; i < 5; i++) {
				m *= step(line_gaps[i].y, abs(p.x - line_gaps[i].x));
			}
			c = mix(c, vec3(0.94, 0.94, 0.9), m);
		}
	} else if (kind == 1) {
		float n = hash(floor(p / 0.4));
		c = vec3(0.74, 0.73, 0.70) * (0.95 + 0.07 * n);
		c = mix(c, c * 0.75, joints(p, vec2(0.4), 0.05));
	} else if (kind == 2) {
		float n = noise(p * 0.5) * 0.6 + noise(p * 3.5) * 0.4;
		c = mix(vec3(0.36, 0.58, 0.25), vec3(0.50, 0.70, 0.32), n);
	} else if (kind == 3) {
		c = vec3(0.84, 0.83, 0.80) * (0.96 + 0.06 * noise(p * 3.0));
	} else if (kind == 4) {
		vec2 q = p / vec2(0.5, 0.25);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		float n = hash(floor(q));
		c = mix(vec3(0.80, 0.60, 0.50), vec3(0.76, 0.70, 0.64), step(0.6, n)) * (0.94 + 0.08 * n);
		c = mix(c, c * 0.75, joints(q, vec2(1.0), 0.06));
	} else if (kind == 5) {
		vec2 s = abs(wnorm.y) > 0.5 ? p : vec2(wpos.x + wpos.z, wpos.y);
		float n = noise(s * 2.6) * 0.6 + noise(s * 9.0) * 0.4;
		c = mix(vec3(0.18, 0.40, 0.18), vec3(0.34, 0.58, 0.24), n);
		rough = 1.0;
	} else if (kind == 6) {
		float n = noise(p * 4.0);
		c = vec3(0.93, 0.83, 0.6) * (0.92 + 0.12 * n);
	} else if (kind == 9) {
		float n = noise(p * 1.6) * 0.5 + noise(p * 8.0) * 0.5;
		c = vec3(0.68, 0.30, 0.25) * (0.9 + 0.16 * n);
		float m = (1.0 - smoothstep(0.05, 0.07, abs(p.y - road_centre))) * step(fract(p.x / 4.0), 0.5);
		c = mix(c, vec3(0.94, 0.94, 0.9), m);
	} else if (kind == 10) {
		float n = hash(floor(p * 18.0)) * 0.6 + noise(p * 2.0) * 0.4;
		c = vec3(0.80, 0.74, 0.62) * (0.88 + 0.2 * n);
		rough = 1.0;
	} else if (kind == 11) {
		float n = noise(p * 0.7 + vec2(TIME * 0.25, 0.0)) * 0.5 + noise(p * 2.4 - vec2(0.0, TIME * 0.4)) * 0.5;
		c = mix(vec3(0.16, 0.40, 0.52), vec3(0.32, 0.60, 0.68), n);
		rough = 0.12;
	} else if (kind == 12) {
		float n = noise(vec2(wpos.x + wpos.z, wpos.y * 9.0) * 3.0);
		c = vec3(0.62, 0.40, 0.22) * (0.85 + 0.25 * n);
		rough = 0.8;
	} else if (kind == 13) {
		// basket weave: 0.4 m squares of two bricks each, every other square turned, in warm colours
		vec2 q = p / 0.4;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float turn = mod(cell.x + cell.y, 2.0);
		float s = mix(f.x, f.y, turn);
		vec2 brick = cell * 2.0 + vec2(step(0.5, s), turn * 3.0);
		float n = hash(brick);
		c = n < 0.45 ? vec3(0.68, 0.52, 0.44) : (n < 0.8 ? vec3(0.74, 0.64, 0.52) : vec3(0.66, 0.63, 0.60));
		c *= 0.95 + 0.07 * hash(brick + 7.1);
		float fw = fwidth(s);
		float split = 1.0 - smoothstep(0.035 - fw, 0.035 + fw, abs(s - 0.5));
		float fade = clamp(1.5 - fwidth(q.x) * 3.0, 0.0, 1.0);
		c = mix(c, c * 0.72, max(joints(q, vec2(1.0), 0.035), split * fade));
	} else if (kind == 8) {
		float n = noise(p * 6.0);
		c = vec3(0.95, 0.95, 0.92) * (0.93 + 0.07 * n);
		rough = 0.8;
	} else {
		float n = noise(p * 2.0 + wpos.y);
		c = vec3(0.78, 0.77, 0.75) * (0.94 + 0.08 * n);
	}
	ALBEDO = to_linear(c);
	ROUGHNESS = rough;
}
