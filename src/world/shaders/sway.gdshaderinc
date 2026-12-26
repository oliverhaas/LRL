// How the wind moves a plant at the world position w; root is where the plant stands. In world space.
vec3 sway_at(vec3 w, vec3 root) {
	// gusts run over the town from the west; every branch also trembles by itself
	float gust = sin(TIME * 0.9 - w.x * 0.11 + w.z * 0.05) * 0.5 + 0.5;
	float sway = sin(TIME * 1.5 + root.x * 1.7 + root.z * 0.9 + w.y * 0.35) * (0.35 + 0.65 * gust);
	float flutter = sin(TIME * 4.7 + w.x * 3.1 + w.y * 2.3 + w.z * 2.7);
	float high = min(w.y * 0.16, 1.0);
	return vec3(0.055, 0.0, 0.03) * sway * high + vec3(0.012, 0.018, 0.012) * flutter;
}
