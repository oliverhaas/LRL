shader_type spatial;
// Threads of falling water (UV: across, seconds since the nozzle) and the rings they make.
render_mode cull_disabled, diffuse_lambert_wrap, depth_draw_never;

uniform bool ring = false;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	ALBEDO = vec3(0.86, 0.93, 0.97);
	if (ring) {
		vec2 o = UV - 0.5;
		// no thread falls quite steadily: the rings lose their shape and their beat
		vec3 at = MODEL_MATRIX[3].xyz;
		float own = at.x * 3.7 + at.z * 5.3;
		o += (vec2(noise(UV * 5.0 + own + TIME * 1.1), noise(UV * 5.0 - own - TIME * 0.9)) - 0.5) * 0.13;
		float d = length(o) * 2.0;
		float beat = noise(vec2(own, d * 3.0 - TIME * 1.6));
		float waves = (sin(d * 19.0 - TIME * 8.0 + own + beat * 4.0) * 0.5 + 0.5) * (0.25 + beat);
		float foam = (1.0 - smoothstep(0.10, 0.34, d)) * (0.5 + 0.5 * noise(UV * 22.0 + TIME * 3.0));
		ALPHA = clamp(foam * 0.8 + pow(waves, 4.0) * (1.0 - smoothstep(0.25, 0.95, d)) * 0.35, 0.0, 1.0);
	} else {
		float across = 1.0 - pow(abs(UV.x - 0.5) * 2.0, 2.0);
		// what left the nozzle together stays together
		float drops = noise(vec2(UV.x * 2.0, (UV.y - TIME) * 46.0));
		float thin = UV.y * 1.5;
		ALPHA = clamp(across * (0.35 + 0.9 * smoothstep(thin * 0.45, thin * 0.45 + 0.35, drops)) * 0.75, 0.0, 1.0);
	}
	ROUGHNESS = 0.1;
	SPECULAR = 0.8;
}
