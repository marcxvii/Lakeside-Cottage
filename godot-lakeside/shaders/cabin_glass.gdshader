shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

// Refract only a fraction of the opaque background so water and particles
// remain visible in the transparent pass. Rain beads are drawn afterwards.
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;

void fragment() {
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 ray = refract(-VIEW, NORMAL, 0.67);
	vec2 shift = (ray.xy + VIEW.xy) * vec2(1.0, -1.0) * 0.009;
	ALBEDO = vec3(0.012, 0.024, 0.032);
	EMISSION = texture(scene, SCREEN_UV + shift).rgb * (1.0 - grazing);
	ROUGHNESS = 0.105;
	SPECULAR = 0.65;
	ALPHA = 0.105 + 0.44 * grazing;
}
