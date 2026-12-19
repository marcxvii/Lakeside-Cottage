shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Procedural volumetric flame tongues: two crossed quads share one material.
// Noise scrolls upward with a hot core, a cooler orange body and a soft alpha
// envelope, so the silhouette licks and breaks up over time instead of
// reading as a static cone.

uniform float u_time = 0.0;
uniform float u_speed = 1.0;
uniform float u_intensity = 1.0;
uniform vec3 u_core_color : source_color = vec3(1.0, 0.80, 0.40);
uniform vec3 u_mid_color : source_color = vec3(1.0, 0.42, 0.10);
uniform vec3 u_tip_color : source_color = vec3(0.72, 0.12, 0.02);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.07 + vec2(11.3, 4.7);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	float t = u_time * u_speed;
	float y = 1.0 - UV.y;
	float x = UV.x - 0.5;

	// Two turbulence octaves scrolling upward faster toward the tip
	vec2 np = vec2(x * 4.2, y * 2.6 - t * 1.55);
	float n1 = fbm(np);
	float n2 = fbm(vec2(x * 7.5 + 3.1, y * 4.4 - t * 2.4));
	float wobble = (n1 - 0.5) * 0.36 * y + (n2 - 0.5) * 0.14 * y;
	float body = 1.0 - smoothstep(0.05, 0.34, abs(x + wobble));

	// Tongue profile: broad base narrowing as it rises, tips break into wisps
	float profile = pow(clamp(1.0 - y, 0.0, 1.0), 1.15);
	float breakup = smoothstep(0.34, 0.78, n1 + (1.0 - y) * 0.42);
	float flame = body * profile * (0.42 + 0.58 * breakup);
	flame *= smoothstep(0.0, 0.06, y) * (1.0 - smoothstep(0.84, 1.0, y));
	flame *= u_intensity;

	float heat = clamp(flame * 1.55, 0.0, 1.0);
	vec3 col = mix(u_tip_color, u_mid_color, smoothstep(0.05, 0.55, heat));
	col = mix(col, u_core_color, smoothstep(0.55, 0.95, heat));

	ALBEDO = col;
	ALPHA = clamp(flame * 1.45, 0.0, 1.0);
}
