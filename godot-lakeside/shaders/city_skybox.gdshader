shader_type sky;

// Seamless photographic skyline dome for the high-rise hideaways.
// Design goals:
//  - 360° continuity: the source panorama spans ±90° around the hero window,
//    then reflects back to the centre so every wrap boundary is value-continuous.
//  - A real horizon: source pixels end exactly at the photographed shoreline;
//    everything below it is a procedural, rippling harbour reflection (never a
//    black/bottom crop of the source photo).
//  - Soft zenith extension instead of a hard photo edge when looking up through
//    skylights.
uniform sampler2D u_day_pano : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_night_pano : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float u_night_factor : hint_range(0.0, 1.0) = 0.85;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.25;
uniform float u_center_azimuth = 1.0471976;
uniform float u_yaw_offset = 0.0;
uniform float u_horizon_v_day = 0.833;
uniform float u_horizon_v_night = 0.777;
uniform float u_top_v_day = 0.44;
uniform float u_top_v_night = 0.46;
uniform float u_sky_span = 0.38;

const float HALF_PI = 1.57079632679;
const vec3 LUMA = vec3(0.299, 0.587, 0.114);
const vec3 ZENITH_DAY = vec3(0.150, 0.320, 0.590);
const vec3 ZENITH_NIGHT = vec3(0.007, 0.012, 0.030);

// One source width covers 180° centred on the hero window. Outside that range
// the photo folds back on itself: u is continuous in value at both ±90° and at
// the 360° wrap, so there is no tiled seam anywhere in the sky.
vec2 city_uv(float az, float v) {
	float d = az - (u_center_azimuth + u_yaw_offset);
	d = atan(sin(d), cos(d));
	float a = abs(d) / HALF_PI;
	float folded = a > 1.0 ? 2.0 - a : a;
	float u = 0.5 - sign(d) * 0.5 * folded;
	return vec2(clamp(u, 0.003, 0.997), clamp(v, 0.002, 0.998));
}

vec3 skyline_at(float az, float t, float night_f) {
	float vd = mix(u_horizon_v_day, u_top_v_day, clamp(t, 0.0, 1.0));
	float vn = mix(u_horizon_v_night, u_top_v_night, clamp(t, 0.0, 1.0));
	vec2 uvd = city_uv(az, vd);
	vec2 uvn = city_uv(az, vn);
	vec3 day_col = texture(u_day_pano, uvd).rgb;
	vec3 night_col = texture(u_night_pano, uvn).rgb;

	float night_luma = dot(night_col, LUMA);
	float win_glow = smoothstep(0.20, 0.70, night_luma);
	float sparkle = 0.95 + 0.05 * sin(TIME * 1.8 + floor(uvn.x * 240.0) * 13.7 + floor(uvn.y * 120.0) * 7.3);
	vec3 night_hdr = night_col * (1.10 + win_glow * 1.30 * sparkle);

	float dusk = sin(clamp(night_f, 0.0, 1.0) * 3.14159);
	vec3 day_graded = day_col * mix(vec3(1.05, 1.05, 1.08), vec3(1.18, 0.93, 0.80), dusk * 0.55);

	return mix(day_graded, night_hdr, smoothstep(0.08, 0.92, night_f));
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float az = atan(dir.x, -dir.z);
	float elev = asin(clamp(dir.y, -1.0, 1.0));
	float nf = clamp(u_night_factor, 0.0, 1.0);
	float span = max(u_sky_span, 0.05);
	vec3 col;

	if (elev >= 0.0) {
		float t = clamp(elev / span, 0.0, 1.0);
		col = skyline_at(az, t, nf);

		// Above the photographic span, dissolve gently into a clean zenith.
		if (elev > span) {
			// Blend to the zenith over ~31° instead of across the whole sky
			// hemisphere, so the flat top row of the photo never occupies a
			// huge band when the dome is seen from ground level.
			float up_t = clamp((elev - span) / 0.55, 0.0, 1.0);
			vec3 zenith = mix(ZENITH_DAY, ZENITH_NIGHT, nf);
			col = mix(col, zenith, smoothstep(0.0, 0.88, up_t));
		}
	} else {
		// Below the photographed shoreline: physical, perspective-crushed water
		// reflecting the skyline. Sampling always stays above the source horizon.
		float depth = max(0.0, -elev);
		float t_refl = clamp(depth * 0.95 / span, 0.0, 0.93);

		float wave_v = sin(az * 61.0 + TIME * 0.72) * 0.0022
			+ sin(az * 27.0 - depth * 58.0 + TIME * 1.02) * 0.0032;
		wave_v *= 0.42 + depth * 1.45;
		float wave_az = sin(az * 43.0 + depth * 33.0 + TIME * 0.88) * 0.0045
			+ sin(az * 17.0 - TIME * 0.46) * 0.0035;

		vec3 refl = skyline_at(az + wave_az * (0.35 + depth), clamp(t_refl + wave_v, 0.0, 0.98), nf);
		vec3 water_day = vec3(0.030, 0.078, 0.108);
		vec3 water_night = vec3(0.006, 0.013, 0.027);
		vec3 water_base = mix(water_day, water_night, nf);

		// Grazing-angle Fresnel: bright city reflections at the shoreline, deep
		// blue-black water below, never an opaque mirror or a black rectangle.
		float fresnel = pow(1.0 - clamp(depth * 1.18, 0.0, 1.0), 1.55);
		float mirror_w = clamp(fresnel * 0.78 + 0.06, 0.0, 0.88);
		vec3 refl_tint = mix(vec3(0.78, 0.86, 0.92), vec3(0.90, 0.86, 0.94), nf);
		col = mix(water_base, refl * refl_tint, mirror_w);

		// Sparse moving glints give the water scale and life without noise.
		float glint = pow(max(0.0, sin(az * 97.0 + depth * 92.0 + TIME * 1.25)
			* sin(az * 35.0 - depth * 27.0 - TIME * 0.62)), 7.0);
		glint *= exp(-depth * 1.15) * smoothstep(0.012, 0.09, depth);
		vec3 glint_tint = mix(vec3(0.74, 0.88, 0.96), vec3(1.0, 0.66, 0.36), nf);
		col += glint_tint * glint * (0.10 + 0.22 * nf);

		// Thin atmospheric mist glues water and city at the horizon line.
		float horizon_glue = exp(-depth * 28.0);
		col = mix(col, skyline_at(az, 0.0, nf), horizon_glue * 0.48);
	}

	vec3 rain_haze = mix(vec3(0.46, 0.54, 0.64), vec3(0.07, 0.10, 0.18), nf);
	col = mix(col, rain_haze, clamp(u_rain_intensity, 0.0, 1.0) * 0.20);

	COLOR = col;
}
