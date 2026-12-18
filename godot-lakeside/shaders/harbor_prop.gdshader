shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;

// Shared shader for animated harbour props: boats, bridge traffic, the Ferris
// wheel, marina and signature landmarks. Vertex colour RGB is the surface
// colour; alpha selects how emission behaves between day and night:
//   ~0.0  → sun/sky shaded paint with glossy sky fresnel and night city bounce
//   ~0.8  → neon fixture / lamp: pale unlit hardware by day, saturated glow by night
//   ~0.72 → soft lit canvas / translucent panel: keeps canvas colour by day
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

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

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
	float ndl_raw = dot(wn, sun_dir);
	float ndl = max(ndl_raw, 0.0);
	float ndl_wrap = clamp((ndl_raw + 0.18) / 1.18, 0.0, 1.0);
	float up = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0);
	float side = clamp(1.0 - abs(wn.y), 0.0, 1.0);
	float ndv = clamp(abs(dot(wn, view_dir)), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.0);
	vec3 refl_dir = reflect(-view_dir, wn);
	float sky_sheen = clamp(refl_dir.y * 0.5 + 0.5, 0.0, 1.0);
	float view_dist = length(v_wpos - CAMERA_POSITION_WORLD);
	// Gentle large-scale mottling so painted surfaces never read CG-clean.
	float mott = vnoise(v_wpos.xz * 0.55 + v_wpos.y * 0.37);
	mott = (mott - 0.5) * (1.0 - smoothstep(380.0, 760.0, view_dist));

	// Daylight: hemisphere sky fill plus a wrapped sun key.
	vec3 sun_tint = mix(vec3(0.96, 0.98, 1.0), vec3(1.14, 1.03, 0.89), ndl);
	vec3 sky_amb = mix(vec3(0.19, 0.22, 0.28), vec3(0.36, 0.45, 0.58), up);
	vec3 day_light = sky_amb * (0.92 + 0.14 * dusk) + sun_tint * ndl_wrap * 0.78;
	day_light = mix(day_light, day_light * vec3(1.10, 0.90, 0.74), dusk * 0.30);
	day_light *= 1.0 - rain * 0.10;

	vec3 col;
	if (v_col.a > 0.5) {
		float twinkle = 1.0;
		if (v_uv.y > 0.001) {
			twinkle = 0.80 + 0.20 * sin(TIME * 1.9 + v_uv.y * 31.4);
		}
		if (v_col.a > 0.93) {
			// Glazed window: dark sky-reflecting glass by day, warm lit room at night.
			vec3 sky_day = mix(vec3(0.50, 0.64, 0.82), vec3(0.26, 0.44, 0.70), clamp(refl_dir.y, 0.0, 1.0));
			sky_day = mix(sky_day, vec3(0.82, 0.58, 0.44), dusk * 0.42);
			float glint_ = pow(max(dot(wn, normalize(sun_dir + view_dir)), 0.0), 70.0);
			vec3 glass = vec3(0.012, 0.019, 0.030) + sky_day * (0.09 + 0.62 * fres) * (0.55 + 0.45 * ndl_wrap);
			glass += sun_tint * glint_ * (0.75 - rain * 0.30);
			float pv = 0.86 + 0.14 * sin(v_uv.y * 41.0 + 1.7);
			float e = v_uv.x * twinkle * pv * u_emission_boost;
			vec3 lit = v_col.rgb * e + v_col.rgb * e * 0.16 * dusk;
			// Unlit panes (tiny energy) stay dark glass even at night.
			vec3 night_glass = vec3(0.013, 0.019, 0.030) + sky_day * fres * 0.15 * night_on;
			lit = mix(night_glass, lit, clamp(v_uv.x * 2.4, 0.0, 1.0));
			col = mix(glass, lit, night_on);
		} else if (v_col.a > 0.65) {
			// Neon hardware by day (pale unlit tubes), glowing tube at night.
			// Lower alphas (~0.72) keep their canvas colour as lit cloth.
			float desat = smoothstep(0.68, 0.82, v_col.a);
			vec3 fixture = mix(v_col.rgb, vec3(0.74, 0.76, 0.80), 0.58 * desat);
			vec3 day_paint = fixture * day_light * (0.86 + 0.14 * (1.0 - ndv));
			day_paint = mix(day_paint, day_paint * vec3(1.12, 0.88, 0.72), dusk * 0.30);
			float e = v_uv.x * u_emission_boost;
			// Soft compression keeps hue saturation in very bright tubes.
			vec3 raw = v_col.rgb * (1.0 - exp(-e * twinkle * 0.90)) * 2.0;
			vec3 lit = raw * mix(0.30, 1.0, night_on) + raw * 0.16 * dusk;
			col = mix(day_paint, lit, night_on);
		} else {
			// Always-on navigation / aviation beacon: readable day and night.
			vec3 day_paint = v_col.rgb * (0.50 + 0.50 * ndl_wrap) * sun_tint + v_col.rgb * v_uv.x * 0.45;
			float e = v_uv.x * u_emission_boost;
			vec3 raw = v_col.rgb * (1.0 - exp(-e * twinkle * 0.90)) * 2.4;
			vec3 lit = raw * mix(0.78, 1.0, night_on) + raw * 0.10 * dusk;
			col = mix(day_paint, lit, night_on);
		}
	} else {
		vec3 alb = v_col.rgb * (0.965 + 0.07 * mott);
		float ao = mix(0.76, 1.0, up);
		vec3 day = alb * day_light * ao;
		vec3 sky_day = mix(vec3(0.42, 0.56, 0.76), vec3(0.12, 0.22, 0.40), clamp(refl_dir.y, 0.0, 1.0));
		sky_day = mix(sky_day, vec3(0.72, 0.52, 0.42), dusk * 0.5);
		float sheen = (0.05 + 0.42 * fres) * (0.45 + 0.55 * sky_sheen) * (0.75 + 0.45 * rain);
		day = mix(day, sky_day, clamp(sheen, 0.0, 0.65) * (1.0 - night_on));
		float ndh = max(dot(wn, normalize(sun_dir + view_dir)), 0.0);
		float spec_hi = pow(ndh, 56.0);
		float spec_lo = pow(ndh, 9.0);
		day += sun_tint * (spec_hi * 0.55 + spec_lo * 0.07) * (1.0 - night_on) * (0.55 + 0.45 * rain);
		// Night: cool moonlit tops, warm harbour glow on hull sides and undersides.
		vec3 night_light = vec3(0.085, 0.100, 0.145) * up * 0.85;
		night_light += vec3(0.205, 0.100, 0.046) * side * 0.92;
		night_light += vec3(0.145, 0.072, 0.034) * clamp(-wn.y, 0.0, 1.0);
		night_light += vec3(0.060, 0.075, 0.110) * 0.55;
		vec3 night = alb * night_light;
		// City lights glinting off wet glossy paint.
		night += vec3(0.55, 0.32, 0.16) * fres * 0.16 * (0.35 + 0.65 * side) * (0.60 + 0.40 * rain);
		night += vec3(0.10, 0.14, 0.22) * fres * up * 0.22;
		col = mix(day, night, night_on);
	}

	vec3 haze_col = mix(vec3(0.44, 0.58, 0.74), vec3(0.020, 0.026, 0.046), nf);
	haze_col = mix(haze_col, vec3(0.56, 0.42, 0.38), dusk * 0.30);
	float haze = smoothstep(650.0, 1400.0, view_dist) * mix(0.18, 0.32, nf);
	haze = clamp(haze * (1.0 + rain * 0.30), 0.0, 0.70);
	col = mix(col, haze_col, haze);

	ALBEDO = col;
}
