shader_type spatial;
// The beacon's beam: golden light, soft at its sides, thinning out upward; and its ring on the ground.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, fog_disabled;

uniform bool ring = false;
uniform float tall = 13.0;  // how high the light reaches, metres
uniform float strength = 1.0;

varying float up;

void vertex() {
	up = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	ALBEDO = vec3(1.0, 0.56, 0.03);
	if (ring) {
		float d = length(UV - 0.5) * 2.0;
		float wave = fract(TIME * 0.45);
		float pulse = smoothstep(0.10, 0.0, abs(d - 0.45 - 0.5 * wave)) * (1.0 - wave);
		float edge = smoothstep(0.07, 0.03, abs(d - 0.56));
		float inside = (1.0 - smoothstep(0.0, 0.56, d)) * 0.25 + step(d, 0.56) * 0.18;
		ALPHA = clamp(edge * 0.95 + pulse * 0.6 + inside, 0.0, 1.0) * step(d, 1.0);
	} else {
		float side = pow(clamp(dot(normalize(NORMAL), normalize(vec3(VIEW.x, 0.0, VIEW.z))), 0.0, 1.0), 1.6);
		ALPHA = 0.60 * strength * side * exp(-max(up - 0.15, 0.0) / (tall * 0.38)) * smoothstep(13.0, 9.0, up);
	}
}
