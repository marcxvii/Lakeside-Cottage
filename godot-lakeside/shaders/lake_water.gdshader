shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform float u_time = 0.0;
uniform float u_flow_speed = 0.0;
uniform vec3 u_sun_dir = vec3(0.2, 0.5, -0.8);
uniform vec3 u_sky_color : source_color = vec3(0.84, 0.93, 0.98);
uniform vec3 u_deep_color : source_color = vec3(0.13, 0.38, 0.51);
uniform vec3 u_shallow_color : source_color = vec3(0.38, 0.67, 0.77);
uniform vec3 u_spec_color : source_color = vec3(1.0, 0.96, 0.86);
uniform float u_night_factor = 0.0;

varying vec3 v_world_pos;
varying float v_wave;

void vertex() {
	vec3 pos = VERTEX;
	float flow = u_time * u_flow_speed;
	float w1 = sin(pos.x * 0.55 - flow + u_time * 1.1) * 0.035;
	float w2 = cos(pos.z * 0.65 - u_time * 0.9) * 0.03;
	float w3 = sin((pos.x + pos.z) * 0.35 - flow * 0.7 + u_time * 1.4) * 0.025;
	pos.y += w1 + w2 + w3;
	v_wave = w1 + w2 + w3;
	VERTEX = pos;
	v_world_pos = (MODEL_MATRIX * vec4(pos, 1.0)).xyz;
}

void fragment() {
	float flow = u_time * u_flow_speed;

	// Dynamic procedural normal ripples
	float nx = cos(v_world_pos.x * 1.4 - flow + u_time * 1.5) * 0.075
			 + sin(v_world_pos.z * 2.2 - u_time * 2.0) * 0.045;
	float nz = sin(v_world_pos.z * 1.6 + u_time * 1.3) * 0.075
			 + cos(v_world_pos.x * 2.0 - flow * 0.8 + u_time * 1.9) * 0.045;
	vec3 world_normal = normalize(vec3(nx, 1.0, nz));

	// Convert perturbed world normal into view space for PBR lighting
	vec3 view_normal = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
	NORMAL = view_normal;

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float fresnel = pow(1.0 - max(dot(view_dir, world_normal), 0.0), 3.0);

	// Blend deep & shallow water tones with Fresnel sky reflection
	float depth_mix = 0.38 + 0.2 * sin(v_world_pos.x * 0.15 - flow * 0.2);
	vec3 base_water = mix(u_deep_color, u_shallow_color, depth_mix);
	vec3 water_col = mix(base_water, u_sky_color, clamp(fresnel * 0.74 + 0.16, 0.0, 0.88));

	// Sun / moonlight specular glints
	vec3 sun_n = normalize(u_sun_dir);
	vec3 half_vec = normalize(sun_n + view_dir);
	float spec_power = mix(90.0, 145.0, u_night_factor);
	float spec = pow(max(dot(world_normal, half_vec), 0.0), spec_power);
	float broad_spec = pow(max(dot(world_normal, half_vec), 0.0), 18.0) * 0.18;
	vec3 glint = u_spec_color * (spec * 1.45 + broad_spec);

	// Flowing stream foam ribbons vs calm lake wave highlights
	if (u_flow_speed > 0.1) {
		float ribbon = smoothstep(0.62, 0.92, sin(v_world_pos.x * 1.8 - flow * 2.1 + sin(v_world_pos.z * 2.5)));
		water_col += vec3(0.24, 0.30, 0.34) * ribbon * 0.55;
	} else {
		water_col += vec3(0.06, 0.08, 0.09) * smoothstep(0.03, 0.09, v_wave);
	}

	ALBEDO = water_col;
	EMISSION = glint * mix(0.65, 1.15, u_night_factor);
	ROUGHNESS = mix(0.08, 0.16, fresnel);
	METALLIC = 0.08;
	SPECULAR = 0.75;
	ALPHA = u_flow_speed > 0.1 ? 0.82 : 0.89;
}
