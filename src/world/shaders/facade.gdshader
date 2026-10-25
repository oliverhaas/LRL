shader_type spatial;
// Kenney palette with per-building colours. The palette is a fixed grid of swatches; the cream and
// white wall swatches take the wall colour and the mint roof swatch the roof colour (the other
// mint swatch is hedges and stays green), keeping
// their light-to-dark gradients as shading.

uniform sampler2D palette : filter_linear_mipmap, repeat_disable;
instance uniform vec3 wall_tint = vec3(1.0, 1.0, 0.94);
instance uniform vec3 roof_tint = vec3(0.38, 0.8, 0.55);
instance uniform float grey_walls = 0.0;  // 1 for city buildings, whose walls use the light grey swatch

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

bool in_cell(vec2 uv, vec2 lo, vec2 hi) {
	return uv.x >= lo.x && uv.x < hi.x && uv.y >= lo.y && uv.y < hi.y;
}

void fragment() {
	vec3 c = texture(palette, UV).rgb;
	vec2 uv = fract(UV);
	if (in_cell(uv, vec2(0.375, 0.5), vec2(0.5, 0.75)) || in_cell(uv, vec2(0.625, 0.25), vec2(0.6875, 0.5))) {
		c = wall_tint * clamp(luma(c) / 0.985, 0.0, 1.1);
	} else if (in_cell(uv, vec2(0.0, 0.25), vec2(0.125, 0.5))) {
		c = roof_tint * clamp(luma(c) / 0.69, 0.0, 1.2);
	} else if (grey_walls > 0.5 && in_cell(uv, vec2(0.0, 0.5), vec2(0.125, 0.75))) {
		c = mix(c, wall_tint * clamp(luma(c) / 0.66, 0.0, 1.0) * 0.82, 0.85);
	}
	ALBEDO = to_linear(c);
	ROUGHNESS = 0.85;
}
