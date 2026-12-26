shader_type spatial;
// The dome with the baked clouds (tools/make_sky.gd). It turns slowly, so they drift.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_mix;

uniform sampler2D clouds : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 dir;

void vertex() {
	dir = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(MODELVIEW_MATRIX) * VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.0000001; // behind everything (reversed depth)
}

void fragment() {
	vec3 d = normalize(dir);
	vec2 uv = vec2(fract(atan(d.x, -d.z) / TAU + 1.0), 1.0 - asin(clamp(d.y, 0.0, 1.0)) / (PI * 0.5));
	// no mipmaps: the seam of atan would pick the smallest one
	vec4 c = textureLod(clouds, uv, 0.0);
	ALBEDO = pow(c.rgb, vec3(1.5)) * 1.45; // brighter than white, deeper below
	ALPHA = c.a;
}
