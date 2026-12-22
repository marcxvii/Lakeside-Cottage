// Shared Firewatch-inspired layered depth + height color-ramp atmospheric fog.
// Keeps 0-10m crisp, blends 10-45m into cool mist, and tints 45m+ silhouettes toward horizon glow.

uniform vec3 fw_fog_cold : source_color = vec3(0.180, 0.278, 0.365);
uniform vec3 fw_fog_mid : source_color = vec3(0.290, 0.400, 0.471);
uniform vec3 fw_fog_warm : source_color = vec3(0.878, 0.545, 0.369);
uniform vec3 fw_sun_dir = vec3(-0.35, 0.16, -0.92);
uniform float fw_near_dist = 10.0;
uniform float fw_mid_dist = 45.0;
uniform float fw_far_dist = 155.0;
uniform float fw_fog_strength = 1.0;
uniform float fw_warm_amount = 0.72;
uniform float fw_height_base = -0.2;
uniform float fw_height_falloff = 0.055;

vec3 apply_firewatch_fog(vec3 base_color, vec3 world_pos, vec3 cam_pos, float bias) {
	vec3 to_frag = world_pos - cam_pos;
	float dist = length(to_frag);
	vec3 view_dir = dist > 0.0001 ? to_frag / dist : vec3(0.0, 0.0, -1.0);

	// Strict crisp zone 0-10m (bias lets sky/mountains tune subtly)
	float d_mid = smoothstep(fw_near_dist, fw_mid_dist, dist);
	float d_far = smoothstep(fw_mid_dist, fw_far_dist, dist);

	// Subtle height mist resting over the lake & lower forest valley
	float h_rel = max(0.0, world_pos.y - fw_height_base);
	float height_mist = exp(-h_rel * fw_height_falloff);

	float fog_factor = clamp((d_mid * 0.46 + d_far * 0.48) * mix(0.72, 1.15, height_mist) * fw_fog_strength * bias, 0.0, 0.94);

	// Sun-aligned warm horizon haze (only glows toward the dusk sun direction, never washes everything yellow)
	float sun_align = pow(max(0.0, dot(view_dir, normalize(fw_sun_dir))), 2.6);
	float horizon_mask = smoothstep(0.45, -0.05, view_dir.y);
	vec3 dist_tint = mix(fw_fog_mid, fw_fog_cold, smoothstep(0.0, 0.7, view_dir.y));
	vec3 fog_color = mix(dist_tint, fw_fog_warm, clamp(sun_align * horizon_mask * fw_warm_amount * (0.35 + 0.65 * d_far), 0.0, 0.88));

	// Gentle 2-band stepping feel in far haze only so ridges separate cleanly without posterizing foreground
	float soft_band = mix(fog_factor, round(fog_factor * 9.0) / 9.0, 0.14 * d_far);
	return mix(base_color, fog_color, clamp(soft_band, 0.0, 0.94));
}

float fw_hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float fw_value_noise(vec2 p) {
	// Rotated grid check-safe smooth value noise (bilinear C1 Hermite)
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = fw_hash21(i);
	float b = fw_hash21(i + vec2(1.0, 0.0));
	float c = fw_hash21(i + vec2(0.0, 1.0));
	float d = fw_hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}
