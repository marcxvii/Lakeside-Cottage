shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Soft foam wake ribbons trailing moving boats. Vertex colour RGB tints the
// foam, alpha scales its opacity, UV.x runs across the ribbon and UV.y runs
// from the stern (0) to the far tail (1).

uniform float u_night_factor : hint_range(0.0, 1.0) = 0.75;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.3;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float nf = clamp(u_night_factor, 0.0, 1.0);
	float night_on = smoothstep(0.14, 0.84, nf);
	float dusk = sin(nf * 3.14159);
	float rain = clamp(u_rain_intensity, 0.0, 1.0);
	float across = clamp(UV.x, 0.0, 1.0);
	float along = clamp(UV.y, 0.0, 1.0);
	float edge = pow(max(sin(across * 3.14159), 0.0), 0.72);
	float fade = (1.0 - smoothstep(0.08, 1.0, along)) * smoothstep(0.0, 0.07, along);
	float n1 = vnoise(vec2(across * 5.0, along * 9.0 - TIME * 0.85));
	float n2 = vnoise(vec2(across * 12.0 + 3.7, along * 21.0 - TIME * 1.65));
	float foam = edge * fade * (0.50 + 0.50 * n1) * (0.70 + 0.30 * n2);
	foam *= (1.0 + rain * 0.22) * mix(1.0, 0.68, night_on);
	vec3 day_col = mix(vec3(0.93, 0.96, 0.98), vec3(0.60, 0.73, 0.83), smoothstep(0.10, 1.0, along));
	day_col = mix(day_col, vec3(0.96, 0.84, 0.72), 0.18 * dusk);
	vec3 night_col = mix(vec3(0.26, 0.31, 0.40), vec3(0.06, 0.09, 0.16), smoothstep(0.05, 1.0, along));
	night_col += vec3(0.12, 0.07, 0.035) * 0.35;
	vec3 col = mix(day_col, night_col, night_on) * COLOR.rgb;
	ALBEDO = col;
	ALPHA = clamp(foam * COLOR.a, 0.0, 1.0);
}
