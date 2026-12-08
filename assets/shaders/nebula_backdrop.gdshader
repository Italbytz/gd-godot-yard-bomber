shader_type spatial;
render_mode unshaded, cull_disabled;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.04;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV * vec2(1.7, 1.0);
	float t = TIME * 0.035;

	float n1 = fbm(uv * 3.0 + vec2(t, -t * 0.6));
	float n2 = fbm(uv * 5.5 - vec2(t * 0.7, t * 0.4));

	vec3 base = vec3(0.015, 0.02, 0.045);
	vec3 neb_a = vec3(0.04, 0.11, 0.22) * smoothstep(0.32, 0.85, n1);
	vec3 neb_b = vec3(0.14, 0.04, 0.20) * smoothstep(0.45, 0.90, n2);

	// Crisp hashed starfield
	vec2 grid = uv * 95.0;
	vec2 id = floor(grid);
	vec2 gv = fract(grid) - 0.5;
	float h = hash21(id);
	float star = 0.0;
	if (h > 0.975) {
		float d = length(gv - (vec2(hash21(id + 3.1), hash21(id + 7.7)) - 0.5) * 0.6);
		float twinkle = 0.65 + 0.35 * sin(TIME * 2.2 + h * 40.0);
		star = smoothstep(0.14, 0.01, d) * twinkle;
	}

	ALBEDO = base + neb_a + neb_b + vec3(0.75, 0.86, 1.0) * star;
}
