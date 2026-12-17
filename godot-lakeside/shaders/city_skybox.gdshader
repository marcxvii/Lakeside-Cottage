shader_type sky;

// True Infinite-Distance 4K Real-Photography Metropolis Skybox Shader
// - ZERO cylinder curvature, ZERO bottom disc, ZERO empty ground void!
// - Razor-straight eye-level horizon with towering close-up Manhattan Day & SF Bay Bridge Night 4K skylines.
// - Real-time rippling ocean/harbor water below the shoreline reflecting every skyscraper & bridge light!

uniform sampler2D u_day_pano : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D u_night_pano : source_color, filter_linear_mipmap, repeat_enable;
uniform float u_night_factor : hint_range(0.0, 1.0) = 0.85;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.25;
uniform float u_repeat_x = 2.0;
uniform float u_yaw_offset = 0.08;

vec3 sample_city(vec2 uv, float night_f) {
	vec3 day_col = texture(u_day_pano, uv).rgb;
	vec3 night_col = texture(u_night_pano, uv).rgb;

	// Vivid HDR bloom on real illuminated skyscraper windows & Bay Bridge lights at night
	float night_luma = dot(night_col, vec3(0.299, 0.587, 0.114));
	float win_glow = smoothstep(0.22, 0.76, night_luma);
	float sparkle = 0.95 + 0.05 * sin(TIME * 2.0 + floor(uv.x * 260.0) * 13.7 + floor(uv.y * 120.0) * 7.3);
	vec3 night_hdr = night_col * (1.12 + win_glow * 1.45 * sparkle);

	// Crisp sunlit day grading with warm golden-hour tint near dusk
	float dusk = sin(clamp(night_f, 0.0, 1.0) * 3.14159);
	vec3 day_graded = day_col * mix(vec3(1.05, 1.05, 1.08), vec3(1.18, 0.92, 0.78), dusk * 0.55);

	return mix(day_graded, night_hdr, smoothstep(0.08, 0.92, night_f));
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float az = atan(dir.x, -dir.z); // 0 = looking straight North (-Z)
	float elev = asin(clamp(dir.y, -1.0, 1.0));

	// Seamless mirrored horizontal tiling around 360 degrees
	float raw_u = (az / 6.2831853 + 0.5) * u_repeat_x + u_yaw_offset;
	float tile_idx = floor(raw_u);
	float local_u = fract(raw_u);
	float u = mod(tile_idx, 2.0) < 0.5 ? local_u : (1.0 - local_u);

	// High-rise penthouse framing:
	// Shoreline sits at -11 deg below eye level; skyscrapers tower majestically up to +26 deg above eye level!
	float elev_shore = -0.19;
	float elev_top = 0.45;
	float shore_v = 0.77;

	vec3 col;
	if (elev >= elev_shore) {
		float t = clamp((elev - elev_shore) / (elev_top - elev_shore), 0.0, 1.0);
		float v = mix(shore_v, 0.02, t);
		col = sample_city(vec2(u, v), u_night_factor);

		// Smoothly extend overhead sky above +26 deg (for looking up through Attic Skylight!)
		if (elev > elev_top) {
			float up_t = clamp((elev - elev_top) / 0.65, 0.0, 1.0);
			vec3 zenith_day = vec3(0.24, 0.48, 0.82);
			vec3 zenith_night = vec3(0.03, 0.05, 0.11);
			vec3 zenith = mix(zenith_day, zenith_night, u_night_factor);
			col = mix(col, zenith, smoothstep(0.0, 1.0, up_t));
		}
	} else {
		// BELOW SHORELINE: Realistic shimmering harbor/river water reflecting the 4K skyscrapers & Bay Bridge!
		float d = elev_shore - elev;
		// Perspective-foreshortened ocean wave ripples
		float persp = 1.0 / (d + 0.08);
		float wave1 = sin(persp * 11.0 + TIME * 1.6 + u * 48.0);
		float wave2 = cos(persp * 19.0 - TIME * 2.1 - u * 72.0);
		float ripple_u = (wave1 * 0.6 + wave2 * 0.4) * 0.0045 * clamp(d * 4.0, 0.25, 1.4);
		float ripple_v = (wave1 - wave2) * 0.014 * clamp(d * 3.0, 0.2, 1.2);

		// Mirror the skyline photo vertically into the water
		float refl_v = clamp(shore_v - d * 1.05 + ripple_v, 0.08, shore_v - 0.005);
		float refl_u = clamp(u + ripple_u, 0.002, 0.998);
		vec3 refl_col = sample_city(vec2(refl_u, refl_v), u_night_factor);

		// Deep realistic harbor water base color
		vec3 water_day = vec3(0.11, 0.26, 0.42);
		vec3 water_night = vec3(0.02, 0.04, 0.08);
		vec3 water_base = mix(water_day, water_night, u_night_factor);

		// Grazing-angle Fresnel: strong crisp skyscraper reflections near horizon, deeper shimmering water below
		float fresnel = clamp(pow(1.0 - clamp(d * 1.15, 0.0, 1.0), 1.65), 0.22, 0.92);
		float glint = smoothstep(0.45, 0.95, wave1 * wave2) * (0.14 + 0.24 * u_night_factor);
		col = mix(water_base, refl_col * (0.72 + 0.35 * fresnel), fresnel) + refl_col * glint;

		// Subtle shoreline mist glow right where city meets water
		float shore_blend = smoothstep(0.045, 0.0, d);
		vec3 shore_col = sample_city(vec2(u, shore_v), u_night_factor);
		col = mix(col, shore_col, shore_blend * 0.65);
	}

	// Subtle rain atmospheric haze on the distant city
	vec3 rain_haze = mix(vec3(0.46, 0.54, 0.64), vec3(0.07, 0.10, 0.18), u_night_factor);
	col = mix(col, rain_haze, clamp(u_rain_intensity, 0.0, 1.0) * 0.24);

	COLOR = col;
}
