shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;

uniform float u_progress = 0.0;
uniform vec3 u_color : source_color = vec3(1.0, 0.48, 0.1);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}

	float radius = mix(0.06, 0.94, u_progress);
	float thickness = mix(0.14, 0.04, u_progress);
	float ring = exp(-pow((r - radius) / thickness, 2.0));
	float inner_wake = smoothstep(radius, radius - 0.22, r) * (1.0 - u_progress) * 0.35;

	float fade = pow(1.0 - u_progress, 1.35);
	vec3 crest_col = mix(u_color, vec3(1.0, 0.95, 0.72), ring * 0.65);
	vec3 col = crest_col * (ring * 1.9 + inner_wake) * fade;
	float alpha = clamp((ring + inner_wake) * fade, 0.0, 0.95);

	ALBEDO = col;
	ALPHA = alpha;
}
