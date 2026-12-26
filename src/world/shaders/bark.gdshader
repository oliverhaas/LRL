shader_type spatial;
// Trunks and branches: brown furrowed bark, or white birch bark with dark dashes.

uniform sampler2D bark : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float birch = 0.0;

void fragment() {
	vec3 t = texture(bark, UV).rgb;
	vec3 brown = mix(vec3(0.045, 0.032, 0.022), vec3(0.24, 0.185, 0.135), t.r);
	vec3 white = mix(vec3(0.03), vec3(0.78, 0.76, 0.70), t.g);
	ALBEDO = mix(brown, white, birch);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	vec3 n = texture(bark_n, UV).xyz * 2.0 - 1.0;
	vec3 side = normalize(cross(NORMAL, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
	NORMAL = normalize(NORMAL + side * n.x * 0.5 * (1.0 - birch));
}
