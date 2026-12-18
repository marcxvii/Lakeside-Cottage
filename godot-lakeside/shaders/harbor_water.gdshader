shader_type spatial;

// Planar-reflection harbour water for the 3D city vista.
// The reflection texture is rendered every frame by a mirrored camera (see
// harbor_vista.gd). The surface itself is an opaque unshaded compositor:
// Fresnel-weighted mirror + deep water + broken wave glints + horizon haze.
render_mode unshaded, blend_mix, depth_draw_opaque, cull_back, shadows_disabled;

uniform sampler2D u_reflection_tex : source_color, filter_linear, repeat_disable;
uniform float u_night_factor : hint_range(0.0, 1.0) = 0.75;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.35;
uniform float u_reflection_strength : hint_range(0.0, 1.5) = 1.08;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec2 wave_slope(vec2 p, float t, float rain) {
	// Multi-scale analytic slopes. Units are approximately metres, so the
	// same pattern has natural perspective when viewed along the plane.
	vec2 s = vec2(0.0);
	s += vec2(0.78, 0.48) * sin(dot(p, vec2(0.150, 0.086)) + t * 0.62);
	s += vec2(-0.42, 0.86) * sin(dot(p, vec2(-0.125, 0.248)) - t * 0.88) * 0.62;
	s += vec2(0.70, -0.55) * sin(dot(p, vec2(0.43, -0.35)) + t * 1.26) * 0.32;
	s += vec2(-0.45, -0.64) * sin(dot(p, vec2(-0.89, -1.17)) - t * 1.85) * 0.18;
	// A moving low-frequency noise layer breaks the regularity of pure sines.
	float n0 = vnoise(p * 0.19 + vec2(t * 0.11, -t * 0.05));
	float nx = vnoise(p * 0.19 + vec2(0.35, 0.0) + vec2(t * 0.11, -t * 0.05));
	float nz = vnoise(p * 0.19 + vec2(0.0, 0.35) + vec2(t * 0.11, -t * 0.05));
	s += vec2(nx - n0, nz - n0) * vec2(5.2, 4.6);
	s *= 1.0 + rain * 0.34;
	return s;
}

void fragment() {
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = world_pos.xz;
	float t = TIME;
	float nf = clamp(u_night_factor, 0.0, 1.0);
	float rain = clamp(u_rain_intensity, 0.0, 1.0);
	float dist = length(world_pos - CAMERA_POSITION_WORLD);

	// At quay height one pixel can span several metres of distant water.
	// Filter unresolved ripples before they scatter bright window reflections.
	float footprint = length(fwidth(p));
	float resolved = 1.0 - smoothstep(0.45, 4.5, footprint);
	vec2 slope = wave_slope(p, t, rain) * mix(0.08, 1.0, resolved);
	// Extra fine ripples, only useful in the nearer half of the lake.
	float fine_fade = (1.0 - smoothstep(60.0, 260.0, dist)) * (1.0 - smoothstep(0.12, 0.65, footprint));
	vec2 fine_slope = vec2(
		sin(p.x * 3.1 + p.y * 1.6 + t * 2.6) * sin(p.y * 2.4 - p.x * 0.8 - t * 1.1),
		cos(p.y * 2.7 + p.x * 0.9 - t * 2.0) * sin(p.x * 1.9 - p.y * 0.7 + t * 1.6)
	);
	slope += fine_slope * 0.085 * fine_fade;

	// Distortion shrinks with distance in screen space, like real ripples do
	// when a 40 cm wavelet is only a couple of pixels across.
	float amp = mix(0.020, 0.0055, smoothstep(16.0, 300.0, dist));
	amp *= 0.74 + rain * 0.46;
	vec2 off = vec2(slope.x * 0.62, slope.y) * amp;

	// Five-tap reflection sampling smears light vertically into smooth columns
	// and hides the half-resolution reflection buffer, instead of reading as a
	// noisy flipped photograph at night.
	float far_smear = smoothstep(120.0, 520.0, dist) * 0.0045;
	float night_on = smoothstep(0.12, 0.80, nf);
	vec2 uv0 = clamp(SCREEN_UV + off, vec2(0.002), vec2(0.998));
	vec3 refl = texture(u_reflection_tex, uv0).rgb * 0.34;
	refl += texture(u_reflection_tex, clamp(SCREEN_UV + off * 0.55 + vec2(0.0012, -0.0022 - far_smear), vec2(0.002), vec2(0.998))).rgb * 0.22;
	refl += texture(u_reflection_tex, clamp(SCREEN_UV + off * 1.35 + vec2(-0.0016, 0.0026 + far_smear), vec2(0.002), vec2(0.998))).rgb * 0.18;
	refl += texture(u_reflection_tex, clamp(SCREEN_UV + off * 0.80 + vec2(0.0, -0.0055), vec2(0.002), vec2(0.998))).rgb * 0.14;
	refl += texture(u_reflection_tex, clamp(SCREEN_UV + off * 1.15 + vec2(0.0, 0.0065), vec2(0.002), vec2(0.998))).rgb * 0.12;

	// Night light pillars: bright emitters near the shoreline reflections
	// (skyline windows, boat festoons, neon rims) are pulled down toward the
	// viewer along broken vertical columns, like real rippled harbour water.
	vec3 pillar_store = vec3(0.0);
	if (night_on > 0.01) {
		vec3 pillar_col = vec3(0.0);
		float pillar_w = 0.0;
		float sway = slope.x * 0.0026 * night_on;
		float step_y = 0.0042 * (1.0 + far_smear * 160.0);
		for (int i = 1; i <= 7; i++) {
			float fi = float(i);
			vec2 uvp = clamp(SCREEN_UV + vec2(off.x * (0.9 + fi * 0.10) + sway * fi, -off.y * 0.55 - step_y * fi), vec2(0.002), vec2(0.998));
			vec3 s = texture(u_reflection_tex, uvp).rgb;
			float lum = dot(s, vec3(0.30, 0.56, 0.14));
			float bright = smoothstep(0.30, 0.95, lum);
			float w = 1.0 - fi / 8.6;
			pillar_col += s * bright * w;
			pillar_w += w;
		}
		pillar_col /= max(pillar_w, 0.001);
		float column = 0.45 + 0.55 * sin(p.x * 0.62 + p.x * 0.14 * sin(p.y * 0.11 + t * 0.35) + slope.y * 1.6 + t * 0.45);
		float gate = mix(0.65, smoothstep(-0.15, 0.55, column), resolved);
		pillar_store = pillar_col * night_on * gate * (1.0 - 0.25 * rain);
	}

	// Physically motivated Fresnel: mirror-like near the horizon, transparent
	// and deep when looking down at nearby water. At night the curve is relaxed
	// so the skyline, boats and light pillars read clearly from the high-rise.
	vec3 view_vec = normalize(CAMERA_POSITION_WORLD - world_pos);
	float grazing = 1.0 - clamp(view_vec.y, 0.0, 1.0);
	float fresnel = 0.035 + 0.965 * pow(grazing, mix(4.2, 2.75, night_on));

	vec3 deep_day = vec3(0.012, 0.040, 0.056);
	vec3 deep_night = vec3(0.0035, 0.0080, 0.0180);
	vec3 deep_col = mix(deep_day, deep_night, nf) * (1.0 - rain * 0.15);

	// Slight ripple shading: crests catch more sky light.
	float ripple_shade = 0.92 + 0.08 * clamp(slope.x * 0.45 + slope.y * 0.55, -1.0, 1.0);
	vec3 refl_col = refl * mix(vec3(0.92, 0.94, 0.96), vec3(0.92, 0.97, 1.12), nf) * ripple_shade;
	refl_col *= mix(1.0, 1.24, night_on);
	refl_col += pillar_store * 1.05 * ripple_shade;

	float mirror_mix = clamp(fresnel * u_reflection_strength + 0.028 + night_on * 0.20, 0.0, 0.975);
	vec3 col = mix(deep_col, refl_col, mirror_mix);
	// The light pillars should survive even where the surface is a little steeper.
	col += pillar_store * 0.30 * night_on;

	// Broken glints: small moving crest highlights, not random noise sparkle.
	float crest = pow(max(0.0, fine_slope.x * 0.55 + fine_slope.y * 0.65), 5.0);
	crest *= smoothstep(0.50, 0.85, vnoise(p * 0.36 + vec2(t * 0.20, t * 0.09)));
	crest *= exp(-dist * 0.0024) * fine_fade * (0.30 + 0.55 * nf) * (0.55 + rain * 0.35);
	vec3 glint_col = mix(vec3(0.70, 0.84, 0.94), vec3(1.0, 0.79, 0.58), nf * 0.60);
	col += glint_col * crest * 0.30;

	// Rain rings: tiny expanding discs whose persistence is richer in heavier rain.
	if (rain > 0.05) {
		vec2 rp = p * 0.70;
		vec2 rid = floor(rp);
		vec2 rf = fract(rp) - 0.5;
		float rnd = hash21(rid);
		float ph = fract(t * (0.22 + rnd * 0.22) + rnd * 9.7);
		float rr = length(rf - (vec2(hash21(rid + 3.1), hash21(rid + 7.3)) - 0.5) * 0.30);
		float ring = (1.0 - smoothstep(0.0, 0.030, abs(rr - ph * 0.35))) * (1.0 - ph) * step(0.62, rnd);
		ring *= exp(-dist * 0.016) * (1.0 - smoothstep(18.0, 90.0, dist));
		col += vec3(0.62, 0.75, 0.84) * ring * rain * 0.10;
	}

	// Slowly fade the far water into the mist line so the plane dissolves into
	// the skyline/horizon instead of ending in a visible hard edge.
	vec3 haze_col = mix(vec3(0.42, 0.54, 0.65), vec3(0.020, 0.026, 0.046), nf);
	col = mix(col, haze_col, smoothstep(420.0, 1250.0, dist) * 0.36);

	ALBEDO = col;
}
