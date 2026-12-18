shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, fog_disabled;

// Shared shader for animated harbour props: boats, bridge traffic, the Ferris
// wheel, marina and signature landmarks. Vertex colour RGB is the surface
// colour and alpha is the emission flag: alpha = 0 → sun/ambient shaded paint,
// alpha = 1 → self-lit lamp / lit window whose UV.x carries the HDR energy and
// UV.y an optional twinkle phase (0 = steady).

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
	vec3 wn = normalize(v_wn);
	vec3 col;

	if (v_col.a > 0.5) {
		float twinkle = 1.0;
		if (v_uv.y > 0.001) {
			twinkle = 0.80 + 0.20 * sin(TIME * 1.9 + v_uv.y * 31.4);
		}
		float gain = mix(0.26, 1.0, night_on);
		col = v_col.rgb * v_uv.x * gain * twinkle * u_emission_boost;
		col += v_col.rgb * v_uv.x * 0.16 * dusk;
	} else {
		vec3 sun_dir = normalize(u_sun_dir);
		float ndl = max(dot(wn, sun_dir), 0.0);
		// Cool sky fill so shaded white hulls never go pitch black by day.
		float fill = 0.16 * (0.35 + 0.65 * clamp(wn.y * 0.5 + 0.5, 0.0, 1.0));
		vec3 light_tint = mix(vec3(0.90, 0.93, 1.0), vec3(1.10, 1.03, 0.92), ndl);
		vec3 day = v_col.rgb * (0.34 + 0.80 * ndl + fill) * light_tint;
		day = mix(day, day * vec3(1.14, 0.84, 0.66), dusk * 0.36);
		// Night: faint moonlit tops and a warm bounce from the city below.
		float up = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0);
		vec3 night = v_col.rgb * (0.060 + 0.050 * up);
		night += vec3(0.10, 0.055, 0.028) * v_col.rgb * (1.0 - up) * 0.55;
		night += vec3(0.014, 0.019, 0.030) * up;
		col = mix(day, night, night_on);
	}

	float dist = length(v_wpos - CAMERA_POSITION_WORLD);
	vec3 haze_col = mix(vec3(0.44, 0.58, 0.74), vec3(0.020, 0.026, 0.046), nf);
	haze_col = mix(haze_col, vec3(0.56, 0.42, 0.38), dusk * 0.30);
	float haze = smoothstep(650.0, 1400.0, dist) * mix(0.18, 0.32, nf);
	haze = clamp(haze * (1.0 + clamp(u_rain_intensity, 0.0, 1.0) * 0.30), 0.0, 0.70);
	col = mix(col, haze_col, haze);

	ALBEDO = col;
}
