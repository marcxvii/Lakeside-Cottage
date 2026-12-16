shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform vec4 glass_tint : source_color = vec4(0.86, 0.94, 0.98, 0.06);
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float streak_scale : hint_range(1.0, 20.0) = 7.5;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Returns vec2(drop_mask, trail_mask) for one raindrop grid layer
vec2 rain_layer(vec2 uv, float t) {
	vec2 aspect = vec2(2.2, 1.0);
	vec2 st = uv * aspect;
	vec2 id = floor(st);
	float n = hash21(id);
	st.y += t * (0.28 + n * 0.22);

	vec2 gv = fract(st) - 0.5;
	float x_wiggle = sin(st.y * 6.0 + n * 6.2831) * 0.14;
	float drop_y = -sin(t * 1.4 + n * 6.2831) * 0.28;
	vec2 drop_pos = (gv - vec2(x_wiggle, drop_y)) / aspect;
	float drop = smoothstep(0.055, 0.015, length(drop_pos));

	// Vertical wet trail behind the sliding droplet
	vec2 trail_pos = (gv - vec2(x_wiggle, 0.0)) / aspect;
	float trail_x = smoothstep(0.032, 0.008, abs(trail_pos.x));
	float trail_y = smoothstep(-0.45, drop_y, gv.y) * smoothstep(drop_y + 0.06, drop_y - 0.02, gv.y);
	float trail = trail_x * trail_y * 0.55;

	return vec2(drop, trail);
}

void fragment() {
	float rain = clamp(rain_intensity, 0.0, 1.0);

	// Flip V so rain slides downward on BoxMesh side faces
	vec2 uv = vec2(UV.x * 2.2, UV.y) * streak_scale;
	vec2 layer1 = rain_layer(uv, TIME * 0.95);
	vec2 layer2 = rain_layer(uv * 1.65 + vec2(3.7, 1.9), TIME * 0.65);

	float drops = clamp(layer1.x + layer2.x * 0.75, 0.0, 1.0) * rain;
	float trails = clamp(layer1.y + layer2.y * 0.65, 0.0, 1.0) * rain;
	float wetness = clamp(drops + trails, 0.0, 1.0);

	// Physical Schlick Fresnel so clear glass is crystal-transparent head-on and catches crisp sky reflections at grazing angles
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.0);

	// Subtle cool condensation mist near glass edges only when raining
	vec2 edge_d = abs(UV - vec2(0.5)) * 2.0;
	float edge_mist = smoothstep(0.62, 1.0, max(edge_d.x, edge_d.y)) * 0.14 * rain;

	// Neutral cool-clear glass color (avoids absorbing warm indoor light into a muddy yellow sheet)
	vec3 base_col = mix(glass_tint.rgb * 0.65, vec3(0.88, 0.95, 1.0), fresnel * 0.85);
	vec3 drop_highlight = vec3(0.96, 0.99, 1.0);
	ALBEDO = mix(base_col, drop_highlight, clamp(drops * 0.8 + trails * 0.3 + edge_mist, 0.0, 1.0));
	ALPHA = clamp(glass_tint.a + fresnel * 0.20 + edge_mist + trails * 0.14 + drops * 0.36, 0.04, 0.68);

	ROUGHNESS = mix(0.025, 0.16, edge_mist * 2.5) * (1.0 - drops * 0.75);
	METALLIC = 0.12;
	SPECULAR = clamp(0.88 + fresnel * 0.12, 0.0, 1.0);
	EMISSION = vec3(0.80, 0.90, 0.98) * (drops * 0.10 + fresnel * 0.03);
}
