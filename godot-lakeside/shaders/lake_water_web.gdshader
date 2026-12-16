shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

// Ultra-lightweight WebGL2 water shader: zero screen_texture / depth_texture FBO copies
// so mobile GPUs (iPhone Safari) and integrated GPUs stay cool and smooth.

uniform float u_time = 0.0;
uniform float u_flow_speed = 0.0;
uniform vec3 u_sun_dir = vec3(0.2, 0.5, -0.8);
uniform vec3 u_sky_color : source_color = vec3(0.45, 0.72, 0.92);
uniform vec3 u_deep_color : source_color = vec3(0.05, 0.25, 0.42);
uniform vec3 u_shallow_color : source_color = vec3(0.14, 0.54, 0.66);
uniform vec3 u_spec_color : source_color = vec3(1.0, 0.96, 0.86);
uniform float u_night_factor = 0.0;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float u_city_neon : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying float v_wave;

void vertex() {
	vec3 pos = VERTEX;
	float flow = u_time * u_flow_speed;
	float w = sin(pos.x * 0.55 - flow + u_time * 1.1) * 0.032 + cos(pos.z * 0.65 - u_time * 0.9) * 0.026;
	pos.y += w;
	v_wave = w;
	VERTEX = pos;
	v_world_pos = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
}

void fragment() {
	float flow = u_time * u_flow_speed;
	float rain_rip = sin(v_world_pos.x * 5.2 + u_time * 6.5) * cos(v_world_pos.z * 5.4 - u_time * 5.8) * 0.04 * u_rain_intensity;
	float nx = cos(v_world_pos.x * 1.4 - flow + u_time * 1.4) * 0.075 + rain_rip;
	float nz = sin(v_world_pos.z * 1.6 + u_time * 1.2) * 0.075 - rain_rip;
	vec3 world_normal = normalize(vec3(nx, 1.0, nz));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - max(dot(view_dir, world_normal), 0.0), 3.0);

	float ripple = 0.5 + 0.5 * sin(v_world_pos.x * 1.2 - flow + v_world_pos.z * 1.1);
	vec3 base_col = mix(u_deep_color, u_shallow_color, clamp(0.28 + ripple * 0.28, 0.0, 1.0));
	vec3 water_col = mix(base_col, mix(u_deep_color * 1.2, u_sky_color, 0.5), clamp(fresnel * 0.38, 0.0, 0.42));

	float foam = smoothstep(0.036, 0.058, v_wave) * 0.24;
	vec3 foam_col = mix(vec3(0.92, 0.96, 0.99), vec3(0.45, 0.55, 0.68), u_night_factor * 0.7);
	water_col = mix(water_col, foam_col, foam);

	vec3 neon_refl = vec3(0.0);
	if (u_city_neon > 0.01) {
		float band = smoothstep(0.4, 0.9, sin(v_world_pos.x * 1.1 + nx * 6.0));
		neon_refl = mix(vec3(1.0, 0.68, 0.35), vec3(0.32, 0.84, 0.96), step(0.0, sin(v_world_pos.x * 0.43))) * band * u_city_neon * mix(0.2, 0.85, u_night_factor) * 0.45;
	}

	vec3 half_vec = normalize(normalize(u_sun_dir) + view_dir);
	float spec = pow(max(dot(world_normal, half_vec), 0.0), mix(64.0, 110.0, u_night_factor));
	vec3 glint = u_spec_color * spec * 1.2;

	ALBEDO = water_col;
	EMISSION = glint * mix(0.5, 1.0, u_night_factor) + neon_refl;
	ROUGHNESS = 0.12 + foam * 0.35;
	METALLIC = 0.05;
	ALPHA = 0.90;
}
