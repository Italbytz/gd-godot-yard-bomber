shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 u_base_color : source_color = vec3(0.015, 0.02, 0.045);
uniform vec3 u_nebula_a : source_color = vec3(0.04, 0.11, 0.22);
uniform vec3 u_nebula_b : source_color = vec3(0.14, 0.04, 0.20);
uniform vec3 u_ribbon_color : source_color = vec3(0.08, 0.35, 0.55);
uniform vec3 u_star_color : source_color = vec3(0.75, 0.86, 1.0);
uniform float u_nebula_gain : hint_range(0.0, 2.0) = 1.0;
uniform float u_ribbon_gain : hint_range(0.0, 2.0) = 0.25;
uniform float u_star_gain : hint_range(0.0, 2.0) = 0.85;
uniform float u_speed : hint_range(0.0, 3.0) = 1.0;
uniform float u_flash : hint_range(0.0, 1.0) = 0.0;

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
	float t = TIME * 0.035 * u_speed;

	float n1 = fbm(uv * 3.0 + vec2(t, -t * 0.6));
	float n2 = fbm(uv * 5.5 - vec2(t * 0.7, t * 0.4) + n1 * 0.45);
	float filaments = pow(1.0 - abs(n2 * 2.0 - 1.0), 4.0);

	vec3 neb_a = u_nebula_a * smoothstep(0.32, 0.85, n1);
	vec3 neb_b = u_nebula_b * smoothstep(0.45, 0.90, n2);
	vec3 ribbon = u_ribbon_color * filaments * u_ribbon_gain * (1.0 + 1.4 * u_flash);
	vec3 col = u_base_color + (neb_a + neb_b) * u_nebula_gain * (1.0 + 0.6 * u_flash) + ribbon;

	// Crisp hashed starfield (disabled automatically when u_star_gain == 0.0)
	if (u_star_gain > 0.001) {
		vec2 grid = uv * 95.0;
		vec2 id = floor(grid);
		vec2 gv = fract(grid) - 0.5;
		float h = hash21(id);
		if (h > 0.975) {
			float d = length(gv - (vec2(hash21(id + 3.1), hash21(id + 7.7)) - 0.5) * 0.6);
			float twinkle = 0.65 + 0.35 * sin(TIME * 2.2 * max(u_speed, 0.25) + h * 40.0);
			float star = smoothstep(0.14, 0.01, d) * twinkle * u_star_gain;
			col += u_star_color * star;
		}
	}

	ALBEDO = col;
}
