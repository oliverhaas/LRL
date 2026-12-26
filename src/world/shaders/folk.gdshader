shader_type spatial;
// People (folk.gd). COLOR: the colour (sRGB), its alpha the kind of surface; CUSTOM0: the place on the
// body at rest, so patterns and faces stay put while the bones move.
render_mode diffuse_lambert_wrap;

uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform float blink = 0.0;  // everybody blinks in a time of their own
instance uniform float dizzy = 0.0;  // 1: swirls for eyes and a wobbly mouth, after a knockout

varying vec3 rest;

vec3 to_linear(vec3 c) {
	c = max(c, vec3(0.0)); // thin edges extrapolate below zero
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

// 1 inside, smooth at any distance; d is a signed distance in the units of the body
float inside(float d) {
	float fw = max(fwidth(d), 0.0002);
	return 1.0 - smoothstep(-0.6 * fw, 0.6 * fw, d);
}

void vertex() {
	rest = CUSTOM0.xyz;
}

void fragment() {
	int kind = int(COLOR.a * 6.0 + 0.5);  // 0 skin, 1 face, 2 cloth, 3 striped cloth, 4 hair, 5 shoe, 6 lens
	vec3 c = COLOR.rgb;
	float rough = 0.75;
	float spec = 0.3;
	if (kind <= 1 || kind == 6) {
		rough = 0.62;
		if (kind != 0) {
			vec2 q = vec2(abs(rest.x), rest.y);
			// rosy cheeks
			c = mix(c, c * vec3(1.06, 0.80, 0.76), smoothstep(0.036, 0.0, length((q - vec2(0.098, 0.437)) * vec2(1.0, 1.25))) * 0.75);
			float t = fract((TIME + blink * 7.0) / (3.4 + 0.15 * blink));
			float open_ = 1.0 - 0.92 * smoothstep(0.0, 0.012, t) * smoothstep(0.045, 0.028, t);
			vec2 e = (q - vec2(0.076, 0.484)) / vec2(1.0, open_);
			float eye = inside((length(e / vec2(0.0185, 0.0265)) - 1.0) * 0.02 * open_);
			vec3 iris = mix(vec3(0.10, 0.075, 0.07), vec3(0.24, 0.16, 0.12), smoothstep(0.01, -0.022, e.y));
			// the light in the eyes comes from the same side in both
			vec2 g = vec2(rest.x - sign(rest.x) * 0.076 + 0.0065, (rest.y - 0.4935) / open_);
			iris = mix(iris, vec3(1.0), inside(length(g) - 0.0062));
			if (dizzy > 0.5) {
				// a swirl on the white of each eye, turning
				vec2 w = vec2(rest.x - sign(rest.x) * 0.076, rest.y - 0.486);
				float wr = length(w);
				float arm = abs(fract(wr / 0.0125 - atan(w.y, w.x * sign(rest.x)) / 6.28318 - TIME * 0.7) - 0.5) * 0.0125;
				iris = mix(vec3(0.97, 0.96, 0.93), vec3(0.16, 0.12, 0.12), inside(max(0.0036 - arm, wr - 0.0300)));
				eye = inside(wr - 0.0325);
				iris = mix(iris, vec3(0.16, 0.12, 0.12), inside(0.0295 - wr));
			}
			c = mix(c, iris, eye);
			// brows
			float brow = q.y - 0.5265 + 18.0 * (q.x - 0.074) * (q.x - 0.074);
			c = mix(c, c * vec3(0.52, 0.42, 0.38), inside(max(abs(brow) - 0.0032, abs(q.x - 0.074) - 0.021)) * 0.8);
			// a smile
			float smile = rest.y - 0.411 - 7.0 * rest.x * rest.x;
			if (dizzy > 0.5) {
				smile = rest.y - 0.413 - 0.0065 * sin(rest.x * 170.0);
			}
			c = mix(c, vec3(0.42, 0.17, 0.15), inside(max(abs(smile) - 0.0042, q.x - 0.037)));
			if (kind == 6) {
				c = mix(c, vec3(0.16, 0.13, 0.13), inside(0.041 - length(q - vec2(0.072, 0.483))));
				rough = 0.12;
				spec = 0.7;
			}
		}
	} else if (kind == 4) {
		// strands from the crown down
		float a = atan(rest.x, rest.z + 0.02);
		float s = texture(grain, vec2(a * 1.9, rest.y * 0.55)).r + texture(grain, vec2(a * 4.3, rest.y * 0.8 + 0.4)).r - 1.0;
		c *= 1.0 + 0.55 * s;
		rough = 0.52;
		spec = 0.4;
	} else {
		if (kind == 3) {
			float y = fract(rest.y / 0.046);
			float fw = fwidth(rest.y / 0.046);
			c = mix(c, vec3(0.94, 0.94, 0.92), smoothstep(-fw, fw, 0.22 - abs(y - 0.5)));
		}
		float s = texture(grain, rest.xy * 3.1 + rest.z * 2.3).r - 0.5;
		c *= 1.0 + 0.28 * s;
		rough = kind == 5 ? 0.5 : 0.92;
		spec = kind == 5 ? 0.45 : 0.2;
	}
	ALBEDO = to_linear(clamp(c, 0.0, 1.0));
	ROUGHNESS = rough;
	SPECULAR = spec;
}
