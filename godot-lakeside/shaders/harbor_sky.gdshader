shader_type sky;

// Shared sky above the street and the high-rise windows.
uniform float u_night_factor : hint_range(0.0, 1.0) = 0.75;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.25;
uniform float u_cloud_cover : hint_range(0.0, 1.0) = 0.58;
uniform vec3 u_celestial_dir = vec3(0.25, 0.45, 0.45);

float hash21(vec2 p) {
	// Integer lattice keys keep neighbouring cells identical along shared edges.
	uvec2 cell = uvec2(ivec2(p));
	uint h = cell.x * 1597334677u + cell.y * 3812015801u;
	h = (h ^ (h >> 16u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float(h ^ (h >> 16u)) * (1.0 / 4294967296.0);
}

float hash31(vec3 p) {
	p = fract(p * vec3(127.1, 311.7, 74.7));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float amp = 0.52;
	float sum = 0.0;
	for (int i = 0; i < 5; i++) {
		sum += amp * vnoise(p);
		// Rotate successive octaves so the cloud banks lose their grid axes.
		p = mat2(vec2(1.624, 1.218), vec2(-1.218, 1.624)) * p + vec2(17.3, 9.1);
		amp *= 0.5;
	}
	return sum;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float nf = clamp(u_night_factor, 0.0, 1.0);
	float rain = clamp(u_rain_intensity, 0.0, 1.0);
	float elev = dir.y;
	float up = clamp(elev, 0.0, 1.0);

	// Wide day-night palettes. Values are linear light (the editor's ACES
	// tonemapper handles the final display curve, as with the photo sky).
	vec3 day_hor = vec3(0.49, 0.63, 0.78);
	vec3 day_mid = vec3(0.24, 0.43, 0.69);
	vec3 day_zen = vec3(0.065, 0.165, 0.390);
	vec3 night_hor = vec3(0.040, 0.048, 0.082);
	vec3 night_mid = vec3(0.018, 0.027, 0.056);
	vec3 night_zen = vec3(0.0045, 0.008, 0.022);

	vec3 hcol = mix(day_hor, night_hor, nf);
	vec3 mcol = mix(day_mid, night_mid, nf);
	vec3 zcol = mix(day_zen, night_zen, nf);

	float dusk = sin(nf * 3.14159);
	hcol = mix(hcol, vec3(0.74, 0.37, 0.21), dusk * 0.38);
	mcol = mix(mcol, vec3(0.25, 0.20, 0.36), dusk * 0.30);

	// Rain closes the sky down and drains the saturation.
	vec3 rain_low = mix(vec3(0.30, 0.36, 0.42), vec3(0.020, 0.025, 0.040), nf);
	vec3 rain_high = mix(vec3(0.19, 0.25, 0.32), vec3(0.010, 0.014, 0.026), nf);
	hcol = mix(hcol, rain_low, rain * 0.55);
	mcol = mix(mcol, rain_high, rain * 0.50);
	zcol = mix(zcol, rain_high * 0.65, rain * 0.45);

	float low_mix = smoothstep(0.0, 0.22, up);
	float high_mix = smoothstep(0.12, 0.72, up);
	vec3 col = mix(hcol, mcol, low_mix);
	col = mix(col, zcol, high_mix);

	// A thin warm light-pollution band behind the city at night.
	float band = exp(-abs(elev - 0.025) * 12.0);
	vec3 city_glow = mix(vec3(0.48, 0.27, 0.20), vec3(0.12, 0.075, 0.055), nf);
	col += city_glow * band * (0.10 + 0.20 * nf) * (0.55 + 0.45 * dusk);

	// Soft sun/moon disc + broad atmospheric glow.
	float cdot = max(dot(dir, normalize(u_celestial_dir)), 0.0);
	float disc = smoothstep(0.99955, 0.99992, cdot);
	float glow = pow(cdot, 96.0);
	vec3 cel_col = mix(vec3(1.0, 0.86, 0.66), vec3(0.66, 0.77, 1.0), nf);
	col += cel_col * (disc * (0.22 + 0.85 * nf) + glow * (0.10 + 0.07 * nf));
	// A soft halo ring (very restrained) keeps the moon from looking like a UI dot.
	col += cel_col * pow(cdot, 900.0) * 0.25 * (0.3 + nf);

	float cloud_alpha = 0.0;
	if (elev > 0.0) {
		// Project rays onto a distant cloud layer. Domain warping gives the
		// larger banks ragged edges, while a second sample adds fine detail.
		vec2 cp = dir.xz / max(elev + 0.11, 0.055);
		vec2 wind = vec2(TIME * 0.009, TIME * 0.0035);
		vec2 warp = vec2(fbm(cp * 0.42 + wind * 0.6 + vec2(3.1, 7.7)), fbm(cp * 0.42 + vec2(13.4, 2.8) - wind * 0.4));
		float base = fbm(cp * 0.60 + wind + warp * 0.9);
		float detail = fbm(cp * 2.15 + wind * 2.3 + vec2(8.7, 1.2));
		float shaped = base * 0.76 + detail * 0.29 + warp.x * 0.08;
		float cover = mix(0.57, 0.37, rain) - (u_cloud_cover - 0.58) * 0.18;
		float cmask = smoothstep(cover - 0.045, cover + 0.23, shaped);
		cmask *= smoothstep(0.0, 0.105, elev); // feather into horizon haze

		vec3 cloud_lit = mix(vec3(0.85, 0.87, 0.88), vec3(0.080, 0.080, 0.108), nf);
		cloud_lit = mix(cloud_lit, vec3(0.45, 0.31, 0.32), dusk * 0.30);
		vec3 cloud_shadow = mix(vec3(0.37, 0.46, 0.58), vec3(0.016, 0.021, 0.036), nf);
		cloud_shadow = mix(cloud_shadow, vec3(0.36, 0.38, 0.43), rain * 0.45);

		float lit_f = smoothstep(0.34, 0.82, detail * 0.72 + base * 0.30 + warp.x * 0.12);
		vec3 ccol = mix(cloud_shadow, cloud_lit, lit_f);
		// Silver lining on the sun/moon-facing side.
		ccol += cel_col * pow(cdot, 28.0) * lit_f * 0.10 * (1.0 - nf * 0.45);
		cloud_alpha = clamp(cmask * (0.74 + 0.20 * detail), 0.0, 0.95);
		ccol = mix(ccol, cloud_shadow, rain * 0.72);
		col = mix(col, ccol, cloud_alpha);
	}

	// Crisp stars only on clear, dark, high-elevation patches.
	if (nf > 0.35 && elev > 0.04) {
		vec3 sp = dir * 390.0;
		vec3 cell = floor(sp);
		float h = hash31(cell);
		float star = step(0.9965, h);
		float radius = length(fract(sp) - vec3(0.5));
		star *= 1.0 - smoothstep(0.04, 0.42, radius);
		float twinkle = 0.76 + 0.24 * sin(TIME * (1.3 + h * 2.2) + h * 61.0);
		float clear = (1.0 - cloud_alpha) * (1.0 - rain * 0.82) * smoothstep(0.04, 0.30, elev);
		col += vec3(0.72, 0.82, 1.0) * star * clear * twinkle * smoothstep(0.35, 0.85, nf) * 2.2;
	}

	// Below the horizon only the horizon colour is visible (the 3D water plane
	// covers it). Avoid a bright hem showing where the two meet.
	if (elev < 0.0) {
		col = mix(col, hcol * 0.46, smoothstep(0.0, 0.055, -elev));
	}

	COLOR = col;
}
