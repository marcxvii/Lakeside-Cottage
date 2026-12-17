shader_type spatial;
render_mode depth_draw_opaque, cull_back, specular_schlick_ggx;

// High-Altitude Metropolis Street Grid + Harbor Water Shader (viewed from 42m Penthouse!)
// Renders glowing Manhattan avenues, traffic light streams, lit rooftop blocks below your tower,
// seamlessly transitioning into shimmering dark harbor water toward the Bay Bridge horizon.

uniform float u_night_factor : hint_range(0.0, 1.0) = 0.85;
uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.35;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = v_world_pos.xz;
	float dist = length(xz);

	// Waterfront shoreline curves gracefully north (-Z) ~54m out from the penthouse tower
	float shore_z = -52.0 + sin(xz.x * 0.045) * 6.5;
	float water_mask = smoothstep(shore_z + 4.0, shore_z - 5.0, xz.y);

	// === 1. METROPOLIS STREET GRID & GLOWING AVENUES ===
	float block_size = 18.0;
	vec2 grid = xz / block_size;
	vec2 cell_id = floor(grid);
	vec2 cell_uv = fract(grid);

	float road_w = 0.20;
	bool is_road_x = cell_uv.x < road_w || cell_uv.x > (1.0 - road_w * 0.35);
	bool is_road_z = cell_uv.y < road_w || cell_uv.y > (1.0 - road_w * 0.35);
	bool is_road = is_road_x || is_road_z;

	// Wet urban asphalt & sunlit city concrete blocks
	vec3 day_block = mix(vec3(0.36, 0.38, 0.42), vec3(0.48, 0.46, 0.44), hash21(cell_id));
	vec3 night_block = vec3(0.05, 0.06, 0.09);
	vec3 day_road = vec3(0.20, 0.22, 0.25);
	vec3 night_road = vec3(0.03, 0.04, 0.06);

	vec3 city_albedo = is_road ? mix(day_road, night_road, u_night_factor) : mix(day_block, night_block, u_night_factor);
	vec3 city_emit = vec3(0.0);

	if (is_road) {
		// Warm golden sodium streetlamps along avenue edges
		float lamp_z = smoothstep(0.18, 0.0, abs(fract(xz.y * 0.14) - 0.5)) * smoothstep(0.08, 0.0, abs(cell_uv.x - road_w));
		float lamp_x = smoothstep(0.18, 0.0, abs(fract(xz.x * 0.14) - 0.5)) * smoothstep(0.08, 0.0, abs(cell_uv.y - road_w));
		float lamps = clamp(lamp_z + lamp_x, 0.0, 1.0);
		city_emit += vec3(1.0, 0.78, 0.42) * lamps * (0.45 + 1.45 * u_night_factor);

		// Moving warm-white headlights & ruby-red taillights streaming down avenues!
		if (cell_uv.x < road_w) {
			float lane_w = smoothstep(0.032, 0.0, abs(cell_uv.x - road_w * 0.32));
			float lane_r = smoothstep(0.032, 0.0, abs(cell_uv.x - road_w * 0.68));
			float flow_w = smoothstep(0.65, 0.96, sin(xz.y * 0.45 - TIME * 2.8 + cell_id.x * 5.0));
			float flow_r = smoothstep(0.65, 0.96, sin(xz.y * 0.45 + TIME * 2.4 + cell_id.x * 9.0));
			city_emit += vec3(1.0, 0.92, 0.72) * lane_w * flow_w * (0.25 + 1.65 * u_night_factor);
			city_emit += vec3(1.0, 0.22, 0.14) * lane_r * flow_r * (0.25 + 1.85 * u_night_factor);
		}
		if (cell_uv.y < road_w) {
			float lane_w2 = smoothstep(0.032, 0.0, abs(cell_uv.y - road_w * 0.32));
			float lane_r2 = smoothstep(0.032, 0.0, abs(cell_uv.y - road_w * 0.68));
			float flow_w2 = smoothstep(0.65, 0.96, sin(xz.x * 0.42 - TIME * 2.5 + cell_id.y * 7.0));
			float flow_r2 = smoothstep(0.65, 0.96, sin(xz.x * 0.42 + TIME * 2.1 + cell_id.y * 3.0));
			city_emit += vec3(1.0, 0.90, 0.68) * lane_w2 * flow_w2 * (0.25 + 1.55 * u_night_factor);
			city_emit += vec3(1.0, 0.24, 0.16) * lane_r2 * flow_r2 * (0.25 + 1.75 * u_night_factor);
		}
		// Wet asphalt neon reflection sheen
		city_emit += vec3(0.28, 0.22, 0.16) * u_rain_intensity * u_night_factor * 0.35;
	} else {
		// Subtle warm plaza / window-spill glow around city blocks
		float edge_glow = smoothstep(0.32, 0.20, min(cell_uv.x, cell_uv.y));
		float r_blk = hash21(cell_id + vec2(3.1, 7.7));
		vec3 blk_col = r_blk > 0.5 ? vec3(1.0, 0.76, 0.42) : vec3(0.56, 0.80, 1.0);
		city_emit += blk_col * edge_glow * (0.15 + 0.55 * r_blk) * u_night_factor;
	}

	// Glowing waterfront boardwalk promenade right along the shoreline!
	float promenade = smoothstep(2.6, 0.0, abs(xz.y - shore_z));
	float prom_lamps = 0.55 + 0.45 * sin(xz.x * 1.4);
	city_emit += vec3(1.0, 0.80, 0.46) * promenade * prom_lamps * (0.3 + 1.7 * u_night_factor);

	// === 2. SHIMMERING HARBOR / BAY WATER ===
	float wave = sin(xz.x * 0.35 + TIME * 0.9) * cos(xz.y * 0.42 - TIME * 0.7);
	vec3 water_day = vec3(0.11, 0.30, 0.48) + vec3(0.03, 0.05, 0.06) * wave;
	vec3 water_night = vec3(0.02, 0.05, 0.10) + vec3(0.01, 0.02, 0.03) * wave;
	vec3 water_albedo = mix(water_day, water_night, u_night_factor);

	// Shimmering vertical light columns reflected on the harbor water from the skyline & Bay Bridge!
	float refl_streak = pow(max(0.0, sin(xz.x * 0.48) * 0.5 + 0.5), 4.0) * (0.55 + 0.45 * sin(xz.y * 1.8 - TIME * 2.2));
	vec3 water_emit = mix(vec3(1.0, 0.78, 0.42), vec3(0.76, 0.88, 1.0), sin(xz.x * 0.15) * 0.5 + 0.5)
		* refl_streak * u_night_factor * 0.42;

	// Blend city & harbor cleanly
	ALBEDO = mix(city_albedo, water_albedo, water_mask);
	EMISSION = mix(city_emit, water_emit, water_mask) * smoothstep(125.0, 88.0, dist);
	ROUGHNESS = mix(mix(0.62, 0.18, u_rain_intensity), 0.10, water_mask);
	METALLIC = mix(0.08, 0.32, water_mask);
	SPECULAR = mix(0.55, 0.92, water_mask);
}
