shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;

// Shared shader for animated harbour props: boats, bridge traffic, the Ferris
// wheel, marina and signature landmarks. Vertex colour RGB is the surface
// colour; alpha selects how emission behaves between day and night:
//   ~0.0  → sun/ambient shaded paint
//   ~0.8  → neon tube / lamp / lit panel: coloured paint by day, glow by night
//   ~1.0  → glazed window: dark reflective glass by day, warm interior by night
//   ~0.6  → navigation / aviation beacon: visible day and night
// UV.x carries the HDR energy and UV.y an optional twinkle phase (0 = steady).

uniform float u_night_factor : hint_range(0.0, 1.0) = 0.75;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.35;
uniform vec3 u_sun_dir = vec3(0.55, 0.45, 0.45);
uniform float u_emission_boost : hint_range(0.0, 2.0) = 1.0;

varying vec3 v_wpos;
varying vec3 v_wn;
varying vec4 v_col;
varying vec2 v_uv;

void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_col = COLOR;
	v_uv = UV;
}

void fragment() {
	float nf = clamp(u_night_factor, 0.0, 1.0);
	float night_on = smoothstep(0.14, 0.84, nf);
	float dusk = sin(nf * 3.14159);
	float rain = clamp(u_rain_intensity, 0.0, 1.0);
	vec3 wn = normalize(v_wn);
	vec3 sun_dir = normalize(u_sun_dir);
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_wpos);
	float ndl = max(dot(wn, sun_dir), 0.0);
	float up = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0);
	float ndv = clamp(abs(dot(wn, view_dir)), 0.0, 1.0);
	// Cool sky fill so shaded white hulls never go pitch black by day.
	float fill = 0.16 * (0.35 + 0.65 * up);
	vec3 light_tint = mix(vec3(0.90, 0.93, 1.0), vec3(1.10, 1.03, 0.92), ndl);
	vec3 col;

	if (v_col.a > 0.5) {
		float twinkle = 1.0;
		if (v_uv.y > 0.001) {
			twinkle = 0.80 + 0.20 * sin(TIME * 1.9 + v_uv.y * 31.4);
		}
		vec3 raw = v_col.rgb * v_uv.x * twinkle * u_emission_boost;
		if (v_col.a > 0.93) {
			// Glazed window: deep tinted glass reflecting sky by day, lit saloon
			// interior at night.
			float fres = pow(1.0 - ndv, 3.0);
			vec3 glass = vec3(0.030, 0.052, 0.082) + vec3(0.15, 0.25, 0.36) * (0.28 + 0.62 * fres) * (0.40 + 0.60 * ndl);
			glass = mix(glass, glass * vec3(1.10, 0.86, 0.68), dusk * 0.45);
			vec3 day_glass = mix(glass, v_col.rgb * 0.20 * (0.55 + 0.45 * ndl), 0.20);
			vec3 lit = raw + raw * 0.20 * dusk;
			col = mix(day_glass, lit, night_on);
		} else if (v_col.a > 0.65) {
			// Neon / lamp / lit panel: painted fixture by day, bright glow at night.
			vec3 day_paint = v_col.rgb * (0.34 + 0.66 * ndl + fill) * light_tint;
			day_paint = mix(day_paint, day_paint * vec3(1.14, 0.84, 0.66), dusk * 0.36);
			day_paint += v_col.rgb * (0.05 + 0.10 * dusk) * min(v_uv.x, 3.0);
			vec3 lit = raw * mix(0.34, 1.0, night_on) + raw * 0.20 * dusk;
			col = mix(day_paint, lit, night_on);
		} else {
			// Always-on navigation / aviation beacon: readable day and night.
			vec3 day_paint = v_col.rgb * (0.45 + 0.55 * ndl) * light_tint + raw * 0.55;
			vec3 lit = raw * mix(0.80, 1.0, night_on) + raw * 0.10 * dusk;
			col = mix(day_paint, lit, night_on);
		}
	} else {
		vec3 day = v_col.rgb * (0.34 + 0.80 * ndl + fill) * light_tint;
		day = mix(day, day * vec3(1.14, 0.84, 0.66), dusk * 0.36);
		// Glossy sheen: sky tint at grazing angles + sun glint on wet fiberglass.
		vec3 refl_dir = reflect(-view_dir, wn);
		float sky_sheen = clamp(refl_dir.y * 0.5 + 0.5, 0.0, 1.0);
		vec3 sky_day = mix(vec3(0.36, 0.52, 0.74), vec3(0.62, 0.48, 0.42), dusk * 0.55);
		float sheen = (0.035 + 0.24 * pow(1.0 - ndv, 3.0)) * (0.45 + 0.55 * sky_sheen);
		sheen *= 1.0 - night_on;
		day = mix(day, sky_day, sheen * (0.62 - 0.22 * rain));
		float sun_spec = pow(max(dot(wn, normalize(sun_dir + view_dir)), 0.0), 26.0);
		day += light_tint * sun_spec * 0.42 * (1.0 - night_on);
		// Night: faint moonlit tops and a warm bounce from the city below.
		vec3 night = v_col.rgb * (0.060 + 0.050 * up);
		night += vec3(0.10, 0.055, 0.028) * v_col.rgb * (1.0 - up) * 0.55;
		night += vec3(0.014, 0.019, 0.030) * up;
		night += vec3(0.016, 0.022, 0.036) * pow(1.0 - ndv, 3.0) * up;
		col = mix(day, night, night_on);
	}

	float dist = length(v_wpos - CAMERA_POSITION_WORLD);
	vec3 haze_col = mix(vec3(0.44, 0.58, 0.74), vec3(0.020, 0.026, 0.046), nf);
	haze_col = mix(haze_col, vec3(0.56, 0.42, 0.38), dusk * 0.30);
	float haze = smoothstep(650.0, 1400.0, dist) * mix(0.18, 0.32, nf);
	haze = clamp(haze * (1.0 + rain * 0.30), 0.0, 0.70);
	col = mix(col, haze_col, haze);

	ALBEDO = col;
}
