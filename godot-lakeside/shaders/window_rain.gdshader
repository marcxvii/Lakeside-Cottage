shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
#endif

uniform vec4 glass_tint : source_color = vec4(0.86, 0.94, 0.98, 0.035);
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float streak_scale : hint_range(1.0, 20.0) = 13.5;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Returns vec4(drop_mask, trail_mask, normal_x, normal_y) for one sliding raindrop layer
vec4 sliding_rain_layer(vec2 uv, float t) {
	vec2 aspect = vec2(2.1, 1.0);
	vec2 st = uv * aspect;
	vec2 id = floor(st);
	float n = hash21(id);
	// Irregular gravity-driven stop-and-go sliding
	float slide = t * (0.24 + n * 0.20) + sin(t * 1.3 + n * 6.2831) * 0.09;
	st.y += slide;

	vec2 gv = fract(st) - 0.5;
	float x_wiggle = sin(st.y * 5.2 + n * 6.2831) * 0.16 + sin(st.y * 13.0 + n * 12.0) * 0.04;
	float drop_y = -sin(t * 1.35 + n * 6.2831) * 0.26;
	vec2 d_vec = (gv - vec2(x_wiggle, drop_y)) / aspect;
	float d_len = length(d_vec);
	float drop = smoothstep(0.058, 0.012, d_len);
	vec2 drop_n = (d_vec / max(d_len, 0.001)) * drop;

	// Vertical glistening wet trail + micro residual beads behind the sliding drop
	vec2 t_vec = (gv - vec2(x_wiggle, 0.0)) / aspect;
	float trail_x = smoothstep(0.030, 0.006, abs(t_vec.x));
	float trail_y = smoothstep(-0.46, drop_y, gv.y) * smoothstep(drop_y + 0.05, drop_y - 0.02, gv.y);
	float bead_mod = 0.65 + 0.35 * sin(gv.y * 34.0 + n * 20.0);
	float trail = trail_x * trail_y * bead_mod * 0.62;
	vec2 trail_n = vec2(sign(t_vec.x) * trail_x * trail_y * 0.35, -0.15 * trail);

	return vec4(drop, trail, drop_n.x + trail_n.x, drop_n.y + trail_n.y);
}

// Fine static condensation micro-beads clinging to the window pane
vec3 static_micro_drops(vec2 uv, float t) {
	vec2 p = uv * 3.8;
	vec2 id = floor(p);
	vec2 gv = fract(p) - 0.5;
	float n = hash21(id + vec2(17.3, 9.1));
	vec2 offset = (vec2(n, hash21(id + vec2(4.7, 29.4))) - 0.5) * 0.55;
	vec2 dv = gv - offset;
	float r = length(dv);
	float life = 0.55 + 0.45 * sin(t * 0.35 + n * 6.2831);
	float m = smoothstep(0.14 * life, 0.04, r) * step(0.32, n);
	vec2 dn = (dv / max(r, 0.001)) * m * 0.45;
	return vec3(m, dn.x, dn.y);
}

void fragment() {
	float rain = clamp(rain_intensity, 0.0, 1.0);

	vec2 uv = vec2(UV.x * 2.2, UV.y) * streak_scale;
	vec4 layer1 = sliding_rain_layer(uv, TIME * 0.92);
	vec4 layer2 = sliding_rain_layer(uv * 1.62 + vec2(3.7, 1.9), TIME * 0.64);
	vec3 micro = static_micro_drops(uv + vec2(1.3, 7.1), TIME);

	float drops = clamp(layer1.x + layer2.x * 0.78 + micro.x * 0.42, 0.0, 1.0) * rain;
	float trails = clamp(layer1.y + layer2.y * 0.68, 0.0, 1.0) * rain;
	vec2 drop_grad = (layer1.zw + layer2.zw * 0.72 + micro.yz * 0.45) * rain;

	// Physical Schlick Fresnel so clear glass stays transparent head-on and catches sky sheen at grazing angles
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.0);

	// Soft cool condensation mist around the window frame edges when raining (wiped clear by sliding trails!)
	vec2 edge_d = abs(UV - vec2(0.5)) * 2.0;
	float wipe_clear = clamp(1.0 - (drops + trails) * 0.85, 0.15, 1.0);
	float edge_mist = smoothstep(0.58, 1.0, max(edge_d.x, edge_d.y)) * 0.18 * rain * wipe_clear;

	// Rim highlight on the curved lower edge of each droplet
	float rim_spec = clamp(length(drop_grad) * 1.45, 0.0, 1.0) * (0.45 + 0.55 * smoothstep(-0.2, 0.6, drop_grad.y));

#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// Real optical lens refraction through raindrops & wet trails on Forward+ desktop!
	vec2 refr_offset = drop_grad * 0.028;
	vec2 refr_uv = clamp(SCREEN_UV + refr_offset, vec2(0.002), vec2(0.998));
	// Subtle frosted blur on condensed window edges
	// Explicit LOD 0: the screen copy is refreshed every frame at varying 3D
	// resolution; implicit mip selection can dump whole quads into a coarse
	// mip and produce visible mosaic blocks across bright skies.
	vec3 behind = textureLod(screen_texture, refr_uv, 0.0).rgb;
	if (edge_mist > 0.01) {
		vec3 blur_a = textureLod(screen_texture, clamp(SCREEN_UV + vec2(0.004, 0.003), vec2(0.002), vec2(0.998)), 0.0).rgb;
		vec3 blur_b = textureLod(screen_texture, clamp(SCREEN_UV - vec2(0.004, 0.003), vec2(0.002), vec2(0.998)), 0.0).rgb;
		behind = mix(behind, (behind + blur_a + blur_b) * 0.333, edge_mist * 2.4);
	}
	vec3 glass_refl = mix(glass_tint.rgb * 0.65, vec3(0.86, 0.94, 1.0), fresnel * 0.85);
	vec3 drop_col = behind * 1.03 + vec3(0.92, 0.97, 1.0) * rim_spec * 0.22;
	float wet_mask = clamp(drops * 0.68 + trails * 0.42, 0.0, 1.0);
	ALBEDO = mix(mix(behind, glass_refl, clamp(fresnel * 0.20 + edge_mist * 0.65, 0.0, 0.42)), drop_col, wet_mask);
	ALPHA = clamp(glass_tint.a + fresnel * 0.16 + edge_mist * 0.85 + wet_mask * 0.62, 0.03, 0.78);
#else
	vec3 base_col = mix(glass_tint.rgb * 0.65, vec3(0.88, 0.95, 1.0), fresnel * 0.85);
	vec3 drop_highlight = vec3(0.96, 0.99, 1.0);
	ALBEDO = mix(base_col, drop_highlight, clamp(drops * 0.82 + trails * 0.32 + edge_mist, 0.0, 1.0));
	ALPHA = clamp(glass_tint.a + fresnel * 0.20 + edge_mist + trails * 0.15 + drops * 0.38, 0.04, 0.72);
#endif

	// The pane is manually composited through the screen texture. Disable the
	// engine PBR reflection here: the low-resolution environment radiance map
	// otherwise shows as large square tiles across bright skies beyond the glass.
	// Glass sheen / Fresnel are already baked into ALBEDO above.
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = vec3(0.76, 0.88, 0.98) * (rim_spec * 0.24 + fresnel * 0.03);
}
