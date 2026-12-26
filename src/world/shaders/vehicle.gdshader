shader_type spatial;
// Kenney vehicles with real surfaces. As in facade.gdshader the swatch says what a part is: paint,
// tyre, plastic, glass, lamp. Paint is glossy, glass is dark and mirrors the sky, tyres are rubber.
// Number plates, door seams and door handles are drawn at their places on the body.

uniform sampler2D palette : filter_linear_mipmap, repeat_disable;
uniform sampler2D plates : source_color, filter_linear_mipmap_anisotropic, repeat_disable;  // one per row
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
const float PLATES = 8.0;

instance uniform vec4 paint = vec4(0.0);  // rgb: the colour of the body, a: 1 if it has its own
instance uniform float plate = 0.0;
// where the side windows are on the body: back end, front end, lower edge; w: doors on a side
instance uniform vec4 doors = vec4(0.0);
instance uniform vec2 plate_y = vec2(-9.0);  // lower edges of the plates: front, back
instance uniform float body = 0.0;  // 1 on the body, 0 on wheels and other parts
instance uniform float many = 0.0;  // 1 in a MultiMesh: paint from its colours, plate from its custom data

varying vec3 opos;
varying vec3 onorm;
varying flat vec4 coat;
varying flat float row;

vec3 to_linear(vec3 c) {
	c = max(c, vec3(0.0)); // thin edges extrapolate below zero
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	opos = VERTEX;
	onorm = NORMAL;
	coat = many > 0.5 ? COLOR : paint;
	row = many > 0.5 ? INSTANCE_CUSTOM.r : plate;
}

// How much of a line of the given half width covers this pixel at distance d from its middle.
float line(float d, float w) {
	float f = fwidth(d);
	return clamp((w - abs(d)) / max(f, 1e-5) + 0.5, 0.0, 1.0) * min(1.0, 2.0 * w / max(f, 1e-5));
}

void fragment() {
	vec2 uv = fract(UV);
	ivec2 cell = ivec2(uv * vec2(16.0, 4.0));
	int col = cell.x / 2;
	bool glass = cell.y == 3 && col == 0;
	bool head = cell.y == 3 && col == 1;
	bool tail = cell.y == 3 && col == 2;
	bool blue = cell.y == 3 && col == 3;
	bool tyre = cell.y == 2 && col == 2;
	bool plastic = cell.y == 2 && col == 3;
	bool white = cell.y == 2 && col == 6;
	bool metal = cell.y == 2 && col == 5;
	bool painted = cell.y == 1 && col >= 3;
	vec3 n = normalize(onorm);
	vec3 an = abs(n);
	vec3 c = texture(palette, UV).rgb;
	float light = dot(c, vec3(0.3, 0.6, 0.1));
	float rough = 0.55;
	float spec = 0.5;
	float coat_ = 0.0;
	vec3 glow = vec3(0.0);

	if (painted || white) {
		if (painted && coat.a > 0.5) {
			c = coat.rgb * (0.86 + 0.22 * (1.0 - fract(uv.y * 4.0)));
		} else if (white) {
			c *= vec3(0.93, 0.93, 0.92);
		}
		rough = 0.32;
		coat_ = 0.7;
	} else if (tyre) {
		c = vec3(0.155, 0.155, 0.165) * (0.8 + 1.0 * light);
		rough = 0.92;
		spec = 0.25;
	} else if (plastic) {
		c = mix(vec3(0.27, 0.28, 0.31), c, 0.35);
		rough = 0.6;
	} else if (metal) {
		rough = 0.35;
	}
	if (body > 0.5) {
		float low_ = opos.z > 0.0 ? plate_y.x : plate_y.y;
		if (white && an.z > 0.9 && abs(opos.x) < 0.176 && opos.y > low_ - 0.01 && opos.y < low_ + 0.19) {
			vec2 q = vec2(0.5 + opos.x * sign(n.z) / 0.35, 1.0 - (opos.y - low_) / 0.175);
			q = clamp(q, 0.01, 0.99);
			c = texture(plates, vec2(q.x, (q.y + floor(row + 0.5)) / PLATES)).rgb;
			c = mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
			coat_ = 0.0;
			rough = 0.45;
		}
		if (doors.w > 0.5 && an.x > 0.7 && (painted || white || plastic) && opos.y < doors.z + 0.02) {
			float mid = mix(doors.x, doors.y, 0.47);
			float low = 0.33;
			float up = step(low, opos.y);
			float seam = max(max(line(opos.z - doors.x + 0.02, 0.008), line(opos.z - doors.y - 0.10, 0.008)),
				doors.w > 1.5 ? line(opos.z - mid, 0.008) : 0.0) * up;
			float across = step(doors.x - 0.02, opos.z) * step(opos.z, doors.y + 0.10);
			seam = max(seam, line(opos.y - low, 0.008) * across);
			c *= 1.0 - 0.62 * seam;
			// the handles just under the windows, at the back end of each door
			float hy = opos.y - doors.z + 0.10;
			float h1 = opos.z - mix(doors.x, mid, 0.22);
			float h2 = opos.z - mix(mid, doors.y, 0.18);
			float handle = step(abs(hy), 0.018) * step(doors.w > 1.5 ? min(abs(h1), abs(h2)) : abs(h1), 0.055);
			c = mix(c, vec3(0.13, 0.13, 0.14), handle);
		}
		// road dust along the sills
		if (painted || white || plastic) {
			c = mix(c, vec3(0.42, 0.39, 0.35), 0.35 * smoothstep(0.42, 0.18, opos.y));
			rough = mix(rough, 0.8, smoothstep(0.45, 0.2, opos.y));
		}
	}
	vec3 wn = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 view = normalize(mat3(INV_VIEW_MATRIX) * VIEW);
	vec3 r = reflect(-view, wn);
	float facing = clamp(dot(view, wn), 0.0, 1.0);
	vec3 sky = mix(vec3(0.60, 0.74, 0.90), vec3(0.16, 0.38, 0.72), smoothstep(0.0, 0.7, r.y));
	sky = mix(vec3(0.17, 0.18, 0.16), sky, smoothstep(-0.05, 0.12, r.y));
	float cloud = smoothstep(0.50, 0.66, texture(clouds, vec2(atan(r.x, r.z) * 0.32, r.y * 0.45)).g);
	sky = mix(sky, vec3(0.95), cloud * smoothstep(0.05, 0.25, r.y) * 0.7);
	if (glass) {
		c = vec3(0.09, 0.115, 0.14);
		rough = 0.05;
		spec = 0.9;
		glow = sky * (0.10 + 0.75 * pow(1.0 - facing, 3.0)) * 0.8;
	} else if (head) {
		c = vec3(0.93, 0.92, 0.86) * (0.72 + 0.28 * smoothstep(0.1, 0.9, light));
		rough = 0.12;
		glow = vec3(0.30, 0.28, 0.22);
	} else if (tail) {
		c = vec3(0.70, 0.07, 0.06);
		rough = 0.15;
		glow = vec3(0.10, 0.004, 0.003);
	} else if (blue) {
		c = vec3(0.05, 0.16, 0.72);
		rough = 0.12;
		glow = vec3(0.01, 0.05, 0.30);
	} else if (coat_ > 0.0) {
		glow = sky * coat_ * (0.03 + 0.42 * pow(1.0 - facing, 5.0));
	}
	ALBEDO = to_linear(clamp(c, 0.0, 1.0));
	EMISSION = glow;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
