shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Photorealistic High-Rise Skyscraper Facade + 2.5D Parallax Interior Mapping Shader
// Supports 3 architectural facade styles:
//   0 = Sleek Glass Curtain-Wall Skyscraper (Manhattan / CBD illuminated offices & luxury towers)
//   1 = Waterfront Residential Glass Tower with Balcony Slabs (SF Bay / Hudson luxury residences)
//   2 = Classic NYC Limestone / Art-Deco / Brick High-Rise

uniform sampler2D u_albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D u_normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D u_rough_tex : repeat_enable, filter_linear_mipmap_anisotropic;

uniform int u_facade_style : hint_range(0, 2) = 0;
uniform vec4 u_wall_tint : source_color = vec4(0.32, 0.42, 0.56, 1.0);
uniform float u_uv_scale = 0.20;
uniform float u_floor_height = 3.0;
uniform float u_bay_width = 2.0;
uniform float u_win_width_ratio = 0.78;
uniform float u_win_height_ratio = 0.74;
uniform float u_lit_chance : hint_range(0.0, 1.0) = 0.72;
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

vec3 sample_env_reflection(vec3 refl_dir, float night_f, float rain_f) {
	float up = clamp(refl_dir.y * 0.5 + 0.5, 0.0, 1.0);
	// Day sky: bright azure top -> crisp sunlit horizon
	vec3 day_top = vec3(0.24, 0.54, 0.88);
	vec3 day_hor = vec3(0.76, 0.88, 0.98);
	vec3 day_sky = mix(day_hor, day_top, pow(up, 0.75));
	// Sunset/dusk band (warm coral/peach horizon like blue hour)
	float dusk_weight = sin(clamp(night_f, 0.0, 1.0) * 3.14159);
	vec3 dusk_hor = vec3(0.95, 0.52, 0.36);
	vec3 dusk_top = vec3(0.16, 0.24, 0.48);
	vec3 dusk_sky = mix(dusk_hor, dusk_top, pow(up, 0.65));
	// Deep city night sky
	vec3 night_top = vec3(0.04, 0.08, 0.17);
	vec3 night_hor = vec3(0.16, 0.22, 0.36);
	vec3 night_sky = mix(night_hor, night_top, pow(up, 0.7));

	vec3 sky = mix(day_sky, night_sky, night_f);
	sky = mix(sky, dusk_sky, dusk_weight * 0.62);

	// Subtle reflected neighboring skyscrapers & cloud streaks in the glass!
	float cloud_band = smoothstep(0.45, 0.78, sin(refl_dir.x * 5.0 + refl_dir.z * 3.5) * 0.5 + 0.5) * smoothstep(0.42, 0.68, up) * (1.0 - night_f * 0.75);
	sky += vec3(0.22, 0.25, 0.28) * cloud_band * (1.0 - rain_f * 0.6);

	// Lower hemisphere reflects water / city lights
	if (refl_dir.y < 0.0) {
		float down_f = clamp(-refl_dir.y * 2.4, 0.0, 1.0);
		vec3 water_day = vec3(0.14, 0.34, 0.52);
		vec3 city_night = vec3(0.22, 0.16, 0.12);
		sky = mix(sky, mix(water_day, city_night, night_f), down_f * 0.82);
	}
	return sky * mix(1.0, 0.68, rain_f * 0.65);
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

	vec3 wall_albedo = texture(u_albedo_tex, tex_uv).rgb * u_wall_tint.rgb;
	vec3 wall_nor = texture(u_normal_tex, tex_uv).rgb;
	float wall_rough = texture(u_rough_tex, tex_uv).r;

	float rain = clamp(u_rain_intensity, 0.0, 1.0);
	float streak = hash21(vec2(floor(wall_uv.x * 4.0), 11.0));
	float rain_sheen = rain * (0.45 + 0.45 * streak);
	wall_albedo *= mix(1.0, 0.76, rain * 0.65);
	wall_rough = mix(clamp(wall_rough * 0.85 + 0.12, 0.25, 0.92), 0.18, rain_sheen);

	if (is_roof) {
		ALBEDO = wall_albedo * 0.65;
		NORMAL_MAP = wall_nor;
		NORMAL_MAP_DEPTH = 0.75;
		ROUGHNESS = mix(wall_rough, 0.16, rain * 0.8);
		METALLIC = 0.12;
		SPECULAR = 0.68;
	} else {
		// Floor & bay coordinates
		vec2 cell_coord = vec2(wall_uv.x / u_bay_width, wall_uv.y / u_floor_height);
		vec2 cell_id = floor(cell_coord);
		vec2 cell_uv = fract(cell_coord);

		// Every 14th floor on tall glass towers is a louvered mechanical sky-floor
		bool is_mech_floor = (u_facade_style == 0) && (mod(abs(cell_id.y) + floor(u_seed_offset), 14.0) < 0.5) && (v_world_pos.y > 14.0);

		// Determine window bounds based on architectural style
		float w_ratio = u_win_width_ratio;
		float h_ratio = u_win_height_ratio;
		float wy_bot = 0.14;
		if (u_facade_style == 0) {
			// Sleek modern glass curtain wall: wide continuous ribbon glazing
			w_ratio = clamp(max(u_win_width_ratio, 0.86), 0.78, 0.94);
			h_ratio = clamp(max(u_win_height_ratio, 0.76), 0.68, 0.86);
			wy_bot = 0.10;
		} else if (u_facade_style == 1) {
			// Waterfront residential tower: bright balcony slab at bottom + panoramic glass
			w_ratio = 0.84;
			h_ratio = 0.74;
			wy_bot = 0.18;
		} else {
			// Classic NYC limestone / brick tower: vertical recessed windows
			w_ratio = clamp(u_win_width_ratio, 0.46, 0.64);
			h_ratio = clamp(u_win_height_ratio, 0.52, 0.66);
			wy_bot = 0.20;
		}

		float wx_pad = (1.0 - w_ratio) * 0.5;
		float wy_top = wy_bot + h_ratio;

		bool in_frame = cell_uv.x > (wx_pad - 0.03) && cell_uv.x < (1.0 - wx_pad + 0.03)
					 && cell_uv.y > (wy_bot - 0.03) && cell_uv.y < (wy_top + 0.03)
					 && v_world_pos.y > 0.5 && !is_mech_floor;
		bool in_glass = cell_uv.x > wx_pad && cell_uv.x < (1.0 - wx_pad)
					 && cell_uv.y > wy_bot && cell_uv.y < wy_top
					 && v_world_pos.y > 0.5 && !is_mech_floor;

		if (is_mech_floor) {
			// Dark brushed metal louvered mechanical floor with faint maintenance glow
			float louver = 0.55 + 0.45 * sin(cell_uv.y * 55.0);
			ALBEDO = vec3(0.08, 0.11, 0.15) * louver;
			EMISSION = vec3(0.18, 0.28, 0.42) * u_night_factor * 0.12;
			ROUGHNESS = 0.35;
			METALLIC = 0.65;
			SPECULAR = 0.72;
		} else if (!in_frame) {
			// Structural spandrel / column / balcony slab
			if (u_facade_style == 0) {
				// Anodized dark titanium-blue aluminum curtain-wall spandrel
				float band_sheen = smoothstep(0.0, 0.12, cell_uv.y) * smoothstep(1.0, 0.88, cell_uv.y);
				vec3 spandrel = mix(u_wall_tint.rgb * 0.52, u_wall_tint.rgb * 0.82, band_sheen);
				ALBEDO = spandrel;
				ROUGHNESS = mix(0.24, 0.12, rain);
				METALLIC = 0.72;
				SPECULAR = 0.85;
			} else if (u_facade_style == 1) {
				// Crisp white-silver architectural balcony slab ledge + aluminum dividers
				bool is_slab = cell_uv.y < wy_bot - 0.02;
				ALBEDO = is_slab ? vec3(0.74, 0.78, 0.84) : (u_wall_tint.rgb * 0.65);
				ROUGHNESS = is_slab ? 0.36 : 0.28;
				METALLIC = is_slab ? 0.32 : 0.62;
				SPECULAR = 0.78;
			} else {
				// Classic limestone / brick facade with subtle horizontal cornice line
				float slab_band = smoothstep(0.06, 0.0, cell_uv.y) + smoothstep(0.94, 1.0, cell_uv.y);
				ALBEDO = wall_albedo * mix(1.0, 0.80, clamp(slab_band, 0.0, 1.0));
				NORMAL_MAP = wall_nor;
				NORMAL_MAP_DEPTH = 0.85;
				ROUGHNESS = wall_rough;
				METALLIC = 0.06;
				SPECULAR = 0.55;
			}
		} else if (!in_glass) {
			// Crisp architectural dark bronze / anodized aluminum mullion frame
			ALBEDO = vec3(0.07, 0.09, 0.13);
			ROUGHNESS = mix(0.32, 0.16, rain);
			METALLIC = 0.72;
			SPECULAR = 0.82;
		} else {
			// Normalized [0, 1] UV inside window pane
			vec2 win_uv = vec2(
				(cell_uv.x - wx_pad) / w_ratio,
				(cell_uv.y - wy_bot) / h_ratio
			);

			// Fine vertical & transom mullions (sleeker on glass towers)
			float m_thick = (u_facade_style == 2) ? 0.028 : 0.016;
			bool is_mullion = abs(win_uv.x - 0.5) < m_thick
						   || (u_facade_style == 0 && (abs(win_uv.x - 0.25) < 0.010 || abs(win_uv.x - 0.75) < 0.010))
						   || (u_facade_style == 2 && abs(win_uv.y - 0.72) < 0.022);

			if (is_mullion) {
				ALBEDO = vec3(0.06, 0.08, 0.12);
				ROUGHNESS = 0.26;
				METALLIC = 0.75;
				SPECULAR = 0.82;
			} else {
				// 2.5D Parallax Interior Mapping (ray-box intersection in room space)
				vec3 view_world = normalize(v_world_pos - CAMERA_POSITION_WORLD);
				vec3 v_tan = vec3(
					dot(view_world, tangent_x),
					dot(view_world, tangent_y),
					dot(view_world, -wn)
				);
				v_tan.z = max(abs(v_tan.z), 0.14);

				vec2 p0 = win_uv * 2.0 - 1.0;
				float room_depth = (u_facade_style == 0) ? 1.65 : 1.35;
				vec2 inv_xy = 1.0 / (abs(v_tan.xy) + vec2(0.0001));
				float t_x = v_tan.x >= 0.0 ? (1.0 - p0.x) * inv_xy.x : (1.0 + p0.x) * inv_xy.x;
				float t_y = v_tan.y >= 0.0 ? (1.0 - p0.y) * inv_xy.y : (1.0 + p0.y) * inv_xy.y;
				float t_z = room_depth / v_tan.z;
				float t_hit = min(min(t_x, t_y), t_z);
				vec3 hit = vec3(p0, 0.0) + v_tan * t_hit;

				// Coherent multi-bay suite grouping (offices/penthouses span 2-3 bays on the same floor!)
				float suite_span = (u_facade_style == 0) ? 3.0 : 2.0;
				vec2 suite_id = vec2(floor(cell_id.x / suite_span), cell_id.y);
				vec2 room_seed_vec = mix(cell_id, suite_id, 0.65) + vec2(u_seed_offset * 13.7, u_seed_offset * 5.3);
				float r_suite = hash21(suite_id + vec2(u_seed_offset * 7.1, u_seed_offset * 3.9));
				float r_cell = hash21(cell_id + vec2(u_seed_offset * 17.3, u_seed_offset * 9.1));
				float r_occ = mix(r_suite, r_cell, 0.35);
				float r_col = hash21(room_seed_vec + vec2(19.1, 7.3));
				float r_curtain = hash21(cell_id + vec2(3.7, 41.9) + vec2(u_seed_offset));
				float is_lit = step(1.0 - u_lit_chance, r_occ);

				// Rich high-rise interior lighting color palette (warm penthouse gold, crisp office white, cozy amber, cool studio cyan)
				vec3 room_tint = vec3(1.00, 0.84, 0.56); // warm luxury living room
				if (u_facade_style == 0) {
					if (r_col > 0.72) {
						room_tint = vec3(0.86, 0.94, 1.00); // crisp modern office white
					} else if (r_col > 0.52) {
						room_tint = vec3(1.00, 0.92, 0.76); // bright warm-white conference floor
					} else if (r_col > 0.30) {
						room_tint = vec3(1.00, 0.76, 0.44); // golden executive lounge
					} else if (r_col > 0.14) {
						room_tint = vec3(0.66, 0.88, 1.00); // cool architectural cyan studio
					} else {
						room_tint = vec3(1.00, 0.62, 0.34); // deep sunset amber
					}
				} else {
					if (r_col > 0.78) {
						room_tint = vec3(0.74, 0.90, 1.00); // cool TV / study glow
					} else if (r_col > 0.55) {
						room_tint = vec3(1.00, 0.70, 0.38); // warm amber lamp
					} else if (r_col > 0.32) {
						room_tint = vec3(1.00, 0.91, 0.74); // warm cream living room
					}
				}

				// Realistic 3D interior shading: recessed LED ceiling strips + desk/furniture silhouettes + depth falloff
				float depth_shade = clamp(1.0 - (hit.z / room_depth) * 0.36, 0.50, 1.0);
				// Office recessed ceiling light strips (bright white bars on ceiling!)
				float ceil_mask = smoothstep(0.84, 0.98, hit.y);
				float ceil_strips = 0.5 + 0.5 * sin(hit.x * 9.5 + hit.z * 6.0);
				float ceiling_glow = ceil_mask * mix(0.65, 1.55, ceil_strips);
				float wall_grad = mix(0.62, 1.08, clamp(hit.y * 0.5 + 0.5, 0.0, 1.0));

				// Interior furniture / office partition / plant silhouette on lower third
				float furn = 1.0;
				if (hit.y < -0.18) {
					float f_pat = fract(hit.x * 2.4 + r_cell * 6.0);
					if (hit.z > room_depth * 0.82 && f_pat < 0.42) {
						furn = 0.48;
					} else if (hit.y < -0.58) {
						furn = 0.62;
					}
				}

				vec3 interior_col = room_tint * (wall_grad * depth_shade * furn + ceiling_glow * 0.95);

				// Sheer blinds / partial curtains for lifelike apartment variety
				float blind_drop = (r_curtain > 0.64) ? (0.32 + (r_curtain - 0.64) * 0.95) : 0.0;
				if (win_uv.y > (1.0 - blind_drop)) {
					float slat = 0.78 + 0.22 * sin(win_uv.y * 74.0);
					interior_col *= 0.58 * slat;
				} else if (u_facade_style != 0 && r_curtain < 0.24 && (win_uv.x < 0.20 || win_uv.x > 0.80)) {
					interior_col *= 0.55;
				}

				// Subtle lively flicker on a few TV/studio rooms
				float flicker = (r_col > 0.86) ? (0.93 + 0.07 * sin(TIME * 3.4 + r_occ * 30.0)) : 1.0;

				// Crisp physical glass sky & water reflection (makes daytime towers look gleaming & transparent!)
				vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
				vec3 refl_dir = reflect(-view_dir, wn);
				float ndotv = clamp(dot(view_dir, wn), 0.0, 1.0);
				float fresnel = 0.08 + 0.92 * pow(1.0 - ndotv, 3.0);
				vec3 env_refl = sample_env_reflection(refl_dir, u_night_factor, rain);

				// Glass base tint (sleek blue-teal for modern glass towers, deeper smoke for classic)
				vec3 glass_base = (u_facade_style == 0) ? vec3(0.08, 0.16, 0.26)
								: ((u_facade_style == 1) ? vec3(0.09, 0.19, 0.27) : vec3(0.06, 0.09, 0.14));
				vec3 reflective_glass = mix(glass_base, env_refl, clamp(fresnel * 0.82 + (1.0 - u_night_factor) * 0.36, 0.12, 0.92));

				// Bright, crystal-clear lit windows at dusk/night, subtle warm interior peek during daytime
				float lit_strength = is_lit * mix(0.28, 1.85, u_night_factor) * flicker * (0.76 + 0.42 * r_cell);
				// Faint unlit room depth reflection so unlit windows never look like dead black rectangles
				vec3 unlit_hint = mix(vec3(0.05, 0.08, 0.14), vec3(0.12, 0.16, 0.22), wall_grad) * (1.0 - u_night_factor * 0.4);

				ALBEDO = mix(reflective_glass + unlit_hint * 0.25, interior_col * 0.55 + reflective_glass * 0.35, is_lit * 0.65);
				EMISSION = interior_col * lit_strength + env_refl * (1.0 - u_night_factor) * fresnel * 0.22;
				ROUGHNESS = mix(0.05, 0.02, rain);
				METALLIC = (u_facade_style == 2) ? 0.22 : 0.42;
				SPECULAR = 0.96;
			}
		}
	}
}
