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
uniform vec3 u_sun_dir = vec3(0.55, 0.45, 0.45);
// Sampled raw (not sRGB-decoded): RGB is a linear wall reflectance pattern
// around WALL_REF and alpha is the glass mask.
uniform sampler2D u_facade_albedo : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_facade_emission : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_facade_emission_sparse : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

const vec2 TILE_CELLS = vec2(30.0, 32.0);
const float WALL_REF = 0.74;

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
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_wpos);
	float ndv = clamp(abs(dot(wn, view_dir)), 0.0, 1.0);

	float wall_u = abs(wn.x) > abs(wn.z) ? v_wpos.z : v_wpos.x;
	float floor_h = mix(3.0, 4.1, fract(seed * 7.13));
	float col_w = mix(1.9, 3.3, fract(seed * 3.71));
	vec2 tile_off = vec2(floor(fract(seed * 53.1) * TILE_CELLS.x), floor(fract(seed * 29.7) * TILE_CELLS.y)) / TILE_CELLS;
	vec2 uv = vec2(wall_u / (col_w * TILE_CELLS.x), -v_wpos.y / (floor_h * TILE_CELLS.y)) + tile_off;

	vec4 tex = texture(u_facade_albedo, uv);
	float glass = tex.a;
	float wall_mod = clamp(dot(tex.rgb, vec3(0.3333)) / WALL_REF, 0.40, 1.30);
	vec2 cell_id = floor(uv * TILE_CELLS);
	float pane_roll = fract(sin(dot(cell_id, vec2(12.9898, 78.233))) * 43758.5453);
	// Some towers sleep at night: pick the sparse-window atlas for roughly a
	// third of the skyline so silhouettes alternate between dark and lively.
	float occupancy = fract(seed * 19.37);
	vec3 emis_main = texture(u_facade_emission, uv).rgb;
	vec3 emis_sparse = texture(u_facade_emission_sparse, uv).rgb;
	vec3 emis = occupancy < 0.36 ? emis_sparse : emis_main;

	float y_rel = max(v_wpos.y - u_shore_y, 0.0);

	// Daytime: classify the tower from its tint. Cool blue / teal / slate
	// towers read as modern glass curtain walls, warm tints as limestone,
	// brick, brownstone and concrete masonry.
	float coolness = (base.b - base.r) / max(max(base.r, base.g), max(base.b, 0.08));
	float glass_tower = smoothstep(0.02, 0.16, coolness + (fract(seed * 23.9) - 0.5) * 0.14);
	// Lift masonry saturation slightly so warm stone and brick keep their hue
	// through the light tint and atmospheric haze.
	vec3 base_luma = vec3(dot(base, vec3(0.299, 0.587, 0.114)));
	vec3 masonry_base = mix(base_luma, base, 1.34);
	vec3 tower_base = mix(masonry_base, base, glass_tower);
	vec3 sun_dir = normalize(u_sun_dir);
	float ndl = max(dot(wn, sun_dir), 0.0);
	float sun_side = pow(ndl, 0.80);
	// The harbour sun sits beyond the skyline, so the facades facing the
	// player are mostly in shade: keep a generous neutral fill there so warm
	// stone and brick still read in their own hue instead of going blue-grey.
	float lit_f = mix(0.62, 1.08, mix(sun_side, 0.32, rain * 0.80));
	vec3 light_tint = mix(vec3(0.96, 0.94, 0.92), vec3(1.10, 1.01, 0.88), sun_side);
	light_tint = mix(light_tint, vec3(1.18, 0.82, 0.58), dusk * 0.38 * sun_side);
	float height_lift = mix(0.86, 1.05, clamp(y_rel / 180.0, 0.0, 1.0));
	float street_ao = mix(0.78, 1.0, smoothstep(0.0, 28.0, y_rel));
	float wet_dark = mix(1.0, 0.80, rain * 0.65);

	float spandrel_gain = mix(1.0, 0.42, glass_tower);
	vec3 wall_day = tower_base * wall_mod * spandrel_gain * light_tint * lit_f * 0.74 * height_lift * street_ao * wet_dark;

	// Sky reflection for daytime glass. Keep it below the brightness of the
	// real sky (which is bloom-lit on top) so glazing reads as deep blue glass
	// rather than glowing pastel sheets.
	vec3 refl_dir = reflect(-view_dir, wn);
	float refl_up = clamp(refl_dir.y, -1.0, 1.0);
	vec3 sky_hor = mix(vec3(0.085, 0.165, 0.34), vec3(0.72, 0.50, 0.36), dusk * 0.50);
	vec3 sky_zen = mix(vec3(0.022, 0.060, 0.17), vec3(0.17, 0.20, 0.42), dusk * 0.45);
	vec3 sky_refl = mix(sky_hor, sky_zen, pow(clamp(refl_up, 0.0, 1.0), 0.55));
	sky_refl = mix(sky_refl, vec3(0.06, 0.075, 0.10), smoothstep(0.0, 0.4, -refl_up) * 0.78);
	float sun_glint = pow(max(dot(refl_dir, sun_dir), 0.0), 10.0);
	sky_refl += light_tint * sun_glint * 0.22;
	float fresnel = 0.06 + 0.94 * pow(1.0 - ndv, 3.0);

	// Masonry windows: deep recessed panes with a restrained sky sheen so the
	// warm stone and dark glazing read as clear contrast.
	vec3 interior_dark = vec3(0.010, 0.016, 0.026) + base * 0.028;
	// Keep the head-on pane reflection low so the sky sheen does not wash
	// pale stone tints into flat blue-grey slabs at distance; grazing panes
	// still pick up the sky through the Fresnel term.
	float refl_m = clamp(0.045 + 0.28 * fresnel + glassiness * 0.06 + pane_roll * 0.05 + sun_glint * 0.34, 0.0, 0.55);
	refl_m *= mix(0.70, 1.06, lit_f);
	refl_m = mix(refl_m, min(refl_m + 0.20, 0.78), rain * 0.5);
	vec3 glass_masonry = mix(interior_dark, sky_refl * 0.70, refl_m);
	float blind = step(0.86, pane_roll) * 0.38;
	glass_masonry = mix(glass_masonry, vec3(0.17, 0.155, 0.13) * mix(0.55, 1.0, lit_f), blind);

	// Curtain-wall glass: deep tinted glazing with a saturated blue / teal
	// sky reflection and slight per-pane variation.
	// The interior term stays a dark, cool void for every tint: multiplying it
	// by a pale wall colour turned warm-tinted curtain walls into bright grey
	// pastel sheets at distance, because mipmaps blend them into flat slabs.
	vec3 interior_glass = vec3(0.010, 0.018, 0.032) + base * 0.022;
	float refl_g = clamp(0.07 + 0.34 * fresnel + glassiness * 0.08, 0.0, 0.58);
	refl_g *= mix(0.74, 1.08, lit_f);
	// Tint the reflected sky with the glazing colour (transmittance), never
	// brighter than unity, so warm-tinted towers cannot mirror pastel skies.
	vec3 tint_mul = mix(vec3(1.0), clamp(base * 1.15, 0.0, 1.0) + vec3(0.05), 0.55);
	vec3 glass_curtain = mix(interior_glass, sky_refl * tint_mul * 0.78, refl_g);
	glass_curtain *= mix(0.82, 1.12, glassiness * 0.35 + pane_roll * 0.65);
	// Curtain-wall bays are nearly all glazing, so once mipmaps average out the
	// thin atlas frames the face flattens into a plain blue slab. Draw the storey
	// grid (mullions + spandrel band) analytically; the coverage fades to its
	// true average when a bay shrinks below a pixel, so distant towers stay smooth.
	vec2 bay = fract(uv * TILE_CELLS);
	vec2 bay_w = fwidth(uv * TILE_CELLS);
	float mull_d = min(bay.x, 1.0 - bay.x);
	float mull_aa = clamp((0.055 - mull_d) / max(bay_w.x, 1e-4) + 0.5, 0.0, 1.0);
	float mull_cov = mix(mull_aa, 0.11, smoothstep(0.35, 1.1, bay_w.x));
	float spand_d = 1.0 - bay.y;
	float spand_aa = clamp((0.20 - spand_d) / max(bay_w.y, 1e-4) + 0.5, 0.0, 1.0);
	float spand_cov = mix(spand_aa, 0.20, smoothstep(0.35, 1.1, bay_w.y));
	float bay_grid = clamp(mull_cov + spand_cov, 0.0, 1.0);
	vec3 mullion_col = vec3(0.016, 0.020, 0.028) + base * 0.05;
	// Light touch on masonry glazing: punched windows sit clear of the grid,
	// while curtain-style glass strips in the atlas pick up floor bands.
	glass_masonry = mix(glass_masonry, mullion_col, bay_grid * 0.45);
	glass_curtain = mix(glass_curtain, mullion_col, bay_grid * 0.86);

	vec3 glass_day = mix(glass_masonry, glass_curtain, glass_tower);
	// Cool skylight in the shade, with less direct contrast under rain clouds.
	vec3 shade = mix(vec3(0.84, 0.93, 1.08), vec3(1.0), sun_side);
	vec3 facade_day = mix(wall_day * shade, glass_day, glass);
	vec3 roof_day = (base * 0.50 + vec3(0.060, 0.062, 0.060)) * mix(0.72, 1.05, sun_side);

	// Nighttime: opaque dark masonry / glass silhouettes, a faint warm wash
	// from street lamps near the base, and selective bright warm windows.
	float street = exp(-y_rel * 0.020);
	float face = mix(0.72, 1.10, ndv);
	vec3 wall_night = (base * wall_mod * (0.042 + 0.028 * street)) * face + vec3(0.013, 0.013, 0.017);
	wall_night += vec3(0.42, 0.22, 0.09) * (street * 0.24);
	vec3 glass_unlit = (vec3(0.012, 0.018, 0.030) + base * 0.04) * face + vec3(0.045, 0.026, 0.012) * street;
	float emis_dim = mix(0.72, 1.12, fract(seed * 7.7));
	// Blue office districts break up the amber glow of residential blocks.
	float office = smoothstep(0.36, 0.84, fract(seed * 31.7)) * glass_tower;
	vec3 window_tint = mix(vec3(1.0), vec3(0.64, 0.93, 1.45), office);
	vec3 glass_lit = glass_unlit + emis * window_tint * u_emission_strength * emis_dim * (0.90 + 0.20 * street);
	vec3 facade_night = mix(wall_night, glass_lit, glass);

	vec3 day_col;
	vec3 night_col;
	if (is_roof) {
		day_col = roof_day;
		night_col = base * 0.09 + vec3(0.008, 0.010, 0.016);
	} else {
		day_col = facade_day;
		night_col = facade_night;
	}

	vec3 col = mix(day_col, night_col, night_on);
	col = mix(col, vec3(dot(col, vec3(0.299, 0.587, 0.114))), rain * 0.08);

	// Same atmospheric haze as the harbour water, matched to the sky horizon.
	vec3 haze_col = mix(vec3(0.24, 0.35, 0.55), vec3(0.020, 0.026, 0.046), nf);
	haze_col = mix(haze_col, vec3(0.56, 0.42, 0.38), dusk * 0.30);
	float haze = smoothstep(700.0, 1400.0, dist) * mix(0.09, 0.32, nf);
	haze = clamp(haze * (1.0 + rain * 0.30), 0.0, 0.70);
	col = mix(col, haze_col, haze);

	// Keep the batched towers in the opaque pass. Even ALPHA = 1.0
	// selects transparent rendering, where distant faces can cover near ones.
	ALBEDO = col;
}
