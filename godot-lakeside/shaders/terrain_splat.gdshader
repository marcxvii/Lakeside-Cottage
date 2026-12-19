shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// v0.28 4-layer terrain splat: grass / dirt / sand / rock, height-blended with macro variation,
// detail normals, snow accumulation on up-facing surfaces and rain wetness + SSR puddles.

uniform sampler2D u_grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_grass_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D u_grass_height : hint_default_black, filter_linear_mipmap, repeat_enable;

uniform sampler2D u_dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_dirt_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D u_dirt_height : hint_default_black, filter_linear_mipmap, repeat_enable;

uniform sampler2D u_sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_sand_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D u_sand_height : hint_default_black, filter_linear_mipmap, repeat_enable;

uniform sampler2D u_rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_rock_rough : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D u_rock_height : hint_default_black, filter_linear_mipmap, repeat_enable;

uniform sampler2D u_snow_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_snow_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D u_snow_rough : hint_default_white, filter_linear_mipmap, repeat_enable;

uniform vec4 u_grass_tint : source_color = vec4(1.0);
uniform vec4 u_dirt_tint : source_color = vec4(1.0);
uniform vec4 u_sand_tint : source_color = vec4(1.0);
uniform vec4 u_rock_tint : source_color = vec4(1.0);

uniform float u_grass_tile = 0.30;
uniform float u_dirt_tile = 0.26;
uniform float u_sand_tile = 0.22;
uniform float u_rock_tile = 0.14;
uniform float u_snow_tile = 0.20;
uniform float u_water_level = -0.55;
uniform float u_wetness = 0.0;
uniform float u_snow = 0.0;
uniform float u_height_blend = 1.0;
uniform float u_normal_strength = 1.1;
uniform vec4 u_footprints[16];
uniform float u_footprint_count = 0.0;
uniform float u_footprint_fade = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec2 uvg = wp * u_grass_tile;
	vec2 uvd = wp * u_dirt_tile + vec2(0.37, 0.11);
	vec2 uvs = wp * u_sand_tile + vec2(0.13, 0.57);
	vec2 uvr = wp * u_rock_tile + vec2(0.61, 0.29);

	float macro = fbm3(wp * 0.045);
	float patch_n = fbm3(wp * 0.085 + vec2(11.3, 4.7));
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);
	float y = v_world_pos.y;

	// Slope + height driven base weights (sand hugs the shoreline, rock takes over steep hillsides)
	float sand_w = 1.0 - smoothstep(u_water_level + 0.12, u_water_level + 0.52 + (patch_n - 0.5) * 0.35, y);
	float rock_w = smoothstep(0.20, 0.46, slope + (patch_n - 0.5) * 0.14);
	float dirt_w = smoothstep(0.40, 0.68, patch_n + (macro - 0.5) * 0.38) * (1.0 - sand_w) * (1.0 - rock_w);
	float grass_w = max(0.0, 1.0 - sand_w - rock_w - dirt_w);

	// Height-map transition: layer height breaks up the seams between textures
	float hg = texture(u_grass_height, uvg).r;
	float hd = texture(u_dirt_height, uvd).r;
	float hs = texture(u_sand_height, uvs).r;
	float hr = texture(u_rock_height, uvr).r;
	grass_w *= mix(1.0, 0.35 + hg * 1.6, u_height_blend);
	dirt_w *= mix(1.0, 0.35 + hd * 1.6, u_height_blend);
	sand_w *= mix(1.0, 0.35 + hs * 1.6, u_height_blend);
	rock_w *= mix(1.0, 0.35 + hr * 1.6, u_height_blend);
	float total = max(1e-4, grass_w + dirt_w + sand_w + rock_w);
	grass_w /= total;
	dirt_w /= total;
	sand_w /= total;
	rock_w /= total;

	// Albedo with a rotated second sample on grass/sand to hide tiling
	vec3 cg = texture(u_grass_albedo, uvg).rgb;
	vec3 cg2 = texture(u_grass_albedo, vec2(uvg.y, -uvg.x) * 0.63 + vec2(0.21, 0.43)).rgb;
	cg = mix(cg, cg2, 0.35) * u_grass_tint.rgb;
	vec3 cs = texture(u_sand_albedo, uvs).rgb;
	vec3 cs2 = texture(u_sand_albedo, vec2(uvs.y, -uvs.x) * 0.57 + vec2(0.31, 0.73)).rgb;
	cs = mix(cs, cs2, 0.30) * u_sand_tint.rgb;
	vec3 cd = texture(u_dirt_albedo, uvd).rgb * u_dirt_tint.rgb;
	vec3 cr = texture(u_rock_albedo, uvr).rgb * u_rock_tint.rgb;

	vec3 albedo = cg * grass_w + cd * dirt_w + cs * sand_w + cr * rock_w;
	float rough = texture(u_grass_rough, uvg).r * grass_w
		+ texture(u_dirt_rough, uvd).r * dirt_w
		+ texture(u_sand_rough, uvs).r * sand_w
		+ texture(u_rock_rough, uvr).r * rock_w;

	// Tangent-space detail normals blended per layer, then applied in world space
	vec3 ng = texture(u_grass_normal, uvg).xyz * 2.0 - 1.0;
	vec3 nd = texture(u_dirt_normal, uvd).xyz * 2.0 - 1.0;
	vec3 ns = texture(u_sand_normal, uvs).xyz * 2.0 - 1.0;
	vec3 nr = texture(u_rock_normal, uvr).xyz * 2.0 - 1.0;
	vec3 nt = ng * grass_w + nd * dirt_w + ns * sand_w + nr * rock_w;
	// Fine high-frequency grain from the dominant layer
	float detail_w = grass_w + sand_w * 0.8 + dirt_w * 0.6;
	vec3 n_detail = texture(u_dirt_normal, wp * 1.15 + vec2(0.7, 0.2)).xyz * 2.0 - 1.0;
	nt += n_detail * detail_w * 0.35;

	// Macro colour variation breaks up large-scale repetition
	albedo *= mix(0.80, 1.18, macro);

	// Snow accumulation on up-facing surfaces (fades out at the waterline)
	float snow_w = 0.0;
	if (u_snow > 0.001) {
		float up = smoothstep(0.42, 0.80, v_world_normal.y);
		float sn = fbm3(wp * 0.11 + vec2(3.1, 8.4));
		snow_w = clamp(up * u_snow * (0.65 + 0.55 * sn) * smoothstep(u_water_level + 0.05, u_water_level + 0.55, y), 0.0, 1.0);
		vec2 uv_sn = wp * u_snow_tile;
		vec3 csnow = texture(u_snow_albedo, uv_sn).rgb;
		vec3 nsnow = texture(u_snow_normal, uv_sn).xyz * 2.0 - 1.0;
		float rsnow = texture(u_snow_rough, uv_sn).r;
		albedo = mix(albedo, csnow, snow_w);
		rough = mix(rough, rsnow, snow_w);
		nt = mix(nt, nsnow, snow_w);
	}
	float snow_press = 0.0;
	if (snow_w > 0.2 && u_footprint_count > 0.5) {
		float press = 0.0;
		for (int i = 0; i < 16; i++) {
			if (float(i) >= u_footprint_count) {
				break;
			}
			vec4 fp = u_footprints[i];
			vec2 d = wp - fp.xy;
			float c = cos(fp.w);
			float s = sin(fp.w);
			vec2 l = vec2(c * d.x - s * d.y, s * d.x + c * d.y);
			float shape = 1.0 - smoothstep(0.75, 1.15, length(vec2(l.x / 0.075, l.y / 0.15)));
			press = max(press, shape * u_footprint_fade);
		}
		snow_press = press * snow_w;
		albedo = mix(albedo, albedo * vec3(0.72, 0.78, 0.88), snow_press);
		rough = mix(rough, 0.55, snow_press);
	}

	// Rain wetness + wet shoreline band + SSR puddles on flat ground.
	// u_wetness is a persistent dampness value: puddles need active rain (or
	// recent rain) while the darkened, glossy damp film lingers as it dries.
	float shore_wet = smoothstep(u_water_level + 0.30, u_water_level - 0.02, y);
	float wet = clamp(max(u_wetness, shore_wet * 0.9), 0.0, 1.0) * (1.0 - snow_w * 0.75);
	float wet_patch = 0.78 + 0.22 * fbm3(wp * 0.21 + vec2(1.7, 6.3));
	albedo *= mix(1.0, 0.56, wet * wet_patch);
	rough = mix(rough, 0.20, wet * 0.88);

	float flat_mask = 1.0 - smoothstep(0.03, 0.09, slope);
	float pn = fbm3(wp * 0.28 + vec2(5.7, 2.3));
	float puddle = smoothstep(0.52, 0.66, pn) * smoothstep(0.45, 0.85, u_wetness) * flat_mask * (1.0 - snow_w);
	puddle *= smoothstep(u_water_level + 0.25, u_water_level + 0.70, y);
	albedo = mix(albedo, vec3(0.045, 0.055, 0.07), puddle * 0.86);
	rough = mix(rough, 0.025, puddle);

	vec3 wn = normalize(v_world_normal + vec3(nt.x, 0.0, nt.y) * u_normal_strength * mix(1.0, 0.25, puddle));
	wn = normalize(mix(wn, vec3(0.0, 1.0, 0.0), puddle * 0.85));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.02, 1.0);
	METALLIC = 0.0;
	SPECULAR = mix(0.45, 0.88, puddle);
}
