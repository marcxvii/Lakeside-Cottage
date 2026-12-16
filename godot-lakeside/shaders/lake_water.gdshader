shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;

uniform float u_time = 0.0;
uniform float u_flow_speed = 0.0;
uniform vec3 u_sun_dir = vec3(0.2, 0.5, -0.8);
uniform vec3 u_sky_color : source_color = vec3(0.45, 0.72, 0.92);
uniform vec3 u_deep_color : source_color = vec3(0.05, 0.25, 0.42);
uniform vec3 u_shallow_color : source_color = vec3(0.14, 0.54, 0.66);
uniform vec3 u_spec_color : source_color = vec3(1.0, 0.96, 0.86);
uniform float u_night_factor = 0.0;

varying vec3 v_world_pos;
varying float v_wave;

void vertex() {
	vec3 pos = VERTEX;
	float flow = u_time * u_flow_speed;
	float w1 = sin(pos.x * 0.55 - flow + u_time * 1.15) * 0.038;
	float w2 = cos(pos.z * 0.65 - u_time * 0.95) * 0.032;
	float w3 = sin((pos.x + pos.z) * 0.35 - flow * 0.7 + u_time * 1.4) * 0.024;
	pos.y += w1 + w2 + w3;
	v_wave = w1 + w2 + w3;
	VERTEX = pos;
	v_world_pos = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
}

void fragment() {
	float flow = u_time * u_flow_speed;

	// Dynamic multi-frequency normal ripples
	float nx = cos(v_world_pos.x * 1.5 - flow + u_time * 1.55) * 0.085
			 + sin(v_world_pos.z * 2.4 - u_time * 2.1) * 0.050
			 + cos((v_world_pos.x - v_world_pos.z) * 3.8 + u_time * 2.6) * 0.022;
	float nz = sin(v_world_pos.z * 1.7 + u_time * 1.35) * 0.085
			 + cos(v_world_pos.x * 2.2 - flow * 0.8 + u_time * 1.95) * 0.050
			 + sin((v_world_pos.x + v_world_pos.z) * 3.5 - u_time * 2.4) * 0.022;
	vec3 world_normal = normalize(vec3(nx, 1.0, nz));
	vec3 view_normal = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
	NORMAL = view_normal;

	// Reconstruct linear water depth from Godot 4 depth buffer (Forward+ [0,1] & WebGL2 [-1,1])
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

	// Beer's law absorption: crisp teal shallows -> rich deep sapphire/emerald water
	float depth_factor = clamp(1.0 - exp(-water_depth * 0.85), 0.0, 1.0);
	float deep_blend = smoothstep(0.08, 0.88, depth_factor);

	// Subtle refracted riverbed/lakebed sample so shallow edges look authentically liquid
	vec2 refr_uv = clamp(SCREEN_UV + vec2(nx, nz) * 0.022 * clamp(water_depth, 0.0, 1.0), vec2(0.002), vec2(0.998));
	vec3 under_col = texture(screen_texture, refr_uv).rgb;

	// Gentle underwater caustics shimmer in shallow water
	float c1 = sin(v_world_pos.x * 2.9 - flow * 1.2 + u_time * 1.8) * cos(v_world_pos.z * 3.1 + u_time * 1.5);
	float c2 = sin((v_world_pos.x + v_world_pos.z) * 2.4 - u_time * 2.2);
	float caustics = smoothstep(0.35, 0.95, (c1 + c2) * 0.5 + 0.5) * (1.0 - deep_blend) * 0.18;

	vec3 body_col = mix(u_shallow_color, u_deep_color, deep_blend);
	// Keep rich water saturation even at grazing angles (prevent sky white-out!)
	vec3 refracted_body = mix(under_col * 0.72 + body_col * 0.35, body_col, clamp(depth_factor * 0.78 + 0.28, 0.28, 0.96));
	refracted_body += u_shallow_color * caustics;

	// Restrained Fresnel sky tint so water always stands out clearly against snow/grass/autumn ground
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - max(dot(view_dir, world_normal), 0.0), 3.4);
	vec3 refl_tint = mix(u_deep_color * 1.25, u_sky_color, 0.52);
	vec3 water_col = mix(refracted_body, refl_tint, clamp(fresnel * 0.36, 0.0, 0.42));

	// Crisp animated shoreline foam band where water meets land
	float foam_wave = sin(v_world_pos.x * 2.4 + v_world_pos.z * 2.1 - u_time * 2.6 - flow * 1.4) * 0.06;
	float shore_edge = 1.0 - smoothstep(0.02, 0.34 + foam_wave, water_depth);
	float foam_ring = smoothstep(0.18, 0.75, shore_edge);

	// Flowing stream whitewater ribbons or ocean/lake wave crests
	float extra_foam = 0.0;
	if (u_flow_speed > 0.1) {
		float ribbon = smoothstep(0.58, 0.92, sin(v_world_pos.x * 2.0 - flow * 2.2 + sin(v_world_pos.z * 2.6)));
		extra_foam = ribbon * 0.36;
	} else {
		extra_foam = smoothstep(0.045, 0.095, v_wave) * 0.18;
	}

	float total_foam = clamp(foam_ring * 0.78 + extra_foam, 0.0, 0.88);
	vec3 foam_color = mix(vec3(0.92, 0.96, 0.99), vec3(0.42, 0.52, 0.65), u_night_factor * 0.75);
	water_col = mix(water_col, foam_color, total_foam);

	// Sun / moonlight specular glints
	vec3 sun_n = normalize(u_sun_dir);
	vec3 half_vec = normalize(sun_n + view_dir);
	float spec_power = mix(96.0, 150.0, u_night_factor);
	float spec = pow(max(dot(world_normal, half_vec), 0.0), spec_power);
	float broad_spec = pow(max(dot(world_normal, half_vec), 0.0), 22.0) * 0.16;
	vec3 glint = u_spec_color * (spec * 1.55 + broad_spec) * (1.0 - total_foam * 0.6);

	ALBEDO = water_col;
	EMISSION = glint * mix(0.60, 1.15, u_night_factor);
	ROUGHNESS = mix(0.05, 0.14, fresnel) + total_foam * 0.45;
	METALLIC = 0.06;
	SPECULAR = 0.82;
	ALPHA = clamp(mix(0.76, 0.96, depth_factor) + total_foam * 0.22, 0.76, 0.98);
}
