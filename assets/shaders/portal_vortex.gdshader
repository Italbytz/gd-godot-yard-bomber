shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform vec3 u_color : source_color = vec3(0.0, 0.9, 1.0);
uniform float u_phase_offset = 0.0;
uniform float u_energy = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}

	float t = TIME + u_phase_offset;
	float angle = atan(p.y, p.x);

	// Dual counter-rotating spiral vortex arms (inspired by GPU shader techniques)
	float spiral_a = sin(angle * 4.0 - r * 11.0 + t * 3.8);
	float spiral_b = cos(angle * 6.0 + r * 7.5 - t * 2.5);
	float vortex = clamp(0.5 + 0.35 * spiral_a + 0.22 * spiral_b, 0.0, 1.0);

	// Event horizon dark core + bright accretion rim
	float core_dark = smoothstep(0.06, 0.44, r);
	float rim = exp(-abs(r - 0.86) * 14.0);
	float radial_pulse = 0.85 + 0.15 * sin(r * 16.0 - t * 5.0);

	vec3 inner_col = mix(vec3(0.02, 0.03, 0.08), u_color * (0.65 + 0.85 * vortex), core_dark);
	vec3 col = inner_col * radial_pulse + (u_color * 1.65 + vec3(0.35)) * rim;

	float edge_fade = smoothstep(1.0, 0.88, r);
	float alpha = clamp((0.55 + 0.45 * vortex + rim) * edge_fade, 0.0, 0.96);

	ALBEDO = col * u_energy;
	ALPHA = alpha;
}
