shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Realistic Urban Architectural Facade + 2.5D Parallax Interior Mapping Shader
// Renders PBR concrete/brick walls with recessed window bays, mullions, glass Fresnel,
// true 3D room depth (ceiling, floor, walls, warm/cool lamps, curtains), and rain wetness.

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D u_rough_tex : repeat_enable, filter_linear_mipmap_anisotropic;

uniform vec4 u_wall_tint : source_color = vec4(0.46, 0.50, 0.56, 1.0);
uniform float u_uv_scale = 0.22;
uniform float u_floor_height = 2.85;
uniform float u_bay_width = 2.15;
uniform float u_win_width_ratio = 0.56;
uniform float u_win_height_ratio = 0.54;
uniform float u_lit_chance : hint_range(0.0, 1.0) = 0.52;
uniform float u_night_factor : hint_range(0.0, 1.0) = 0.85;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float u_seed_offset = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

void vertex() {
	v_local_pos = VERTEX;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_world_normal);
	vec3 an = abs(wn);
	bool is_roof = an.y > 0.65;

	// World-aligned architectural UV so every wall face & setback aligns cleanly
	vec2 wall_uv;
	vec3 tangent_x;
	vec3 tangent_y = vec3(0.0, 1.0, 0.0);
	if (an.x > an.z) {
		wall_uv = vec2(v_world_pos.z * sign(wn.x), v_world_pos.y);
		tangent_x = vec3(0.0, 0.0, sign(wn.x));
	} else {
		wall_uv = vec2(v_world_pos.x * sign(wn.z), v_world_pos.y);
		tangent_x = vec3(sign(wn.z), 0.0, 0.0);
	}
	vec2 tex_uv = is_roof ? (v_world_pos.xz * u_uv_scale) : (wall_uv * u_uv_scale);

	// Sample CC0 PBR facade material (concrete or brick)
	vec3 wall_albedo = texture(u_albedo_tex, tex_uv).rgb * u_wall_tint.rgb;
	vec3 wall_nor = texture(u_normal_tex, tex_uv).rgb;
	float wall_rough = texture(u_rough_tex, tex_uv).r;

	// Vertical weathering & rain-streak gloss on wet urban walls
	float rain = clamp(u_rain_intensity, 0.0, 1.0);
	float streak = hash21(vec2(floor(wall_uv.x * 3.5), 11.0));
	float rain_sheen = rain * (0.45 + 0.45 * streak);
	wall_albedo *= mix(1.0, 0.72, rain * 0.75);
	wall_rough = mix(clamp(wall_rough * 0.92 + 0.14, 0.35, 0.96), 0.24, rain_sheen);

	// Rooftops have no windows — just weathered concrete/tar with wet puddles
	if (is_roof) {
		ALBEDO = wall_albedo * 0.76;
		NORMAL_MAP = wall_nor;
		NORMAL_MAP_DEPTH = 0.85;
		ROUGHNESS = mix(wall_rough, 0.18, rain * 0.8);
		METALLIC = 0.05;
		SPECULAR = 0.65;
	} else {
		// Architectural window bay grid (skip ground-floor plinth and very top parapet)
		vec2 cell_coord = vec2(wall_uv.x / u_bay_width, wall_uv.y / u_floor_height);
		vec2 cell_id = floor(cell_coord);
		vec2 cell_uv = fract(cell_coord); // [0, 1] inside one floor x bay

		// Subtle horizontal concrete floor slab ledge line
		float slab_band = smoothstep(0.05, 0.0, cell_uv.y) + smoothstep(0.95, 1.0, cell_uv.y);
		wall_albedo *= mix(1.0, 0.78, clamp(slab_band, 0.0, 1.0));

		float wx_pad = (1.0 - u_win_width_ratio) * 0.5;
		float wy_bot = 0.22;
		float wy_top = wy_bot + u_win_height_ratio;

		bool in_frame = cell_uv.x > (wx_pad - 0.04) && cell_uv.x < (1.0 - wx_pad + 0.04)
					 && cell_uv.y > (wy_bot - 0.04) && cell_uv.y < (wy_top + 0.04)
					 && v_world_pos.y > 0.6;
		bool in_glass = cell_uv.x > wx_pad && cell_uv.x < (1.0 - wx_pad)
					 && cell_uv.y > wy_bot && cell_uv.y < wy_top
					 && v_world_pos.y > 0.6;

		if (!in_frame) {
			ALBEDO = wall_albedo;
			NORMAL_MAP = wall_nor;
			NORMAL_MAP_DEPTH = 0.90;
			ROUGHNESS = wall_rough;
			METALLIC = 0.06;
			SPECULAR = 0.55;
		} else if (!in_glass) {
			// Dark architectural window sill & recessed frame
			ALBEDO = wall_albedo * 0.36;
			ROUGHNESS = mix(0.55, 0.22, rain);
			METALLIC = 0.35;
			SPECULAR = 0.65;
		} else {
			// Normalized [0, 1] UV inside this window pane
			vec2 win_uv = vec2(
				(cell_uv.x - wx_pad) / u_win_width_ratio,
				(cell_uv.y - wy_bot) / u_win_height_ratio
			);

			// Center vertical + upper transom mullions
			bool is_mullion = abs(win_uv.x - 0.5) < 0.028 || abs(win_uv.y - 0.72) < 0.025;
			if (is_mullion) {
				ALBEDO = vec3(0.09, 0.11, 0.14);
				ROUGHNESS = 0.32;
				METALLIC = 0.55;
			} else {
				// 2.5D Parallax Interior Mapping (ray-box intersection in room space)
				vec3 view_world = normalize(v_world_pos - CAMERA_POSITION_WORLD);
				vec3 v_tan = vec3(
					dot(view_world, tangent_x),
					dot(view_world, tangent_y),
					dot(view_world, -wn)
				);
				v_tan.z = max(abs(v_tan.z), 0.12);

				// Room box in [-1, 1] x [-1, 1] x [0, depth]
				vec2 p0 = win_uv * 2.0 - 1.0;
				float room_depth = 1.35;
				vec2 inv_xy = 1.0 / (abs(v_tan.xy) + vec2(0.0001));
				float t_x = v_tan.x >= 0.0 ? (1.0 - p0.x) * inv_xy.x : (1.0 + p0.x) * inv_xy.x;
				float t_y = v_tan.y >= 0.0 ? (1.0 - p0.y) * inv_xy.y : (1.0 + p0.y) * inv_xy.y;
				float t_z = room_depth / v_tan.z;
				float t_hit = min(min(t_x, t_y), t_z);

				vec3 hit = vec3(p0, 0.0) + v_tan * t_hit;

				// Deterministic per-apartment random personality
				vec2 room_seed_vec = cell_id + vec2(u_seed_offset * 13.7, u_seed_offset * 5.3);
				float r_occ = hash21(room_seed_vec);
				float r_col = hash21(room_seed_vec + vec2(19.1, 7.3));
				float r_curtain = hash21(room_seed_vec + vec2(3.7, 41.9));
				float is_lit = step(1.0 - u_lit_chance, r_occ);

				// Cozy apartment color temperature palette
				vec3 room_tint = vec3(1.0, 0.78, 0.46); // warm tungsten living room
				if (r_col > 0.78) {
					room_tint = vec3(0.62, 0.84, 1.0); // cool study / TV glow
				} else if (r_col > 0.58) {
					room_tint = vec3(1.0, 0.64, 0.34); // deep amber bedside lamp
				} else if (r_col > 0.40) {
					room_tint = vec3(1.0, 0.90, 0.72); // warm cream kitchen
				}

				// Shade ceiling, floor, back wall & side walls inside the parallax room
				float depth_shade = clamp(1.0 - (hit.z / room_depth) * 0.42, 0.45, 1.0);
				float ceiling_glow = smoothstep(0.86, 1.0, hit.y) * smoothstep(0.65, 0.0, length(hit.xz - vec2(0.0, room_depth * 0.45)));
				float wall_grad = mix(0.68, 1.05, clamp(hit.y * 0.5 + 0.5, 0.0, 1.0));
				// Subtle interior furniture/bookshelf silhouette on lower back wall
				float furn = (hit.z > room_depth * 0.92 && hit.y < -0.25 && fract(hit.x * 2.5 + r_col * 5.0) < 0.45) ? 0.55 : 1.0;

				vec3 interior_col = room_tint * (wall_grad * depth_shade * furn + ceiling_glow * 0.85);

				// Venetian blinds / partial curtains on some windows
				float blind_drop = r_curtain > 0.55 ? (0.45 + (r_curtain - 0.55) * 0.9) : 0.0;
				if (win_uv.y > (1.0 - blind_drop)) {
					float slat = 0.72 + 0.28 * sin(win_uv.y * 68.0);
					interior_col *= 0.48 * slat;
				} else if (r_curtain < 0.28 && (win_uv.x < 0.22 || win_uv.x > 0.78)) {
					interior_col *= 0.52;
				}

				// Subtle cozy lamp life (very gentle breathing on TV/candle rooms)
				float flicker = (r_col > 0.78) ? (0.92 + 0.08 * sin(TIME * 3.8 + r_occ * 30.0)) : 1.0;

				// Glass Fresnel reflection over unlit/lit room
				vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
				float fresnel = pow(1.0 - clamp(dot(view_dir, wn), 0.0, 1.0), 3.2);
				vec3 dark_glass = mix(vec3(0.05, 0.08, 0.13), vec3(0.18, 0.26, 0.36), fresnel);

				float lit_strength = is_lit * mix(0.18, 1.45, u_night_factor) * flicker;
				ALBEDO = mix(dark_glass, interior_col * 0.42, is_lit * 0.5);
				EMISSION = interior_col * lit_strength * (0.68 + 0.45 * r_occ);
				ROUGHNESS = mix(0.08, 0.03, rain);
				METALLIC = 0.18;
				SPECULAR = 0.92;
			}
		}
	}
}
