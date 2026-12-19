shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// Soft window-light shaft: a tapered additive volume that fades with distance
// from the window plane, broken up by slow drifting dust motes. Used by the
// cabin's night-time volumetric light beams.

uniform float u_time = 0.0;
uniform float u_intensity = 1.0;
uniform vec4 u_color : source_color = vec4(1.0, 0.82, 0.52, 1.0);
uniform float u_dust = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	// UV.y runs from the window (0) toward the far end of the shaft (1)
	float along = clamp(UV.y, 0.0, 1.0);
	float across = abs(UV.x - 0.5) * 2.0;
	float edge = pow(clamp(1.0 - across, 0.0, 1.0), 1.25);
	float falloff = pow(clamp(1.0 - along, 0.0, 1.0), 1.5) * smoothstep(0.0, 0.06, along);
	float shaft = edge * falloff;

	float dust = 0.80 + 0.20 * vnoise(vec2(UV.x * 9.0 + u_time * 0.05, along * 6.0 - u_time * 0.09));
	float motes = pow(vnoise(vec2(UV.x * 26.0 + u_time * 0.12, along * 18.0 - u_time * 0.16)), 4.0);
	shaft *= dust + motes * 0.55 * u_dust;

	ALBEDO = u_color.rgb;
	ALPHA = clamp(shaft * u_intensity, 0.0, 0.55);
}
