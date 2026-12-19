shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D u_normal_tex_a : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D u_normal_tex_b : hint_normal, repeat_enable, filter_linear_mipmap;
uniform mat4 u_projection;
uniform mat4 u_view;

uniform float u_time = 0.0;
uniform float u_flow_speed = 0.0;
uniform vec3 u_sun_dir = vec3(0.2, 0.5, -0.8);
uniform vec3 u_sky_color : source_color = vec3(0.45, 0.72, 0.92);
uniform vec3 u_deep_color : source_color = vec3(0.05, 0.25, 0.42);
uniform vec3 u_shallow_color : source_color = vec3(0.14, 0.54, 0.66);
uniform vec3 u_spec_color : source_color = vec3(1.0, 0.96, 0.86);
uniform float u_night_factor = 0.0;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float u_wind_strength : hint_range(0.0, 1.0) = 0.35;
uniform float u_city_neon : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying float v_wave;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	float n = hash21(p);
	return vec2(n, hash21(p + n * 19.37 + 7.13));
}

// Smooth value noise for organic foam breakup & shoreline irregularity
float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Cheap in-shader screen-space reflection for the transparent water surface:
// marches the reflected ray in world space and tests it against the opaque
// depth buffer, so shoreline trees, rocks and the cabin reflect on the lake.
// World -> view is derived from INV_VIEW_MATRIX (inverse of view).
vec4 trace_water_reflection(vec3 origin, vec3 refl_dir, float max_dist, mat4 inv_proj) {
	vec4 hit_col = vec4(0.0);
	float step_len = 0.55;
	vec3 p = origin;
	for (int i = 1; i <= 14; i++) {
		p += refl_dir * (step_len * (1.0 + float(i) * 0.32));
		vec4 view_p = u_view * vec4(p, 1.0);
		vec4 clip = u_projection * view_p;
		if (clip.w <= 0.001) {
			break;
		}
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			break;
		}
		float depth_raw = texture(depth_texture, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec3 ndc = vec3(uv * 2.0 - 1.0, depth_raw * 2.0 - 1.0);
#else
		vec3 ndc = vec3(uv * 2.0 - 1.0, depth_raw);
#endif
		vec4 vs = inv_proj * vec4(ndc, 1.0);
		float scene_z = -vs.z / vs.w;
		float ray_z = -view_p.z;
		if (ray_z > max_dist) {
			break;
		}
		if (scene_z < ray_z && ray_z - scene_z < 1.1 + float(i) * 0.24) {
			vec3 c = texture(screen_texture, uv).rgb;
			hit_col = vec4(c, 1.0 - float(i) / 15.0);
			break;
		}
	}
	return hit_col;
}

// Concentric raindrop ripple normal perturbation (3 staggered cellular layers)
vec2 rain_ripple_layer(vec2 xz, float t, float scale, float seed_offset) {
	vec2 p = xz * scale;
	vec2 cell = floor(p);
	vec2 local = fract(p);
	vec2 rnd = hash22(cell + vec2(seed_offset, seed_offset * 1.7));
	float phase = fract(t * (0.72 + rnd.x * 0.42) + rnd.y);
	vec2 center = vec2(0.22) + rnd * 0.56;
	vec2 delta = local - center;
	float dist = length(delta);

	float ring_radius = phase * 0.48;
	float ring_band = exp(-pow((dist - ring_radius) * 26.0, 2.0));
	// Secondary inner echo ring for realistic surface tension
	float echo_radius = max(0.0, phase * 0.48 - 0.11);
	float echo_band = exp(-pow((dist - echo_radius) * 32.0, 2.0)) * 0.48;

	float fade = sin(phase * 3.14159265) * (1.0 - phase) * smoothstep(0.50, 0.36, dist);
	float wave = (ring_band * sin((dist - ring_radius) * 52.0) + echo_band * sin((dist - echo_radius) * 58.0)) * fade;
	vec2 dir = delta / max(dist, 0.001);
	return dir * wave;
}

vec2 compute_rain_ripples(vec2 xz, float t, float rain) {
	if (rain <= 0.01) {
		return vec2(0.0);
	}
	vec2 r1 = rain_ripple_layer(xz, t, 0.85, 1.3);
	vec2 r2 = rain_ripple_layer(xz + vec2(3.7, 5.1), t * 1.15, 1.35, 7.9);
	vec2 r3 = rain_ripple_layer(xz + vec2(-6.2, 2.4), t * 0.92, 1.95, 15.4);
	return (r1 * 0.48 + r2 * 0.36 + r3 * 0.24) * rain;
}

// Cellular Voronoi distance for natural shimmering underwater caustics
float voronoi_caustics(vec2 p, float t) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float md = 8.0;
	float md2 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			o = 0.5 + 0.42 * sin(t * 1.35 + 6.2831 * o);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md2 = md;
				md = d;
			} else if (d < md2) {
				md2 = d;
			}
		}
	}
	return smoothstep(0.02, 0.26, sqrt(md2) - sqrt(md));
}

void vertex() {
	vec3 pos = VERTEX;
	float flow = u_time * u_flow_speed;
	float chop = 1.0 + u_rain_intensity * 0.35;

	// Multi-directional Gerstner-inspired swell
	float w1 = sin(pos.x * 0.48 - flow + u_time * 1.12) * 0.036 * chop;
	float w2 = cos(pos.z * 0.62 - u_time * 0.94 + pos.x * 0.14) * 0.028 * chop;
	float w3 = sin((pos.x * 0.72 + pos.z * 0.58) * 0.44 - flow * 0.75 + u_time * 1.48) * 0.020 * chop;
	float w4 = cos((pos.x * 0.35 - pos.z * 0.85) * 0.65 + u_time * 1.75) * 0.012 * chop;

	float total_w = w1 + w2 + w3 + w4;
	pos.y += total_w;
	v_wave = total_w;
	VERTEX = pos;
	v_world_pos = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
}

void fragment() {
	float flow = u_time * u_flow_speed;
	vec2 xz = v_world_pos.xz;
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float cam_dist = length(CAMERA_POSITION_WORLD - v_world_pos);

	// Dual-layer scrolling seamless normal maps (macro swell + fine capillary ripples)
	vec2 flow_dir = u_flow_speed > 0.1 ? vec2(-flow * 0.09, 0.0) : vec2(0.0);
	vec2 uv_a = xz * 0.085 + flow_dir + vec2(u_time * 0.022, -u_time * 0.016);
	vec2 uv_b = xz * 0.195 + flow_dir * 1.45 + vec2(-u_time * 0.031, u_time * 0.026);
	vec3 n_tex_a = texture(u_normal_tex_a, uv_a).rgb * 2.0 - 1.0;
	vec3 n_tex_b = texture(u_normal_tex_b, uv_b).rgb * 2.0 - 1.0;

	// Combine normal maps + subtle analytic swell + distance-faded raindrop ripple rings
	float rain_fade = clamp(1.0 - smoothstep(14.0, 52.0, cam_dist), 0.0, 1.0);
	vec2 rain_rip = compute_rain_ripples(xz, u_time, u_rain_intensity * rain_fade);

	float detail_fade = clamp(1.0 - smoothstep(35.0, 115.0, cam_dist), 0.25, 1.0);
	float wind = clamp(u_wind_strength, 0.0, 1.0);
	// Wind-driven fine capillary ripples: two crossing wave trains that speed up with wind
	float wind_a = sin(xz.x * 2.35 - u_time * (1.8 + wind * 1.6) + sin(xz.y * 1.15) * 1.2) * 0.030 * (0.45 + wind * 0.85);
	float wind_b = sin(xz.y * 3.05 + xz.x * 0.85 - u_time * (2.2 + wind * 1.3)) * 0.022 * (0.40 + wind * 0.80);
	float nx = (n_tex_a.x * 0.15 + n_tex_b.x * 0.11) * detail_fade
			 + cos(xz.x * 1.15 - flow + u_time * 1.35) * 0.035
			 + wind_a + wind_b
			 + rain_rip.x * 0.42;
	float nz = (n_tex_a.y * 0.15 + n_tex_b.y * 0.11) * detail_fade
			 + sin(xz.y * 1.25 + u_time * 1.18) * 0.035
			 + wind_b - wind_a * 0.8
			 + rain_rip.y * 0.42;

	vec3 world_normal = normalize(vec3(nx, 1.0, nz));
	vec3 view_normal = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
	NORMAL = view_normal;

	// Reconstruct linear water depth from Godot 4 depth buffer
	float depth_raw = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw * 2.0 - 1.0);
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth_raw);
#endif
	vec4 view_scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_scene.xyz /= view_scene.w;
	float scene_depth = -view_scene.z;
	float surface_depth = -VERTEX.z;
	float water_depth = max(0.0, scene_depth - surface_depth);

	// Depth-safe refracted underwater sample (prevents above-water objects from leaking into water)
	float refr_strength = clamp(water_depth * 0.65, 0.0, 1.0) * 0.026;
	vec2 refr_uv = clamp(SCREEN_UV + vec2(nx, nz) * refr_strength, vec2(0.002), vec2(0.998));
	float refr_depth_raw = texture(depth_texture, refr_uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 refr_ndc = vec3(refr_uv * 2.0 - 1.0, refr_depth_raw * 2.0 - 1.0);
#else
	vec3 refr_ndc = vec3(refr_uv * 2.0 - 1.0, refr_depth_raw);
#endif
	vec4 refr_view = INV_PROJECTION_MATRIX * vec4(refr_ndc, 1.0);
	refr_view.xyz /= refr_view.w;
	float refr_water_depth = -refr_view.z - surface_depth;
	vec3 under_col = texture(screen_texture, refr_water_depth > 0.02 ? refr_uv : SCREEN_UV).rgb;

	// Beer-Lambert depth absorption: crystal clear shallows -> rich deep emerald/sapphire
	float depth_factor = clamp(1.0 - exp(-water_depth * 0.92), 0.0, 1.0);
	float deep_blend = smoothstep(0.06, 0.86, depth_factor);
	vec3 body_col = mix(u_shallow_color, u_deep_color, deep_blend);

	// Shimmering Voronoi underwater caustics in sunlit/clear shallow water
	float caustic_vis = (1.0 - deep_blend) * smoothstep(0.02, 0.14, water_depth) * (1.0 - u_night_factor * 0.72) * (1.0 - u_rain_intensity * 0.55);
	float caustics = 0.0;
	if (caustic_vis > 0.01 && cam_dist < 48.0) {
		float c_val = 1.0 - voronoi_caustics(xz * 0.68 + flow_dir * 4.0 + vec2(nx, nz) * 1.4, u_time * 0.9);
		caustics = pow(clamp(c_val, 0.0, 1.0), 2.2) * caustic_vis * 0.38;
	}

	vec3 refracted_body = mix(under_col * vec3(0.84, 0.92, 0.94), body_col, clamp(depth_factor * 0.80 + 0.18, 0.18, 0.95));
	refracted_body += (u_shallow_color * 0.85 + vec3(0.25, 0.32, 0.28)) * caustics;

	// Physically plausible Schlick Fresnel reflection (F0 = 0.02 for water)
	float ndotv = clamp(dot(view_dir, world_normal), 0.0, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - ndotv, 4.2);

	// Rich reflected sky gradient (zenith vs horizon)
	vec3 refl_dir = reflect(-view_dir, world_normal);
	float horizon_band = clamp(1.0 - abs(refl_dir.y) * 2.2, 0.0, 1.0);
	vec3 sky_zenith = mix(u_sky_color * 0.72, u_deep_color * 1.15, 0.35);
	vec3 refl_col = mix(sky_zenith, u_sky_color * mix(1.08, 0.85, u_rain_intensity), horizon_band);

	// Screen-space reflection of real shoreline geometry (cabin, trees, rocks)
	// for camera rays that look across the lake; fades out as the ray dives.
	if (cam_dist < 78.0 && refl_dir.y > -0.08) {
		vec4 ssr_hit = trace_water_reflection(v_world_pos + vec3(0.0, 0.04, 0.0), refl_dir, 38.0, INV_PROJECTION_MATRIX);
		float ssr_fade = clamp(1.0 - cam_dist / 78.0, 0.0, 1.0) * smoothstep(-0.08, 0.10, refl_dir.y);
		refl_col = mix(refl_col, ssr_hit.rgb, ssr_hit.a * ssr_fade * 0.92);
	}

	// Subtle rainy sheen & sky-lit raindrop ripple sparkle
	float ripple_ring_glow = length(rain_rip) * u_rain_intensity * 0.42;
	vec3 water_col = mix(refracted_body, refl_col, clamp(fresnel * mix(0.68, 0.58, u_rain_intensity), 0.04, 0.72));
	water_col += mix(u_sky_color, vec3(0.82, 0.90, 0.98), 0.5) * ripple_ring_glow * mix(0.45, 0.22, u_night_factor);

	// City Neon Reflections shimmering across dark rainy river water
	vec3 neon_refl = vec3(0.0);
	if (u_city_neon > 0.01) {
		float dist_shore = smoothstep(-2.0, -34.0, v_world_pos.z);
		float col_coord = v_world_pos.x * 0.19 + nx * 5.5;
		float band_id = floor(col_coord);
		float band_f = fract(col_coord);
		float h_seed = hash21(vec2(band_id, 42.7));
		float col_mask = smoothstep(0.16, 0.48, band_f) * smoothstep(0.84, 0.52, band_f);
		float shimmer = 0.55 + 0.45 * sin(v_world_pos.z * 2.8 + nz * 18.0 + u_time * 3.1 + h_seed * 6.28);
		float vertical_fade = smoothstep(0.0, 0.75, dist_shore) * (0.45 + 0.55 * fresnel);

		vec3 n_col = vec3(1.0, 0.72, 0.36); // warm amber
		if (h_seed > 0.72) {
			n_col = vec3(0.28, 0.85, 0.96); // cyan neon
		} else if (h_seed > 0.48) {
			n_col = vec3(1.0, 0.40, 0.36); // coral-red neon
		} else if (h_seed > 0.32) {
			n_col = vec3(0.98, 0.46, 0.74); // magenta neon
		}
		float active_band = step(0.28, hash21(vec2(band_id, 13.1)));
		neon_refl = n_col * col_mask * shimmer * vertical_fade * active_band * u_city_neon * mix(0.25, 1.35, u_night_factor);
	}

	// Organic noise-broken shoreline foam + flowing stream whitewater
	float foam_noise = value_noise(xz * 1.85 + flow_dir * 8.0 + vec2(u_time * 0.25, -u_time * 0.18));
	float foam_fine = value_noise(xz * 4.4 - vec2(u_time * 0.35, u_time * 0.22));
	float foam_wave = sin(xz.x * 1.9 + xz.y * 1.7 - u_time * 2.4 - flow * 1.3) * 0.055;
	float shore_depth_mask = 1.0 - smoothstep(0.015, 0.34 + foam_wave + foam_noise * 0.12, water_depth);
	float shore_foam = smoothstep(0.22, 0.76, shore_depth_mask * (0.62 + foam_noise * 0.55 + foam_fine * 0.22));

	float extra_foam = 0.0;
	if (u_flow_speed > 0.1) {
		float ribbon = smoothstep(0.56, 0.90, sin(xz.x * 1.6 - flow * 2.1 + sin(xz.y * 2.3) + foam_noise * 2.2));
		extra_foam = ribbon * (0.25 + foam_fine * 0.24);
	} else {
		extra_foam = smoothstep(0.048, 0.092, v_wave) * foam_noise * 0.22;
	}

	float total_foam = clamp(shore_foam * 0.80 + extra_foam, 0.0, 0.88);
	vec3 foam_color = mix(vec3(0.93, 0.97, 1.0), vec3(0.36, 0.46, 0.60), u_night_factor * 0.78);
	water_col = mix(water_col, foam_color, total_foam);

	// Crisp sun / moonlight specular glitter path
	vec3 sun_n = normalize(u_sun_dir);
	vec3 half_vec = normalize(sun_n + view_dir);
	float spec_power = mix(140.0, 210.0, u_night_factor);
	float sharp_spec = pow(max(dot(world_normal, half_vec), 0.0), spec_power);
	float broad_spec = pow(max(dot(world_normal, half_vec), 0.0), 28.0) * 0.14;
	float weather_glint = mix(1.0, 0.42, u_rain_intensity);
	vec3 glint = u_spec_color * (sharp_spec * 2.15 + broad_spec) * weather_glint * (1.0 - total_foam * 0.7);

	ALBEDO = water_col;
	EMISSION = glint * mix(0.65, 1.25, u_night_factor) + neon_refl;
	ROUGHNESS = clamp(mix(0.035, 0.12, u_rain_intensity) + total_foam * 0.48, 0.03, 0.68);
	METALLIC = 0.04;
	SPECULAR = 0.90;
	ALPHA = clamp(mix(0.52, 0.97, smoothstep(0.0, 0.22, water_depth)) + total_foam * 0.25, 0.52, 0.98);
}
