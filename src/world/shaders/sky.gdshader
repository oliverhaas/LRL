shader_type sky;
// Clear summer sky: deep blue above, pale and warm at the horizon, a soft glow round the sun. The
// clouds are only in the light it casts and in reflections; the visible ones are on a dome (clouds.gdshader).

uniform sampler2D clouds : source_color, filter_linear, repeat_enable;

void sky() {
	float y = EYEDIR.y;
	float h = clamp(y, 0.0, 1.0);
	vec3 top = vec3(0.035, 0.16, 0.56);
	vec3 mid = vec3(0.13, 0.40, 0.86);
	vec3 low = vec3(0.55, 0.76, 0.95);
	vec3 c = mix(low, mid, 1.0 - exp(-h * 5.5));
	c = mix(c, top, smoothstep(0.12, 1.0, h));
	float mu = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
	c += vec3(1.0, 0.86, 0.62) * (pow(mu, 9.0) * 0.12 + pow(mu, 90.0) * 0.25);
	c += vec3(1.0, 0.95, 0.85) * smoothstep(0.99965, 0.99985, mu) * 12.0;
	if (y < 0.0) {
		c = mix(low, vec3(0.20, 0.23, 0.16), smoothstep(0.0, -0.12, y));
	}
	if (AT_CUBEMAP_PASS && y > 0.0) {
		vec4 k = texture(clouds, vec2(fract(atan(EYEDIR.x, -EYEDIR.z) / TAU + 1.0), 1.0 - asin(h) / (PI * 0.5)));
		c = mix(c, k.rgb * k.rgb * 1.8, k.a);
	}
	COLOR = c * 0.92;
}
