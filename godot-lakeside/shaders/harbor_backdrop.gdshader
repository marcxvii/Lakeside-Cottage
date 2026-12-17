shader_type spatial;

// Far skyline matte painting for the 3D harbour vista. Only the skyline crop is
// mapped onto the curved wall; the top rows are real pure sky, then fade into
// the procedural harbour sky. A flat infinity sky never clamps a tower top row
// into vertical smears, and the wall itself sits at a real 640 m distance so it
// shows gentle parallax when the player moves behind the glass.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;

uniform sampler2D u_day_pano : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D u_night_pano : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float u_night_factor : hint_range(0.0, 1.0) = 0.75;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.35;
// x=u0, y=v_top, z=u1, w=v_bottom
uniform vec4 u_day_crop = vec4(0.0, 0.088, 1.0, 0.833);
uniform vec4 u_night_crop = vec4(0.56, 0.3836, 1.0, 0.777);
uniform float u_top_fade_end = 0.030;
uniform float u_night_fade_end = 0.30;
uniform float u_haze_amount = 0.05;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

void fragment() {
	float nf = clamp(u_night_factor, 0.0, 1.0);
	float rain = clamp(u_rain_intensity, 0.0, 1.0);
	vec2 uv = UV;
	vec2 uvd = vec2(mix(u_day_crop.x, u_day_crop.z, uv.x), mix(u_day_crop.y, u_day_crop.w, uv.y));
	vec2 uvn = vec2(mix(u_night_crop.x, u_night_crop.z, uv.x), mix(u_night_crop.y, u_night_crop.w, uv.y));
	vec3 day_col = textureLod(u_day_pano, uvd, 0.0).rgb;
	vec3 night_col = textureLod(u_night_pano, uvn, 0.0).rgb;

	// Tiny luminance twinkle only on actual bright windows and lamps, not over
	// the whole photograph. It makes the 640 m wall feel inhabited at night.
	float n_luma = dot(night_col, vec3(0.299, 0.587, 0.114));
	float lights = smoothstep(0.22, 0.72, n_luma);
	float twinkle = 0.965 + 0.035 * sin(TIME * 1.7 + floor(uvn.x * 170.0) * 5.1 + floor(uvn.y * 90.0) * 3.7);
	vec3 night_hdr = night_col * (1.03 + lights * 0.58 * twinkle);

	float dusk = sin(nf * 3.14159);
	float dl = dot(day_col, vec3(0.299, 0.587, 0.114));
	vec3 day_graded = mix(vec3(dl), day_col, 1.12);
	day_graded *= mix(vec3(1.02, 1.03, 1.04), vec3(1.08, 0.94, 0.84), dusk * 0.45);
	vec3 col = mix(day_graded, night_hdr, smoothstep(0.08, 0.92, nf));

	// Atmospheric perspective: light haze toward the bottom (far shore) and in
	// rain, kept restrained so the skyline does not wash out into milky grey.
	float haze_w = clamp(u_haze_amount + rain * 0.14 + dusk * 0.05, 0.0, 0.45);
	vec3 haze_col = mix(vec3(0.42, 0.54, 0.66), vec3(0.040, 0.046, 0.075), nf);
	col = mix(col, haze_col, haze_w * (0.55 + 0.45 * smoothstep(0.2, 1.0, uv.y)));

	// Alpha feather from 0 at the very top to 1 over pure-sky rows only. The
	// night crop carries more sky headroom above its skyline, so it gets its
	// own (wider) fade band. No buildings are faded here.
	float fade_end = mix(u_top_fade_end, u_night_fade_end, smoothstep(0.08, 0.92, nf));
	float alpha = smoothstep(0.0, 1.0, clamp(uv.y / max(fade_end, 0.001), 0.0, 1.0));
	// Slight left/right edge feather so the curved wall never ends in a hard
	// vertical line if seen from an extreme oblique angle.
	alpha *= smoothstep(0.0, 0.020, uv.x) * (1.0 - smoothstep(0.980, 1.0, uv.x));

	ALBEDO = col;
	ALPHA = alpha;
}
