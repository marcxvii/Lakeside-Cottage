shader_type spatial;
render_mode diffuse_burley, cull_back, fog_disabled;

#include "res://style_slice/shaders/firewatch_fog.gdshaderinc"

uniform vec4 dark_color : source_color = vec4(0.118, 0.196, 0.176, 1.0);
uniform vec4 light_color : source_color = vec4(0.176, 0.290, 0.243, 1.0);
uniform vec4 rim_warm_color : source_color = vec4(0.878, 0.545, 0.369, 1.0);
uniform float sway_strength = 0.14;
uniform float sway_speed = 1.15;
uniform float height_sway_start = 0.2;
uniform float rim_amount = 0.32;
uniform float fog_bias = 1.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_local_y;

void vertex() {
	vec3 wbase = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float hmask = smoothstep(height_sway_start, height_sway_start + 3.2, VERTEX.y);
	float phase = wbase.x * 0.37 + wbase.z * 0.53 + VERTEX.y * 0.28;
	float gust = sin(TIME * sway_speed + phase) * 0.65 + sin(TIME * sway_speed * 2.1 + phase * 1.6) * 0.35;
	VERTEX.x += gust * sway_strength * hmask;
	VERTEX.z += cos(TIME * sway_speed * 0.85 + phase) * sway_strength * 0.55 * hmask;
	v_local_y = VERTEX.y;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	vec3 view_dir = normalize(cam_pos - v_world_pos);
	float n = fw_value_noise(v_world_pos.xz * 0.85 + vec2(v_world_pos.y * 0.4, 0.0));
	float h_grad = clamp(v_local_y * 0.14, 0.0, 1.0);
	float sun_face = clamp(dot(v_world_normal, normalize(fw_sun_dir)) * 0.5 + 0.5, 0.0, 1.0);

	vec3 col = mix(dark_color.rgb, light_color.rgb, clamp(h_grad * 0.65 + sun_face * 0.35 + (n - 0.5) * 0.12, 0.0, 1.0));
	// Warm dusk backlight rim on pine silhouettes facing the horizon sun
	float fres = pow(clamp(1.0 - max(dot(v_world_normal, view_dir), 0.0), 0.0, 1.0), 2.4);
	float back = pow(max(0.0, dot(-view_dir, normalize(fw_sun_dir))), 2.2);
	col = mix(col, rim_warm_color.rgb, clamp(fres * (0.28 + 0.72 * back) * rim_amount * fw_warm_amount, 0.0, 0.55));

	col = apply_firewatch_fog(col, v_world_pos, cam_pos, fog_bias);

	ALBEDO = col;
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
	// Subtle baked shadow floor so pine interiors feel velvety deep green, never pure black
	EMISSION = col * 0.28;
}
