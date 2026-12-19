shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Projected sunlight pool on the floor: a soft warm oval with faint window
// mullion bars (derived from the sun-screen texture) drifting with the dust.
// The mesh is a single quad laid just above the plank floor and its
// visibility/intensity follows the cabin's sunlit-window state.

uniform sampler2D sun_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform vec4 u_color : source_color = vec4(1.0, 0.84, 0.58, 1.0);
uniform float u_intensity = 0.0;
uniform float u_bars = 0.55;
uniform float u_time = 0.0;

void fragment() {
	vec2 uv = UV;
	float edge_x = smoothstep(0.0, 0.14, uv.x) * (1.0 - smoothstep(0.86, 1.0, uv.x));
	float edge_y = smoothstep(0.0, 0.18, uv.y) * (1.0 - smoothstep(0.82, 1.0, uv.y));
	float pool = edge_x * edge_y;
	// Soft mullion shadows across the pool where the window bars block the sun
	float bars = sin(uv.x * 3.14159 * 4.0);
	bars = mix(1.0, smoothstep(0.10, 0.42, abs(bars)), u_bars);
	float dust = texture(sun_tex, uv * vec2(1.4, 1.0) + vec2(u_time * 0.004, 0.0)).r;
	pool *= bars * (0.86 + 0.14 * dust);
	ALBEDO = u_color.rgb;
	ALPHA = clamp(pool * u_intensity, 0.0, 0.5);
}
