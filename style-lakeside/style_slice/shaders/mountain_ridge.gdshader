shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

#include "res://style_slice/shaders/firewatch_fog.gdshaderinc"

uniform vec3 ridge_color : source_color = vec3(0.165, 0.243, 0.298);
uniform vec3 ridge_top_color : source_color = vec3(0.290, 0.400, 0.471);
uniform vec3 warm_rim_color : source_color = vec3(0.878, 0.545, 0.369);
uniform float layer_blend : hint_range(0.0, 1.0) = 0.5;
uniform float ridge_min_y = 0.0;
uniform float ridge_max_y = 26.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	vec3 view_dir = normalize(v_world_pos - cam_pos);
	float h = smoothstep(ridge_min_y, ridge_max_y, v_world_pos.y);
	// Soft atmospheric gradient up each ridge silhouette
	vec3 base_col = mix(ridge_top_color, ridge_color, smoothstep(0.12, 0.95, h));
	// Gentle warm rim glow along sun-facing horizon side only
	float sun_align = pow(max(0.0, dot(view_dir, normalize(fw_sun_dir))), 2.2);
	float rim = sun_align * smoothstep(0.25, 0.98, h) * fw_warm_amount * (0.28 + 0.45 * layer_blend);
	vec3 col = mix(base_col, warm_rim_color, clamp(rim, 0.0, 0.65));
	// Blend slightly into horizon cold/warm mist
	col = mix(col, fw_fog_mid, (1.0 - h) * 0.42 * layer_blend);
	col = mix(col, fw_fog_warm, (1.0 - h) * sun_align * 0.45 * fw_warm_amount * layer_blend);
	ALBEDO = col;
}
