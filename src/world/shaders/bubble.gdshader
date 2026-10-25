shader_type spatial;
// A soap bubble: nearly clear in the middle, coloured at the rim, and the colours shift as it moves.
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

instance uniform float fade = 1.0;
instance uniform float seed = 0.0;

void fragment() {
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 film = 0.5 + 0.5 * cos(6.2831 * (rim * 1.4 + seed + TIME * 0.12 + vec3(0.0, 0.33, 0.67)));
	ALBEDO = mix(vec3(0.9), film, 0.75);
	EMISSION = film * pow(rim, 3.0) * 0.35;
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	ALPHA = clamp(0.06 + pow(rim, 2.2) * 0.8, 0.0, 0.9) * fade;
}
