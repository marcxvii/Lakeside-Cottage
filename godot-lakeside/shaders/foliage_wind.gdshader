shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D u_albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform bool u_use_texture = false;
uniform float u_alpha_scissor = 0.42;
uniform bool u_sway_from_uv = false;
uniform vec4 u_base_color : source_color = vec4(0.30, 0.50, 0.32, 1.0);
uniform vec4 u_tip_color : source_color = vec4(0.48, 0.68, 0.38, 1.0);
uniform float u_wind_strength = 0.14;
uniform float u_wind_speed = 1.6;
uniform float u_sway_height_ref = 1.2;
uniform float u_roughness = 0.84;
uniform float u_backlight = 0.34;
uniform float u_fade_start = 0.0;
uniform float u_fade_end = 0.0;
// v0.28: grass card normals point up for soft even meadow lighting, plus player trample bend.
uniform float u_normal_up = 0.0;
uniform vec4 u_trample_pos = vec4(0.0, 0.0, 0.0, 0.0); // xyz world pos, w = radius (0 disables)
uniform float u_trample_strength = 0.0;

varying float v_height_t;
varying vec4 v_inst_color;

void vertex() {
	v_inst_color = COLOR;
	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = u_sway_from_uv ? clamp(1.0 - UV.y, 0.0, 1.2) : clamp(VERTEX.y / max(u_sway_height_ref, 0.05), 0.0, 1.4);
	v_height_t = clamp(h, 0.0, 1.0);

	// Smooth camera-distance shrink fade for dense meadow grass (zero popping & low overdraw)
	if (u_fade_end > u_fade_start) {
		float cam_dist = distance(CAMERA_POSITION_WORLD, world_origin);
		float fade = 1.0 - smoothstep(u_fade_start, u_fade_end, cam_dist);
		VERTEX *= fade;
	}

	// Smooth multi-frequency wind gust anchored at the stem/base (h = 0)
	float phase = world_origin.x * 0.45 + world_origin.z * 0.38 + TIME * u_wind_speed;
	float sway_x = (sin(phase) + 0.45 * sin(phase * 2.1 + 1.3)) * u_wind_strength * h * h;
	float sway_z = (cos(phase * 0.85 + 0.7) + 0.35 * sin(phase * 1.7)) * u_wind_strength * 0.65 * h * h;

	// Player trample: push blade tips away from the player's feet and flatten them slightly
	if (u_trample_strength > 0.001 && u_trample_pos.w > 0.001) {
		vec2 to_blade = world_origin.xz - u_trample_pos.xz;
		float d = length(to_blade);
		float push = (1.0 - smoothstep(0.0, u_trample_pos.w, d)) * u_trample_strength;
		vec2 dir = d > 0.001 ? to_blade / d : vec2(1.0, 0.0);
		sway_x += dir.x * push * 0.42 * h * h;
		sway_z += dir.y * push * 0.42 * h * h;
		VERTEX.y *= 1.0 - push * 0.38 * h;
	}

	VERTEX.x += sway_x;
	VERTEX.z += sway_z;
}

void fragment() {
	vec3 grad_col = mix(u_base_color.rgb, u_tip_color.rgb, v_height_t);
	vec3 final_col = grad_col * v_inst_color.rgb;
	if (u_use_texture) {
		// Limited mipmap LOD prevents distant alpha-scissored grass/leaves from thinning out
		vec2 tex_size = vec2(textureSize(u_albedo_tex, 0));
		vec2 texel = UV * tex_size;
		float mip = 0.5 * log2(max(dot(dFdx(texel), dFdx(texel)), dot(dFdy(texel), dFdy(texel))));
		float max_mip = max(0.0, log2(min(tex_size.x, tex_size.y)) - 3.0);
		vec4 tex = textureLod(u_albedo_tex, UV, clamp(mip, 0.0, max_mip));
		ALPHA = tex.a;
		ALPHA_SCISSOR_THRESHOLD = u_alpha_scissor;
		final_col *= tex.rgb;
	}
	ALBEDO = final_col;
	ROUGHNESS = u_roughness;
	METALLIC = 0.0;
	AO = mix(0.45, 1.0, v_height_t);
	AO_LIGHT_AFFECT = 0.65;
	BACKLIGHT = final_col * u_backlight;
	if (u_normal_up > 0.001) {
		vec3 up_view = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		NORMAL = normalize(mix(NORMAL, up_view, u_normal_up));
	}
}
