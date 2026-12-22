class_name StylePalette
extends RefCounted

# Locked Firewatch / The Long Dark palette (literal Color constants for GDScript 2.0 safety)
const SKY_COLD := Color(0.180, 0.278, 0.365, 1.0)         # #2E475D
const MOUNTAIN_FAR := Color(0.290, 0.400, 0.471, 1.0)     # #4A6678
const MOUNTAIN_NEAR := Color(0.165, 0.243, 0.298, 1.0)    # #2A3E4C
const DUSK_WARM := Color(0.878, 0.545, 0.369, 1.0)        # #E08B5E
const PINE_DEEP := Color(0.118, 0.196, 0.176, 1.0)        # #1E322D
const FOREST_DARK := Color(0.176, 0.290, 0.243, 1.0)      # #2D4A3E
const DIRT_PATH := Color(0.353, 0.302, 0.263, 1.0)        # #5A4D43
const SHORE_ROCK := Color(0.431, 0.408, 0.373, 1.0)       # #6E685F
const LAKE_BLUE := Color(0.141, 0.243, 0.302, 1.0)        # #243E4D
const CABIN_WALNUT := Color(0.420, 0.306, 0.216, 1.0)     # #6B4E37
const FLOOR_OAK := Color(0.561, 0.420, 0.294, 1.0)        # #8F6B4B
const WALL_CREAM := Color(0.867, 0.827, 0.761, 1.0)       # #DDD3C2
const AMBER_WARM := Color(1.000, 0.698, 0.349, 1.0)       # #FFB259

# Test wall renovation paint cycle colors
const PAINT_WARM_WHITE := Color(0.867, 0.827, 0.761, 1.0) # #DDD3C2
const PAINT_SAGE := Color(0.784, 0.827, 0.773, 1.0)       # #C8D3C5
const PAINT_LAKE_MIST := Color(0.545, 0.627, 0.678, 1.0)  # #8BA0AD

static func get_presets() -> Array[Dictionary]:
	return [
		{
			"id": "dusk",
			"name": "黄昏霞光",
			"sky_zenith": SKY_COLD,
			"sky_mid": MOUNTAIN_FAR,
			"sky_horizon": DUSK_WARM,
			"sky_nadir": LAKE_BLUE,
			"fog_cold": SKY_COLD,
			"fog_mid": MOUNTAIN_FAR,
			"fog_warm": DUSK_WARM,
			"warm_amount": 0.86,
			"fog_strength": 1.0,
			"cloud_opacity": 0.28,
			"star_amount": 0.0,
			"sun_dir": Vector3(-0.56, 0.14, -0.82).normalized(),
			"sun_color": Color(1.00, 0.72, 0.48, 1.0),
			"sun_energy": 1.55,
			"ambient_color": Color(0.36, 0.46, 0.56, 1.0),
			"ambient_energy": 0.94,
			"mountain_near": MOUNTAIN_NEAR,
			"mountain_far": MOUNTAIN_FAR,
			"lake_shallow": Color(0.26, 0.40, 0.48, 1.0),
			"lake_deep": Color(0.16, 0.27, 0.34, 1.0),
			"porch_energy": 2.6,
			"window_glow_energy": 0.95,
			"cabin_reflect": 0.92,
			"dust_alpha": 0.26,
			"firefly_amount": 0.45,
			"exposure": 1.00,
		},
		{
			"id": "morning_mist",
			"name": "清晨薄雾",
			"sky_zenith": Color(0.220, 0.355, 0.455, 1.0),
			"sky_mid": Color(0.410, 0.530, 0.595, 1.0),
			"sky_horizon": Color(0.685, 0.770, 0.815, 1.0),
			"sky_nadir": Color(0.180, 0.295, 0.360, 1.0),
			"fog_cold": Color(0.320, 0.445, 0.525, 1.0),
			"fog_mid": Color(0.515, 0.635, 0.695, 1.0),
			"fog_warm": Color(0.840, 0.835, 0.785, 1.0),
			"warm_amount": 0.28,
			"fog_strength": 1.22,
			"cloud_opacity": 0.34,
			"star_amount": 0.0,
			"sun_dir": Vector3(0.46, 0.34, -0.82).normalized(),
			"sun_color": Color(0.92, 0.96, 1.00, 1.0),
			"sun_energy": 1.42,
			"ambient_color": Color(0.44, 0.54, 0.61, 1.0),
			"ambient_energy": 0.86,
			"mountain_near": Color(0.235, 0.345, 0.405, 1.0),
			"mountain_far": Color(0.445, 0.560, 0.625, 1.0),
			"lake_shallow": Color(0.31, 0.46, 0.53, 1.0),
			"lake_deep": Color(0.18, 0.30, 0.37, 1.0),
			"porch_energy": 1.15,
			"window_glow_energy": 0.42,
			"cabin_reflect": 0.24,
			"dust_alpha": 0.28,
			"firefly_amount": 0.0,
			"exposure": 0.98,
		},
		{
			"id": "blue_night",
			"name": "蓝调暮夜",
			"sky_zenith": Color(0.068, 0.118, 0.182, 1.0),
			"sky_mid": Color(0.125, 0.205, 0.295, 1.0),
			"sky_horizon": Color(0.235, 0.335, 0.430, 1.0),
			"sky_nadir": Color(0.055, 0.105, 0.155, 1.0),
			"fog_cold": Color(0.088, 0.145, 0.215, 1.0),
			"fog_mid": Color(0.145, 0.230, 0.320, 1.0),
			"fog_warm": Color(0.285, 0.355, 0.435, 1.0),
			"warm_amount": 0.12,
			"fog_strength": 1.10,
			"cloud_opacity": 0.16,
			"star_amount": 0.92,
			"sun_dir": Vector3(0.32, 0.28, -0.90).normalized(),
			"sun_color": Color(0.58, 0.74, 0.96, 1.0),
			"sun_energy": 0.78,
			"ambient_color": Color(0.20, 0.31, 0.43, 1.0),
			"ambient_energy": 0.72,
			"mountain_near": Color(0.11, 0.17, 0.24, 1.0),
			"mountain_far": Color(0.19, 0.29, 0.39, 1.0),
			"lake_shallow": Color(0.13, 0.23, 0.31, 1.0),
			"lake_deep": Color(0.08, 0.15, 0.23, 1.0),
			"porch_energy": 3.5,
			"window_glow_energy": 1.32,
			"cabin_reflect": 1.35,
			"dust_alpha": 0.18,
			"firefly_amount": 0.95,
			"exposure": 1.06,
		},
	]
