shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;

// Procedural high-rise facade for the 3D harbour city. Each vertex colour
// carries the building's facade tint (rgb) and a per-building random seed (a),
// while the window grid itself is measured in world metres so towers of any
// size get consistent storey heights. Daytime facades react to a fixed sun
// direction with glassy sky reflections; at night a hash-selected share of
// windows lights up warm / amber / cool with subtle flicker. Cells smaller
// than a pixel are filtered to their average so distant towers glow softly
// instead of shimmering, and the far city fades into the same haze colour as
// the harbour water.

uniform float u_night_factor : hint_range(0.0, 1.0) = 0.75;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.35;

varying vec3 v_wpos;
varying vec3 v_wn;
varying vec4 v_col;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_col = COLOR;
}

void fragment() {
	float nf = clamp(u_night_factor, 0.0, 1.0);
	float rain = clamp(u_rain_intensity, 0.0, 1.0);
	float night_on = smoothstep(0.08, 0.92, nf);
	float dusk = sin(nf * 3.14159);

	vec3 wn = normalize(v_wn);
	vec3 base = v_col.rgb;
	float seed = v_col.a;
	float glassiness = fract(seed * 5.73);
	bool is_roof = wn.y > 0.55;

	float dist = length(v_wpos - CAMERA_POSITION_WORLD);

	vec3 day_col;
	vec3 night_col;

	// Compute the facade grid unconditionally so fwidth() never sits inside a
	// branch (roof vs wall); this also keeps edge derivatives well defined.
	float wall_u = abs(wn.x) > abs(wn.z) ? v_wpos.z : v_wpos.x;
	float floor_h = mix(3.0, 4.1, fract(seed * 7.13));
	float col_w = mix(1.7, 3.3, fract(seed * 3.71));
	vec2 grid = vec2(wall_u / col_w + seed * 137.0, v_wpos.y / floor_h + seed * 53.0);
	vec2 gid = floor(grid);
	vec2 gf = fract(grid);

	float margin_x = mix(0.24, 0.08, glassiness);
	float margin_y = mix(0.30, 0.14, glassiness);
	float win = step(margin_x, gf.x) * step(gf.x, 1.0 - margin_x)
		* step(margin_y, gf.y) * step(gf.y, 1.0 - margin_y);

	// Filter the grid to its average when cells shrink below a pixel.
	vec2 fw = fwidth(grid);
	float lod = smoothstep(0.30, 0.85, max(fw.x, fw.y));
	float win_avg = (1.0 - 2.0 * margin_x) * (1.0 - 2.0 * margin_y);
	win = mix(win, win_avg, lod);

	float h_cell = hash21(gid + seed * 91.0);
	float h_style = hash21(gid * 1.7 + seed * 17.0);
	// Windows light up in clusters (whole office floors / apartments) rather
	// than independently, so towers read as inhabited buildings instead of
	// salt-and-pepper static.
	vec2 cid = vec2(floor(gid.x / 3.0), floor(gid.y / 2.0));
	float cluster = hash21(cid + seed * 43.0);
	float lit_roll = mix(h_cell, cluster, 0.72);
	float density = mix(0.10, 0.30, fract(seed * 17.3)) * mix(1.0, 1.25, glassiness);
	density = clamp(density + rain * 0.03, 0.03, 0.42);
	float lamp_on = step(1.0 - density, lit_roll);

	// Mostly warm tungsten / sodium tones with a few soft whites and cool
	// office fluorescents. Kept below the glow threshold so ACES preserves
	// the warm hue instead of burning every window to white.
	vec3 warm = vec3(1.0, 0.64, 0.30);
	vec3 soft = vec3(1.0, 0.84, 0.62);
	vec3 cool = vec3(0.66, 0.80, 1.0);
	vec3 lamp = h_style < 0.56 ? warm : (h_style < 0.84 ? soft : cool);
	float gain = mix(0.55, 1.05, hash21(gid + 3.1));
	float curtain = hash21(gid + 7.7);
	gain *= mix(0.35, 1.0, smoothstep(0.15, 0.45, curtain));
	gain *= mix(1.0, 0.78, lod);
	float flicker = 0.96 + 0.04 * sin(TIME * (0.6 + h_cell * 1.8) + h_cell * 40.0);
	vec3 lit = lamp * gain * flicker * 1.15;

	// Daytime: sunlit wall + sky-reflecting glass.
	vec3 sun_dir = normalize(vec3(0.55, 0.45, 0.45));
	float ndl = max(dot(wn, sun_dir), 0.0);
	float day_light = 0.56 + 0.44 * ndl;
	vec3 day_tint = mix(vec3(1.0), vec3(1.08, 0.94, 0.84), dusk * 0.55);
	vec3 wall_day = base * day_light * day_tint;
	vec3 sky_refl = mix(vec3(0.34, 0.47, 0.62), vec3(0.62, 0.74, 0.88),
		clamp(0.5 + gf.y * 0.5 + wn.y * 0.4, 0.0, 1.0));
	sky_refl = mix(sky_refl, vec3(0.86, 0.60, 0.44), dusk * 0.45);
	vec3 glass_day = mix(vec3(0.045, 0.065, 0.085), sky_refl, 0.42 + 0.35 * ndl + glassiness * 0.2);
	vec3 facade_day = mix(wall_day, glass_day, win);

	// Nighttime: readable mid-dark masonry silhouette + scattered lit windows.
	vec3 wall_night = base * 0.085 + vec3(0.012, 0.016, 0.030);
	vec3 glass_night = vec3(0.014, 0.020, 0.038);
	vec3 glass_lit = glass_night + lit * lamp_on * win;
	vec3 facade_night = mix(wall_night, glass_lit, win);

	if (is_roof) {
		day_col = base * 0.42 + vec3(0.035, 0.04, 0.045);
		night_col = base * 0.035 + vec3(0.010, 0.013, 0.024);
	} else {
		day_col = facade_day;
		night_col = facade_night;
	}

	vec3 col = mix(day_col, night_col, night_on);
	col = mix(col, vec3(dot(col, vec3(0.299, 0.587, 0.114))), rain * 0.12);

	// Same atmospheric haze as the harbour water, matched to the sky horizon.
	vec3 haze_col = mix(vec3(0.45, 0.58, 0.70), vec3(0.030, 0.038, 0.065), nf);
	haze_col = mix(haze_col, vec3(0.56, 0.42, 0.38), dusk * 0.30);
	float haze = smoothstep(480.0, 1320.0, dist) * mix(0.34, 0.52, nf);
	haze = clamp(haze * (1.0 + rain * 0.35), 0.0, 0.82);
	col = mix(col, haze_col, haze);

	ALBEDO = col;
	ALPHA = 1.0;
}
