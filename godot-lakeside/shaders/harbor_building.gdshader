shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;

// Procedural high-rise facade for the 3D harbour city. Each vertex colour
// carries the building's facade tint (rgb) and a per-building random seed (a),
// while the window grid itself is measured in world metres so towers of any
// size get consistent storey heights. Facade detail comes from tileable
// textures generated at runtime (harbor_vista.gd): RGB albedo + alpha glass
// mask, plus a matching emission atlas of clustered lit windows. Both are
// sampled with mipmaps and anisotropic filtering, so distant towers filter
// smoothly to their average glow instead of flickering per pixel. Daytime
// facades react to a fixed sun direction with glassy sky reflections; at
// night walls pick up street-level bounce light and lit windows add warm /
// soft-white / cool office glow. The far city fades into the same haze
// colour as the harbour water.

uniform float u_night_factor : hint_range(0.0, 1.0) = 0.75;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.35;
uniform float u_shore_y = 0.38;
uniform float u_emission_strength : hint_range(0.0, 4.0) = 2.6;
uniform sampler2D u_facade_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_facade_emission : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_facade_emission_sparse : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

const vec2 TILE_CELLS = vec2(30.0, 32.0);

varying vec3 v_wpos;
varying vec3 v_wn;
varying vec4 v_col;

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

	float wall_u = abs(wn.x) > abs(wn.z) ? v_wpos.z : v_wpos.x;
	float floor_h = mix(3.0, 4.1, fract(seed * 7.13));
	float col_w = mix(1.9, 3.3, fract(seed * 3.71));
	vec2 tile_off = vec2(floor(fract(seed * 53.1) * TILE_CELLS.x), floor(fract(seed * 29.7) * TILE_CELLS.y)) / TILE_CELLS;
	vec2 uv = vec2(wall_u / (col_w * TILE_CELLS.x), -v_wpos.y / (floor_h * TILE_CELLS.y)) + tile_off;

	vec4 tex = texture(u_facade_albedo, uv);
	float glass = tex.a;
	// Some towers sleep at night: pick the sparse-window atlas for roughly a
	// third of the skyline so silhouettes alternate between dark and lively.
	float occupancy = fract(seed * 19.37);
	vec3 emis_main = texture(u_facade_emission, uv).rgb;
	vec3 emis_sparse = texture(u_facade_emission_sparse, uv).rgb;
	vec3 emis = occupancy < 0.36 ? emis_sparse : emis_main;

	// Daytime: sunlit wall + sky-reflecting glass.
	vec3 sun_dir = normalize(vec3(0.55, 0.45, 0.45));
	float ndl = max(dot(wn, sun_dir), 0.0);
	float day_light = 0.58 + 0.42 * ndl;
	vec3 day_tint = mix(vec3(1.0), vec3(1.08, 0.94, 0.84), dusk * 0.55);
	vec3 wall_day = base * tex.rgb * 1.12 * day_light * day_tint;
	vec3 sky_refl = mix(vec3(0.34, 0.47, 0.62), vec3(0.62, 0.74, 0.88),
		clamp(0.5 + 0.3 * fract(-v_wpos.y / floor_h) + wn.y * 0.35, 0.0, 1.0));
	sky_refl = mix(sky_refl, vec3(0.86, 0.60, 0.44), dusk * 0.45);
	vec3 glass_day = mix(vec3(0.045, 0.065, 0.085), sky_refl, clamp(0.42 + 0.35 * ndl + glassiness * 0.2, 0.0, 0.94));
	vec3 facade_day = mix(wall_day, glass_day, glass);

	// Nighttime: opaque dark masonry / glass silhouettes, a faint warm wash
	// from street lamps near the base, and selective bright warm windows.
	float y_rel = max(v_wpos.y - u_shore_y, 0.0);
	float street = exp(-y_rel * 0.020);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_wpos);
	float face = mix(0.72, 1.10, clamp(abs(dot(wn, view_dir)), 0.0, 1.0));
	vec3 wall_night = (base * tex.rgb * (0.18 + 0.12 * street)) * face + vec3(0.013, 0.013, 0.017);
	wall_night += vec3(0.42, 0.22, 0.09) * (street * 0.24);
	vec3 glass_unlit = (vec3(0.012, 0.018, 0.030) + base * 0.04) * face + vec3(0.045, 0.026, 0.012) * street;
	float emis_dim = mix(0.72, 1.12, fract(seed * 7.7));
	vec3 glass_lit = glass_unlit + emis * u_emission_strength * emis_dim * (0.90 + 0.20 * street);
	vec3 facade_night = mix(wall_night, glass_lit, glass);

	vec3 day_col;
	vec3 night_col;
	if (is_roof) {
		day_col = base * 0.46 + vec3(0.035, 0.04, 0.045);
		night_col = base * 0.09 + vec3(0.008, 0.010, 0.016);
	} else {
		day_col = facade_day;
		night_col = facade_night;
	}

	vec3 col = mix(day_col, night_col, night_on);
	col = mix(col, vec3(dot(col, vec3(0.299, 0.587, 0.114))), rain * 0.08);

	// Same atmospheric haze as the harbour water, matched to the sky horizon.
	vec3 haze_col = mix(vec3(0.45, 0.58, 0.70), vec3(0.020, 0.026, 0.046), nf);
	haze_col = mix(haze_col, vec3(0.56, 0.42, 0.38), dusk * 0.30);
	float haze = smoothstep(650.0, 1400.0, dist) * mix(0.24, 0.32, nf);
	haze = clamp(haze * (1.0 + rain * 0.30), 0.0, 0.70);
	col = mix(col, haze_col, haze);

	ALBEDO = col;
	ALPHA = 1.0;
}
