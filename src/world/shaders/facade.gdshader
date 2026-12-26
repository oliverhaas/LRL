shader_type spatial;
// Kenney buildings in their own colours and with real surfaces. The palette is a fixed grid of
// swatches, each with a gradient from light to dark: the cell says what a part is (wall, trim, roof,
// glass, door, bush), the place in the cell how light it is. Walls get plaster, roofs rows of tiles,
// windows glass that mirrors the sky.

uniform sampler2D palette : filter_linear_mipmap, repeat_disable;
uniform sampler2D concrete : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec3 wall_tint = vec3(1.0, 1.0, 0.94);
instance uniform vec3 roof_tint = vec3(0.70, 0.29, 0.21);
instance uniform vec3 trim_tint = vec3(0.93, 0.91, 0.86);
instance uniform vec3 door_tint = vec3(0.36, 0.24, 0.17);
instance uniform float grey_walls = 0.0;  // 1 for city buildings, whose walls use the light grey swatch

instance uniform float shelves = 0.0;  // 1: shops with goods behind the windows at the street
instance uniform float many = 0.0;  // 1 in a MultiMesh: walls from its colours, roofs from its custom data

varying flat vec3 wall_c;
varying flat vec3 roof_c;
varying vec3 wpos;
varying vec3 wnorm;

vec3 to_linear(vec3 c) {
	c = max(c, vec3(0.0)); // thin edges extrapolate below zero
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// What stands behind a shop window: goods on shelves half a metre back, dim and warm.
vec3 shop_window(vec2 p, vec3 look, vec3 n, vec3 t) {
	vec2 q = p + vec2(dot(look, t), look.y) * 0.55 / max(-dot(look, n), 0.15);
	float shelf = 0.52;
	float row = floor(q.y / shelf);
	float y = fract(q.y / shelf) * shelf;
	float slot = 0.21;
	float id = floor(q.x / slot);
	float x = abs(fract(q.x / slot) - 0.5) * slot;
	float a = hash(vec2(id, row));
	float b = hash(vec2(id + 17.0, row * 3.0));
	float high = 0.14 + 0.26 * a;
	float wide = 0.055 + 0.045 * b;
	vec3 c = vec3(0.40, 0.33, 0.25) * (0.7 + 0.5 * y / shelf);
	const vec3 COLOURS[7] = {vec3(0.74, 0.22, 0.16), vec3(0.86, 0.62, 0.20), vec3(0.24, 0.42, 0.62), vec3(0.88, 0.84, 0.74),
		vec3(0.34, 0.50, 0.28), vec3(0.55, 0.34, 0.20), vec3(0.80, 0.52, 0.46)};
	vec3 thing = COLOURS[int(b * 6.99)];
	thing *= 0.75 + 0.35 * smoothstep(wide, 0.0, x);
	thing = mix(thing, vec3(0.85, 0.83, 0.76), step(abs(y - 0.04 - high * 0.45), 0.035) * step(0.4, a));
	float there = smoothstep(0.004, -0.004, x - wide) * smoothstep(0.004, -0.004, y - 0.04 - high) * step(0.12, b);
	c = mix(c, thing, there);
	c = mix(c, vec3(0.42, 0.29, 0.18), step(y, 0.04));
	return c * 0.72;
}

void vertex() {
	wall_c = many > 0.5 ? COLOR.rgb : wall_tint;
	roof_c = many > 0.5 ? INSTANCE_CUSTOM.rgb : roof_tint;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec2 uv = fract(UV);
	if (uv.y >= 0.75 && uv.x >= 0.125 && uv.x < 0.25) {
		VERTEX = vec3(0.0); // the bushes: Town plants real ones there
	}
}

void fragment() {
	vec2 uv = fract(UV);
	ivec2 cell = ivec2(uv * vec2(16.0, 8.0));
	bool mid = uv.y >= 0.5 && uv.y < 0.75;
	bool wall = mid && cell.x >= 6 && cell.x < 8;
	bool trim = mid && cell.x < 2;
	bool door = mid && cell.x >= 2 && cell.x < 4;
	bool ledge = mid && cell.x >= 8 && cell.x < 10 && grey_walls > 0.5 && wpos.y < 1.2;
	bool roof = uv.y >= 0.25 && uv.y < 0.5 && cell.x < 2;
	bool glass = uv.y >= 0.25 && uv.y < 0.5 && cell.x >= 10 && cell.x < 12;
	float shade = 1.0 - clamp(fract(uv.y * 4.0), 0.0, 1.0);  // the swatch's gradient, without its steps

	vec3 n = normalize(wnorm);
	vec3 an = abs(n);
	vec3 t = an.y > 0.92 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 b = cross(n, t);
	vec2 p = vec2(dot(wpos, t), dot(wpos, b));
	float grain = texture(concrete, p * 0.6).r - 0.5;
	vec3 nm = texture(concrete_n, p * 0.6).xyz * 2.0 - 1.0;
	vec3 c = texture(palette, UV).rgb;
	float rough = 0.9;
	float bump = 0.35;
	float spec = 0.35;
	vec2 tilt = vec2(0.0);
	if (wall) {
		c = wall_c * (0.92 + 0.08 * shade) * (1.0 + 0.32 * grain);
		// splashes and dust just above the ground
		c *= mix(vec3(0.80, 0.77, 0.72), vec3(1.0), smoothstep(0.0, 0.9, wpos.y - 0.17 + grain * 0.5));
	} else if (trim) {
		if (grey_walls > 0.5) {
			c = wall_c * (0.78 + 0.12 * shade) * (1.0 + 0.3 * grain);
		} else {
			c = trim_tint * (0.86 + 0.14 * shade) * (1.0 + 0.2 * grain);
		}
		rough = 0.75;
	} else if (roof) {
		// rows of tiles up the slope, every other row shifted by half a tile
		vec2 q = p / vec2(0.30, 0.34);
		vec2 fw = fwidth(q);
		float fade = clamp(1.4 - max(fw.x, fw.y) * 1.6, 0.0, 1.0);
		float row = floor(q.y);
		float x = q.x + 0.5 * mod(row, 2.0);
		vec2 f = vec2(fract(x), fract(q.y));
		float v = hash(vec2(floor(x), row));
		float steep = an.y > 0.985 ? 0.0 : fade;
		float round_ = 1.0 - pow(abs(f.x - 0.5) * 2.0, 3.0);
		float lip = smoothstep(0.0, 0.16, f.y);
		c = roof_c * (0.86 + 0.14 * shade);
		c *= 1.0 + (v - 0.5) * 0.26 * steep;
		c *= mix(1.0, (0.55 + 0.45 * lip) * (0.78 + 0.22 * round_), steep);
		c *= 1.0 + 0.5 * (texture(concrete, wpos.xz * 0.09).g - 0.5);
		tilt = vec2((f.x - 0.5) * 1.1, -0.35 + 0.5 * (1.0 - lip)) * steep;
		rough = 0.78;
	} else if (glass) {
		// a dim room behind it: darker below, a pale curtain at the top
		c = mix(vec3(0.10, 0.13, 0.17), vec3(0.30, 0.36, 0.42), smoothstep(0.2, 0.9, shade));
		if (shelves > 0.5 && wpos.y < 3.4 && an.y < 0.3) {
			c = shop_window(p, normalize((INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz), n, t);
		}
		rough = 0.06;
		spec = 0.9;
		bump = 0.0;
	} else if (ledge) {
		c = door_tint * 0.8 * (1.0 + 0.25 * grain);
		rough = 0.6;
	} else if (door) {
		c = door_tint * (0.75 + 0.25 * shade) * (1.0 + 0.25 * grain);
		rough = 0.6;
	} else {
		c *= 1.0 + 0.2 * grain;
	}
	vec3 wn = normalize(n + (t * (nm.x * bump + tilt.x) + b * (nm.y * bump + tilt.y)));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = to_linear(clamp(c, 0.0, 1.0));
	if (glass) {
		// glass mirrors the open sky even where the sky probe has only its average
		vec3 view = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 r = reflect(-view, n);
		float fres = 0.10 + 0.75 * pow(1.0 - clamp(dot(view, n), 0.0, 1.0), 3.0);
		vec3 sky = mix(vec3(0.62, 0.76, 0.90), vec3(0.16, 0.38, 0.72), smoothstep(0.0, 0.6, r.y));
		sky = mix(vec3(0.20, 0.24, 0.20), sky, smoothstep(-0.03, 0.06, r.y));
		float cloud = smoothstep(0.50, 0.66, texture(concrete, vec2(atan(r.x, r.z) * 0.32, r.y * 0.45)).g);
		sky = mix(sky, vec3(0.95), cloud * smoothstep(0.02, 0.15, r.y) * 0.75);
		EMISSION = sky * fres * 0.75;
	}
	ROUGHNESS = rough;
	SPECULAR = spec;
}
