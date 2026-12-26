shader_type spatial;
// The land round the town: meadow close by, a patchwork of fields with hedgerows further out, dark
// ground under the woods.

uniform sampler2D tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloud : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D woods : filter_linear, repeat_disable;
uniform float size = 3000.0;

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 to_linear(vec3 c) {
	c = max(c, vec3(0.0)); // thin edges extrapolate below zero
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	vec3 k = texture(tex, p * 0.23).rgb;
	float macro = texture(cloud, p * 0.021).g * 0.6 + texture(cloud, p * 0.0053 + 0.3).g * 0.4 - 0.5;
	vec3 meadow = mix(vec3(0.25, 0.37, 0.14), vec3(0.43, 0.53, 0.235), clamp(k.r * 1.1 - 0.05, 0.0, 1.0));
	meadow *= 1.0 + 0.5 * macro;
	// fields: a skewed grid of strips, each with its own crop
	vec2 q = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * p + 26.0 * vec2(texture(cloud, p * 0.0011).g, texture(cloud, p * 0.0013 + 0.5).g);
	vec2 g = q / vec2(118.0, 74.0);
	g.x += 0.37 * floor(g.y);
	vec2 id = floor(g);
	float crop = hash(id);
	vec3 f = meadow;
	if (crop < 0.24) f = vec3(0.83, 0.71, 0.38);
	else if (crop < 0.34) f = vec3(0.88, 0.80, 0.20);
	else if (crop < 0.50) f = vec3(0.40, 0.56, 0.20);
	else if (crop < 0.60) f = vec3(0.60, 0.49, 0.36);
	else if (crop < 0.76) f = vec3(0.62, 0.70, 0.32);
	float rows = hash(id + 3.1) > 0.5 ? q.x : q.y;
	float fine = clamp(1.4 - fwidth(rows) * 0.9, 0.0, 1.0);
	f *= 1.0 + 0.10 * sin(rows * 1.6) * fine + 0.35 * macro;
	vec2 e = min(fract(g), 1.0 - fract(g)) * vec2(118.0, 74.0);
	float edge = min(e.x, e.y);
	float fw = fwidth(edge);
	f = mix(vec3(0.17, 0.28, 0.11), f, smoothstep(1.6 - fw, 2.6 + fw, edge));
	vec2 out_ = max(abs(p - vec2(0.0, 40.0)) - vec2(222.0, 196.0), 0.0);
	vec3 c = mix(meadow, f, smoothstep(30.0, 60.0, length(out_)));
	c = mix(c, vec3(0.13, 0.22, 0.09), smoothstep(0.35, 0.65, texture(woods, p / size + 0.5).r));
	ALBEDO = to_linear(c);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
