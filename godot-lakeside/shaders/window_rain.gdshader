shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Rain-reactive window glass. This is an overlay-only shader on purpose:
// screen-space refraction sampled an opaque-only prepass in Forward+, which
// replaced transparent layers behind the pane (harbour backdrop / water) with
// a coarse ghost copy and produced visible square mosaic tiles. Keeping the
// pane as a clean alpha overlay preserves every pixel of the real 3D view
// behind it on desktop, web and mobile alike.

uniform vec4 glass_tint : source_color = vec4(0.86, 0.94, 0.98, 0.035);
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float streak_scale : hint_range(1.0, 20.0) = 13.5;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Returns vec4(drop_mask, trail_mask, normal_x, normal_y) for one sliding rain layer.
vec4 sliding_rain_layer(vec2 uv, float t) {
	vec2 aspect = vec2(2.1, 1.0);
	vec2 st = uv * aspect;
	vec2 id = floor(st);
	float n = hash21(id);
	float slide = t * (0.24 + n * 0.20) + sin(t * 1.3 + n * 6.2831) * 0.09;
	st.y += slide;

	vec2 gv = fract(st) - 0.5;
	float x_wiggle = sin(st.y * 5.2 + n * 6.2831) * 0.16 + sin(st.y * 13.0 + n * 12.0) * 0.04;
	float drop_y = -sin(t * 1.35 + n * 6.2831) * 0.26;
	vec2 d_vec = (gv - vec2(x_wiggle, drop_y)) / aspect;
	float d_len = length(d_vec);
	float drop = 1.0 - smoothstep(0.010, 0.042, d_len);
	vec2 drop_n = (d_vec / max(d_len, 0.001)) * drop;

	vec2 t_vec = (gv - vec2(x_wiggle, 0.0)) / aspect;
	float trail_x = 1.0 - smoothstep(0.004, 0.022, abs(t_vec.x));
	float trail_y = smoothstep(-0.46, drop_y, gv.y) * (1.0 - smoothstep(drop_y - 0.02, drop_y + 0.05, gv.y));
	float bead_mod = 0.65 + 0.35 * sin(gv.y * 34.0 + n * 20.0);
	float trail = trail_x * trail_y * bead_mod * 0.46;
	vec2 trail_n = vec2(sign(t_vec.x) * trail_x * trail_y * 0.35, -0.15 * trail);

	return vec4(drop, trail, drop_n.x + trail_n.x, drop_n.y + trail_n.y);
}

vec3 static_micro_drops(vec2 uv, float t) {
	vec2 p = uv * 3.8;
	vec2 id = floor(p);
	vec2 gv = fract(p) - 0.5;
	float n = hash21(id + vec2(17.3, 9.1));
	vec2 offset = (vec2(n, hash21(id + vec2(4.7, 29.4))) - 0.5) * 0.55;
	vec2 dv = gv - offset;
	float r = length(dv);
	float life = 0.55 + 0.45 * sin(t * 0.35 + n * 6.2831);
	// Keep edge0 < edge1 for every value of life (smoothstep is undefined when
	// the edges are reversed; some Vulkan drivers turn that into giant tiles).
	float m = (1.0 - smoothstep(0.04, max(0.045, 0.14 * life), r)) * step(0.32, n);
	vec2 dn = (dv / max(r, 0.001)) * m * 0.45;
	return vec3(m, dn.x, dn.y);
}

void fragment() {
	float rain = clamp(rain_intensity, 0.0, 1.0);

	vec2 uv = vec2(UV.x * 2.2, UV.y) * streak_scale;
	vec4 layer1 = sliding_rain_layer(uv, TIME * 0.92);
	vec4 layer2 = sliding_rain_layer(uv * 1.62 + vec2(3.7, 1.9), TIME * 0.64);
	vec3 micro = static_micro_drops(uv + vec2(1.3, 7.1), TIME);

	float drops = clamp(layer1.x + layer2.x * 0.52 + micro.x * 0.30, 0.0, 1.0) * rain;
	float trails = clamp(layer1.y + layer2.y * 0.68, 0.0, 1.0) * rain;
	vec2 drop_grad = (layer1.zw + layer2.zw * 0.72 + micro.yz * 0.45) * rain;

	// Schlick-style Fresnel sheen on the flat pane; catches bright sky at grazing angles.
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.0);

	// Subtle condensation at pane edges during rain, cleared where drops slide through.
	vec2 edge_d = abs(UV - vec2(0.5)) * 2.0;
	float wipe_clear = clamp(1.0 - (drops + trails) * 0.85, 0.15, 1.0);
	float edge_mist = smoothstep(0.60, 1.0, max(edge_d.x, edge_d.y)) * 0.075 * rain * wipe_clear;

	// Individual droplets: a cool, slightly brighter rim and a soft wet-body fill.
	float rim_spec = clamp(length(drop_grad) * 1.55, 0.0, 1.0) * (0.45 + 0.55 * smoothstep(-0.2, 0.6, drop_grad.y));
	vec3 sheen = mix(vec3(0.54, 0.66, 0.75), vec3(0.86, 0.93, 0.98), clamp(fresnel * 0.85 + rim_spec * 0.55, 0.0, 1.0));
	vec3 drop_col = vec3(0.72, 0.82, 0.89);

	ALBEDO = mix(sheen, drop_col, clamp(drops * 0.26 + trails * 0.13 + rim_spec * 0.20, 0.0, 0.56));
	ALPHA = clamp(
		glass_tint.a * 0.55 + fresnel * 0.06 + edge_mist * 0.60
		+ drops * 0.29 + trails * 0.11 + micro.x * rain * 0.07,
		0.010, 0.46
	);
}
