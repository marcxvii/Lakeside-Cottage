shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded, fog_disabled;

// Photorealistic 4K Real-Photography City Skyline Panoramic Cyclorama Shader
// Smoothly crossfades real Day & Night/Twilight Manhattan/Bay Bridge panoramas,
// with HDR emissive glow on real skyscraper windows and seamless sky/horizon blending.

uniform sampler2D u_day_pano : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D u_night_pano : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float u_night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float u_uv_repeat_x = 2.0;

void fragment() {
	// Flip V if needed and tile seamlessly horizontally around the 360-degree panorama ring
	// Mirror every alternate repeat so left/right edges join with zero visible seam!
	float raw_u = UV.x * u_uv_repeat_x;
	float tile_idx = floor(raw_u);
	float local_u = fract(raw_u);
	float seam_u = mod(tile_idx, 2.0) < 0.5 ? local_u : (1.0 - local_u);
	vec2 puv = vec2(seam_u, clamp(UV.y, 0.005, 0.995));

	vec3 day_col = texture(u_day_pano, puv).rgb;
	vec3 night_col = texture(u_night_pano, puv).rgb;

	// Boost vivid HDR glow on real illuminated skyscraper windows & bridge lights in the night photo!
	float night_luma = dot(night_col, vec3(0.299, 0.587, 0.114));
	float window_glow = smoothstep(0.28, 0.82, night_luma);
	// Very subtle living city sparkle on distant bright lights
	float sparkle = 0.94 + 0.06 * sin(TIME * 2.2 + floor(puv.x * 240.0) * 13.7 + floor(puv.y * 120.0) * 7.3);
	vec3 night_hdr = night_col * (0.95 + window_glow * 1.45 * sparkle);

	// Daytime crisp exposure + gentle golden-hour warmth near dusk transition
	float dusk_band = sin(clamp(u_night_factor, 0.0, 1.0) * 3.14159);
	vec3 day_graded = day_col * mix(vec3(1.04, 1.04, 1.06), vec3(1.16, 0.94, 0.82), dusk_band * 0.55);

	vec3 final_col = mix(day_graded, night_hdr, smoothstep(0.08, 0.92, u_night_factor));

	// Rain atmospheric haze softens distant skyline naturally
	vec3 rain_haze = mix(vec3(0.46, 0.54, 0.64), vec3(0.09, 0.13, 0.22), u_night_factor);
	final_col = mix(final_col, rain_haze, clamp(u_rain_intensity, 0.0, 1.0) * 0.34);

	// Smooth alpha fade at the very top edge so the real 3D HDRI sky blends seamlessly overhead
	float top_fade = smoothstep(0.0, 0.14, UV.y);

	ALBEDO = final_col;
	ALPHA = clamp(top_fade, 0.0, 1.0);
}
