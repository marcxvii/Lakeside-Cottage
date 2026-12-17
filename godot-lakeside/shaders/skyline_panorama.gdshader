shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, unshaded, fog_disabled;

// Photorealistic 4K Real-Photography City Skyline Panoramic Cyclorama Shader (100% OPAQUE!)
// Must remain OPAQUE (no ALPHA output) so Godot 4 screen_texture in window_rain.gdshader
// renders & refracts the 4K Manhattan / San Francisco Bay Bridge skyline through every window!

uniform sampler2D u_day_pano : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D u_night_pano : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float u_night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float u_uv_repeat_x = 3.0;

void fragment() {
	// Mirror alternate tiles around 360 degrees so edges join seamlessly with zero visible seam
	float raw_u = UV.x * u_uv_repeat_x;
	float tile_idx = floor(raw_u);
	float local_u = fract(raw_u);
	float seam_u = mod(tile_idx, 2.0) < 0.5 ? local_u : (1.0 - local_u);

	// Godot 4 CylinderMesh side-wall maps UV.y in [0.0, 0.5] (even with cap_top/cap_bottom = false)!
	// Multiply by 2.0 to span the full [0, 1] height of the 4K panorama photo.
	float full_v = clamp(UV.y * 2.0, 0.004, 0.996);
	vec2 puv = vec2(seam_u, full_v);

	vec3 day_col = texture(u_day_pano, puv).rgb;
	vec3 night_col = texture(u_night_pano, puv).rgb;

	// Boost vivid HDR glow on real illuminated skyscraper windows & Bay Bridge lights in the night photo
	float night_luma = dot(night_col, vec3(0.299, 0.587, 0.114));
	float window_glow = smoothstep(0.24, 0.78, night_luma);
	float sparkle = 0.94 + 0.06 * sin(TIME * 2.2 + floor(puv.x * 260.0) * 13.7 + floor(puv.y * 130.0) * 7.3);
	vec3 night_hdr = night_col * (1.05 + window_glow * 1.55 * sparkle);

	// Crisp sunlit day grading with warm golden-hour tint near dusk
	float dusk_band = sin(clamp(u_night_factor, 0.0, 1.0) * 3.14159);
	vec3 day_graded = day_col * mix(vec3(1.04, 1.04, 1.06), vec3(1.16, 0.94, 0.82), dusk_band * 0.55);

	vec3 final_col = mix(day_graded, night_hdr, smoothstep(0.08, 0.92, u_night_factor));

	// Subtle rain atmospheric haze on distant city
	vec3 rain_haze = mix(vec3(0.46, 0.54, 0.64), vec3(0.08, 0.12, 0.20), u_night_factor);
	final_col = mix(final_col, rain_haze, clamp(u_rain_intensity, 0.0, 1.0) * 0.28);

	ALBEDO = final_col;
}
