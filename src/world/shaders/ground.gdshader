shader_type spatial;
// Street surfaces in world space, so overlapping pieces match: asphalt (with gutters, repairs and
// lane markings), sidewalk slabs, grass, kerb stone, square pavers, hedge leaves, sand, concrete,
// road paint, the red Radweg with its dashed middle line, gravel, pond water, bench wood and the
// Spielstraße's paving. Textures (tools/make_textures.py): R value, G mask, B height.

// 0 asphalt, 1 slabs, 2 grass, 3 kerb, 4 pavers, 5 hedge, 6 sand, 7 concrete, 8 paint, 9 Radweg,
// 10 gravel, 11 water, 12 wood, 13 Spielstraße
uniform int kind = 0;
uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloud : filter_linear_mipmap_anisotropic, repeat_enable; // concrete: G has soft clouds
uniform int marks = 0; // on a road along X: 1 four lanes, 2 two lanes with a dashed centre line
uniform float road_centre = 0.0;
uniform float road_width = 0.0;
uniform vec2 line_gaps[5]; // no centre line within y of x (crossings, junctions)
uniform vec4 streets[10]; // centre and half size (x, z) of every street
uniform int street_count = 0;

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
	c = max(c, vec3(0.0)); // thin edges extrapolate below zero
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

float fade_out(vec2 fw) {
	return clamp(1.5 - max(fw.x, fw.y) * 3.0, 0.0, 1.0);
}

float detail_fade(vec2 q) {
	return fade_out(fwidth(q));
}

// 1 on a joint line of a grid of unit cells (w: half the joint's width), fading out where the
// pattern gets too fine. fw is fwidth(q) before rows are shifted against each other: across a shift
// it would jump and tear the line.
float joints(vec2 q, vec2 w, vec2 fw) {
	vec2 g = abs(fract(q + 0.5) - 0.5);
	vec2 l = 1.0 - smoothstep(w - fw * 0.7, w + fw * 0.7, g);
	return max(l.x, l.y) * fade_out(fw);
}

// A line of half width w around d = 0, smooth at any distance.
float line(float d, float w) {
	float fw = fwidth(d);
	return 1.0 - smoothstep(w - fw * 0.7, w + fw * 0.7, abs(d));
}

// How far inside the streets p is: 0 at a kerb, no edge at the junctions.
float from_kerb(vec2 p) {
	float d = 100.0;
	for (int i = 0; i < street_count; i++) {
		vec2 q = abs(p - streets[i].xy) - streets[i].zw;
		d = min(d, max(q.x, q.y));
	}
	return -d;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// the plane the surface lies in, by its main direction
	vec3 n = normalize(wnorm);
	vec3 an = abs(n);
	bool flat_ = an.y > 0.6;
	vec3 t = flat_ ? vec3(1.0, 0.0, 0.0) : (an.x > an.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0));
	vec3 b = flat_ ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec2 s = vec2(dot(wpos, t), dot(wpos, b));
	vec2 p = !flat_ && (kind == 1 || kind == 4 || kind == 13) ? s : wpos.xz;
	float macro = texture(cloud, p * 0.021).g * 0.6 + texture(cloud, p * 0.11 + 0.3).g * 0.4 - 0.5;
	vec3 c;
	float rough = 0.92;
	float spec = 0.4;
	float bump = 0.0;
	vec3 nm = vec3(0.0, 0.0, 1.0);
	vec2 tilt = vec2(0.0); // extra slope along t and b
	if (kind == 0 || kind == 9) {
		vec3 k = texture(tex, p * 0.62).rgb;
		// the same texture again, turned and bigger, hides the repeats
		float k2 = texture(tex, vec2(p.y, -p.x) * 0.173 + 0.4).g;
		nm = texture(tex_n, p * 0.62).xyz * 2.0 - 1.0;
		bump = 0.55;
		float v = k.r - 0.45;
		if (kind == 0) {
			c = vec3(0.445, 0.443, 0.445) * (1.0 + 0.85 * v + 0.16 * (k2 - 0.5) + 0.22 * macro);
			rough = 0.86;
			float e = from_kerb(p);
			// repairs: darker rectangles with a tar seam
			vec2 cell = floor(p / vec2(9.0, 7.0));
			vec2 at = (cell + 0.25 + 0.5 * vec2(hash(cell), hash(cell + 3.7))) * vec2(9.0, 7.0);
			vec2 half_ = vec2(0.6 + 1.5 * hash(cell + 9.1), 0.45 + 0.8 * hash(cell + 5.3));
			vec2 dq = abs(p - at) - half_;
			float dr = max(dq.x, dq.y) + (k.g - 0.5) * 0.04;
			float has = step(hash(cell + 1.9), 0.17) * step(0.5, e);
			c = mix(c, c * vec3(0.76, 0.76, 0.78), has * (1.0 - smoothstep(-0.02, 0.02, dr)));
			c = mix(c, vec3(0.17, 0.17, 0.18), has * line(dr, 0.022) * 0.8);
			// a thin crack wanders along now and then
			float wander = (noise(vec2(p.x * 0.7, 3.0)) - 0.5) * 1.2 + (noise(vec2(p.x * 4.0, 8.0)) - 0.5) * 0.25;
			vec2 lane = vec2(floor(p.x / 14.0), floor(p.y / 11.0));
			float dcrack = p.y - (lane.y + 0.5) * 11.0 - wander - 3.0 * (hash(lane) - 0.5);
			float ends = smoothstep(0.0, 0.25, fract(p.x / 14.0)) * smoothstep(0.75, 0.5, fract(p.x / 14.0));
			c = mix(c, vec3(0.20, 0.20, 0.21), line(dcrack, 0.008) * ends * step(hash(lane + 7.0), 0.4) * 0.75);
			// the wheels polish two paler tracks, oil darkens the middle
			// gutter: two rows of small granite setts along the kerb
			if (marks != 1 && e > 0.0 && e < 0.36) {
				vec2 q;
				float side = 1.0;
				// along the kerb runs whichever direction the edge is not in
				vec2 g = vec2(from_kerb(p + vec2(0.05, 0.0)) - e, from_kerb(p + vec2(0.0, 0.05)) - e);
				float along = abs(g.x) > abs(g.y) ? p.y : p.x;
				q = vec2(along / 0.17, e / 0.165);
				vec2 fw = fwidth(q);
				fw.x = min(fw.x, fw.y * 4.0);
				q.x += 0.5 * step(1.0, q.y);
				float id = hash(floor(q));
				vec3 stone = vec3(0.50, 0.49, 0.48) * (0.78 + 0.42 * id) * (0.9 + 0.5 * v);
				float jt = joints(q, vec2(0.09, 0.09), fw);
				stone = mix(stone, vec3(0.27, 0.26, 0.24), jt);
				float in_ = 1.0 - smoothstep(0.325, 0.345, e);
				c = mix(c, stone, in_);
			} else if (marks != 1) {
				c *= mix(0.86, 1.0, smoothstep(0.34, 0.9, e)); // dirt gathers beside it
			}
			vec3 white = vec3(0.90, 0.90, 0.87) * (0.92 + 0.5 * v);
			float worn = smoothstep(0.16, 0.34, k.r + 0.25 * (k.g - 0.3) + 0.12);
			float m = 0.0;
			if (marks == 1) {
				float a = abs(p.y - road_centre);
				float hw = road_width * 0.5;
				m = line(a - 0.2, 0.07);
				m = max(m, line(a - hw * 0.5, 0.07) * step(fract(p.x / 9.0), 0.4));
				m = max(m, line(a - (hw - 0.35), 0.09));
			} else if (marks == 2) {
				m = line(p.y - road_centre, 0.06) * step(fract(p.x / 9.0), 0.34);
				for (int i = 0; i < 5; i++) {
					m *= step(line_gaps[i].y, abs(p.x - line_gaps[i].x));
				}
			}
			c = mix(c, white, m * worn);
		} else {
			// faded by the sun, paler where the wheels run
			c = mix(vec3(0.585, 0.335, 0.285), vec3(0.60, 0.40, 0.35), k2) * (1.0 + 0.8 * v + 0.35 * macro);
			float a = abs(p.y - road_centre);
			c = mix(c, vec3(0.60, 0.47, 0.42), 0.35 * smoothstep(0.5, 0.0, abs(a - road_width * 0.25)));
			c *= mix(0.84, 1.0, smoothstep(road_width * 0.5, road_width * 0.5 - 0.45, a));
			float m = line(a, 0.05) * step(fract(p.x / 4.0), 0.5);
			m = max(m, line(a - road_width * 0.5 + 0.16, 0.04));
			c = mix(c, vec3(0.88, 0.88, 0.84), m * clamp(0.35 + 1.1 * k.r, 0.0, 0.92));
		}
	} else if (kind == 1) {
		vec2 q = p / 0.4;
		float id = hash(floor(q));
		vec3 k = textureGrad(tex, p * 0.9 + id * 7.3, dFdx(p) * 0.9, dFdy(p) * 0.9).rgb;
		nm = textureGrad(tex_n, p * 0.9 + id * 7.3, dFdx(p) * 0.9, dFdy(p) * 0.9).xyz * 2.0 - 1.0;
		bump = 0.4;
		c = mix(vec3(0.70, 0.685, 0.65), vec3(0.76, 0.75, 0.72), id) * (1.0 + 0.55 * (k.r - 0.5) + 0.22 * macro);
		// a few slabs are newer, a few stained
		c *= hash(floor(q) + 4.4) > 0.94 ? 0.88 : 1.0;
		vec2 f = fract(q);
		vec2 edge = min(f, 1.0 - f);
		float near = detail_fade(q * 3.0);
		tilt = (smoothstep(0.07, 0.02, f) - smoothstep(0.93, 0.98, f)) * -0.55 * near + (vec2(hash(floor(q) + 1.3), hash(floor(q) + 2.6)) - 0.5) * 0.035;
		float j = joints(q, vec2(0.018), fwidth(q));
		float moss = smoothstep(0.52, 0.72, texture(cloud, p * 0.35).g);
		c = mix(c, c * 0.93, (1.0 - smoothstep(0.02, 0.10, min(edge.x, edge.y))) * near);
		c = mix(c, mix(vec3(0.42, 0.39, 0.34), vec3(0.34, 0.42, 0.20), moss), j * 0.85);
	} else if (kind == 2) {
		if (!flat_) {
			c = vec3(0.30, 0.42, 0.18);
		} else {
			vec3 k = texture(tex, p * 0.4).rgb;
			vec3 k2 = texture(tex, vec2(p.y, -p.x) * 0.23 + 0.37).rgb;
			float near = clamp(1.2 - length(fwidth(p)) * 9.0, 0.0, 1.0);
			float v = mix(k2.r, k.r, 0.6);
			nm = texture(tex_n, p * 0.4).xyz * 2.0 - 1.0;
			bump = 0.5 * near;
			c = mix(vec3(0.25, 0.37, 0.14), vec3(0.43, 0.53, 0.235), clamp((v - 0.45) * 1.15 + 0.45, 0.0, 1.0));
			c = mix(c, vec3(0.52, 0.55, 0.29), clamp((k.g - 0.45) * 0.55, 0.0, 0.35));
			// drier and lusher patches
			c = mix(c, c * vec3(1.12, 1.02, 0.86), smoothstep(-0.05, 0.25, macro));
			c = mix(c, c * vec3(0.80, 0.90, 0.80), smoothstep(0.05, -0.22, macro));
			rough = 1.0;
			spec = 0.15;
		}
	} else if (kind == 3) {
		vec3 k = texture(tex, s * 0.9).rgb;
		nm = texture(tex_n, s * 0.9).xyz * 2.0 - 1.0;
		bump = 0.4;
		float along = an.x > an.z || (flat_ && UV2.x > 0.5) ? wpos.z : wpos.x;
		c = vec3(0.66, 0.655, 0.645) * (1.0 + 0.6 * (k.r - 0.5) + 0.2 * macro);
		if (!flat_) c *= mix(0.72, 1.0, smoothstep(0.0, 0.12, wpos.y));
		// a metre long each, a dark joint between them
		float kq = along + 0.37;
		c *= 0.92 + 0.12 * hash(vec2(floor(kq), 5.0));
		float kj = abs(fract(kq + 0.5) - 0.5);
		float kf = fwidth(along);
		c = mix(c, vec3(0.40, 0.38, 0.34), (1.0 - smoothstep(0.006 - kf * 0.7, 0.006 + kf * 0.7, kj)) * clamp(1.5 - kf * 6.0, 0.0, 1.0) * 0.8);
	} else if (kind == 4) {
		vec2 q = p / vec2(0.5, 0.25);
		vec2 fw = fwidth(q);
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		float id = hash(floor(q));
		vec3 k = textureGrad(tex, p * 0.9 + id * 3.1, dFdx(p) * 0.9, dFdy(p) * 0.9).rgb;
		nm = textureGrad(tex_n, p * 0.9 + id * 3.1, dFdx(p) * 0.9, dFdy(p) * 0.9).xyz * 2.0 - 1.0;
		bump = 0.4;
		c = mix(vec3(0.71, 0.54, 0.45), vec3(0.72, 0.66, 0.59), step(0.6, id)) * (0.88 + 0.2 * fract(id * 7.7)) * (1.0 + 0.55 * (k.r - 0.5) + 0.3 * macro);
		vec2 f = fract(q);
		tilt = (smoothstep(0.08, 0.02, f) - smoothstep(0.92, 0.98, f)) * -0.5 * fade_out(fw * 3.0);
		// far away, where the joints are too fine to draw, only their average darkens it
		c = mix(c, vec3(0.44, 0.38, 0.33), max(joints(q, vec2(0.02, 0.04), fw), (1.0 - fade_out(fw)) * 0.07) * 0.8);
	} else if (kind == 5) {
		vec2 u = flat_ ? p : s;
		vec3 k = texture(tex, u * 0.8).rgb;
		float k2 = texture(tex, u.yx * 0.31 + 0.3).r;
		nm = texture(tex_n, u * 0.8).xyz * 2.0 - 1.0;
		bump = 0.8;
		float v = clamp(k.r * 1.15 - 0.08 + 0.35 * (k2 - 0.4), 0.0, 1.0);
		c = mix(vec3(0.05, 0.12, 0.03), vec3(0.42, 0.60, 0.20), v);
		c = mix(c, c * vec3(1.25, 1.1, 0.7), clamp((k.g - 0.5) * 1.2, 0.0, 0.5));
		c *= 0.92 + 0.5 * macro;
		if (!flat_) c *= mix(0.62, 1.0, smoothstep(0.1, 0.8, wpos.y));
		rough = 0.85;
		spec = 0.25;
	} else if (kind == 6) {
		vec3 k = texture(tex, p * 1.9).rgb;
		nm = texture(tex_n, p * 1.9).xyz * 2.0 - 1.0;
		bump = 0.35;
		float dunes = noise(p * 1.7) * 0.6 + noise(p * 4.3) * 0.4;
		tilt = vec2(noise(p * 1.7 + vec2(0.1, 0.0)) - noise(p * 1.7 - vec2(0.1, 0.0)),
			noise(p * 1.7 + vec2(0.0, 0.1)) - noise(p * 1.7 - vec2(0.0, 0.1))) * -0.9;
		c = vec3(0.86, 0.75, 0.54) * (0.88 + 0.35 * (k.r - 0.45) + 0.16 * dunes);
		rough = 1.0;
	} else if (kind == 10) {
		vec3 k = texture(tex, p * 0.8).rgb;
		nm = texture(tex_n, p * 0.8).xyz * 2.0 - 1.0;
		bump = 0.8;
		c = mix(vec3(0.74, 0.68, 0.57), vec3(0.66, 0.63, 0.58), k.g) * (0.55 + 0.95 * k.r + 0.25 * macro);
		rough = 1.0;
	} else if (kind == 11) {
		c = vec3(0.10, 0.22, 0.20);
		rough = 0.05;
	} else if (kind == 12) {
		vec2 u = vec2(wpos.x + wpos.z, wpos.y * 9.0);
		float g = noise(u * vec2(2.0, 4.0)) * 0.5 + noise(u * vec2(7.0, 13.0)) * 0.5;
		c = vec3(0.60, 0.41, 0.25) * (0.72 + 0.5 * g);
		rough = 0.75;
	} else if (kind == 13) {
		// basket weave: 0.4 m squares of two bricks each, every other square turned, in warm colours
		vec2 q = p / 0.4;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float turn = mod(cell.x + cell.y, 2.0);
		float u = mix(f.x, f.y, turn);
		vec2 brick = cell * 2.0 + vec2(step(0.5, u), turn * 3.0);
		float id = hash(brick);
		vec3 k = textureGrad(tex, p * 0.9 + id * 3.1, dFdx(p) * 0.9, dFdy(p) * 0.9).rgb;
		nm = textureGrad(tex_n, p * 0.9 + id * 3.1, dFdx(p) * 0.9, dFdy(p) * 0.9).xyz * 2.0 - 1.0;
		bump = 0.4;
		c = id < 0.45 ? vec3(0.66, 0.45, 0.36) : (id < 0.8 ? vec3(0.72, 0.60, 0.47) : vec3(0.63, 0.59, 0.55));
		c *= (0.90 + 0.18 * hash(brick + 7.1)) * (1.0 + 0.55 * (k.r - 0.5) + 0.3 * macro);
		float split = (1.0 - smoothstep(0.02, 0.03 + max(fwidth(q).x, fwidth(q).y) * 0.7, abs(u - 0.5))) * detail_fade(q);
		tilt = (smoothstep(0.07, 0.02, f) - smoothstep(0.93, 0.98, f)) * -0.45 * detail_fade(q * 3.0);
		c = mix(c, vec3(0.40, 0.33, 0.27), max(joints(q, vec2(0.025), fwidth(q)), split) * 0.8);
	} else if (kind == 8) {
		vec3 k = texture(tex, p * 1.1).rgb;
		c = vec3(0.90, 0.90, 0.87) * (1.0 + 0.6 * (k.r - 0.5));
		// tyres have worn it a little
		c *= 1.0 - 0.16 * smoothstep(0.45, 0.80, texture(cloud, p * 0.5).g);
		// and chipped it down to the asphalt in small flakes where they drive most
		float flake = texture(cloud, p * 5.3 + 0.4).g * 0.6 + k.g * 0.4;
		float often = 0.10 * smoothstep(0.40, 0.75, texture(cloud, p * 0.45 + 0.7).g);
		c = mix(c, vec3(0.50, 0.50, 0.50), smoothstep(0.66, 0.72, flake + often) * 0.42);
		rough = 0.8;
	} else {
		vec3 k = texture(tex, s * 0.7).rgb;
		nm = texture(tex_n, s * 0.7).xyz * 2.0 - 1.0;
		bump = 0.45;
		c = vec3(0.735, 0.725, 0.70) * (1.0 + 0.7 * (k.r - 0.5) + 0.2 * macro);
		if (!flat_) {
			c *= mix(0.80, 1.0, smoothstep(0.15, 0.45, wpos.y));
			// the boards it was cast between: a seam every 2.5 m and every 1.25 m up, holes of the ties
			vec2 q = (s + vec2(0.4, -0.1)) / vec2(2.5, 1.25);
			vec2 board = floor(q);
			c *= 0.95 + 0.10 * hash(board + 2.2);
			float seam = joints(q, vec2(0.0022, 0.0044), fwidth(q));
			c = mix(c, c * 0.62, seam * 0.8);
			vec2 h = abs(fract(q) - 0.5) - vec2(0.36, 0.26);
			float hole = 1.0 - smoothstep(0.014, 0.022, length(h * vec2(2.5, 1.25)));
			c = mix(c, c * 0.5, hole * fade_out(fwidth(q) * 6.0));
			// rain leaves dark streaks below the top
			c *= 1.0 - 0.13 * smoothstep(0.55, 0.8, texture(cloud, vec2(s.x * 0.9, s.y * 0.06)).g);
		}
	}
	vec3 wn = normalize(n + t * (nm.x * bump + tilt.x) + b * (nm.y * (flat_ ? -1.0 : 1.0) * bump + tilt.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = to_linear(clamp(c, 0.0, 1.0));
	ROUGHNESS = rough;
	SPECULAR = spec;
}
