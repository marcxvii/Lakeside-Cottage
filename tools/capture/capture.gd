extends SceneTree

# Real-GPU visual capture tool for Lakeside Cottage (Godot 4.8 Forward+).
# Prefer tools/capture/capture.ps1; direct usage:
#   godot --path godot-lakeside --resolution 1280x720 --audio-driver Dummy \
#     --script tools/capture/capture.gd --quit-after 240 -- <new_absolute_dir> [--hud] [--scenario <json>]

const DEFAULT_CONFIG := {
	"biome": "rainy_rooftop",
	"houseStyle": "nyc_penthouse",
	"cabinStage": 2,
	"weather": "clear",
	"timeOfDay": 0.5,
	"gameMode": "decorate",
	"graphicsQuality": "balanced",
	"shots": [
		{"name": "01-apartment", "pos": [1.4, 42.2, -5.4], "yaw": 0.0, "pitch": 0.0},
		{"name": "02-quay-day", "pos": [1.0, 0.4, -4.2], "yaw": 0.0, "pitch": 0.16},
		{"name": "03-quay-night", "time": 0.92},
		{"name": "04-quay-rain", "weather": "rain", "rainIntensity": 0.72},
	],
}

class CaptureGame extends "res://scripts/main.gd":
	var save_override: Dictionary = {}

	func _load_save_data() -> Dictionary:
		return save_override.duplicate(true)

	func _persist_state() -> void:
		pass

	func _reset_save() -> void:
		pass

var config: Dictionary = {}
var game: CaptureGame
var output: String
var failed := false

func _initialize() -> void:
	call_deferred("run_capture")

func capture(label: String) -> void:
	for frame in range(12):
		await RenderingServer.frame_post_draw
	var path := output.path_join(label + ".png")
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(path) != OK:
		push_error("Capture failed: " + path)
		failed = true
		return
	print("CAPTURE ", path, " ", image.get_size(), " camera=", game.player.camera.global_position,
		" biome=", game.current_biome_id, " weather=", game.time_weather.weather,
		" time=", snappedf(game.time_weather.time_of_day, 0.001))

func _merge_scenario(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_error("Scenario not found: " + path)
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot read scenario: " + path)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		push_error("Scenario must be a JSON object: " + path)
		return false
	var data: Dictionary = parsed
	for key in data:
		config[key] = data[key]
	return true

func run_capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_absolute_path() or DisplayServer.get_name() == "headless":
		push_error("Use a graphical renderer and pass -- <absolute output directory>")
		quit(2)
		return
	output = args[0]
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Provide a new output directory: " + output)
		quit(2)
		return

	var scenario_path := ""
	var show_hud := false
	var quality_override := ""
	var i := 1
	while i < args.size():
		if args[i] == "--hud":
			show_hud = true
		elif args[i] == "--scenario" and i + 1 < args.size():
			scenario_path = args[i + 1]
			i += 1
		elif args[i] == "--quality" and i + 1 < args.size():
			quality_override = args[i + 1]
			i += 1
		i += 1

	config = DEFAULT_CONFIG.duplicate(true)
	if not scenario_path.is_empty() and not _merge_scenario(scenario_path):
		quit(2)
		return
	if show_hud:
		config["hud"] = true
	if not quality_override.is_empty():
		config["graphicsQuality"] = quality_override

	var shots: Array = config.get("shots", [])
	if shots.is_empty():
		push_error("Scenario has no shots: " + scenario_path)
		quit(2)
		return

	game = CaptureGame.new()
	game.save_override = {
		"biomeId": str(config.get("biome", "rainy_rooftop")),
		"houseStyle": str(config.get("houseStyle", "nyc_penthouse")),
		"cabinStage": int(config.get("cabinStage", 2)),
		"weather": str(config.get("weather", "clear")),
		"timeOfDay": float(config.get("timeOfDay", 0.5)),
		"gameMode": str(config.get("gameMode", "decorate")),
		"graphicsQuality": str(config.get("graphicsQuality", "balanced")),
	}
	root.add_child(game)
	game.hud.visible = bool(config.get("hud", false))
	game.player.set_physics_process(false)
	game.player.camera.current = true

	for idx in range(shots.size()):
		var shot: Dictionary = shots[idx]
		var label := str(shot.get("name", "shot_%02d" % (idx + 1)))
		if shot.has("biome") and str(shot["biome"]) != game.current_biome_id:
			game._apply_biome(str(shot["biome"]), false)
		if shot.has("houseStyle"):
			var style := str(shot["houseStyle"])
			if game.game_mode == "free_build":
				game._on_house_style_selected(style)
			else:
				game.cabin.set_house_style(style)
		if shot.has("quality"):
			game._apply_graphics_quality(str(shot["quality"]), false)
		if shot.has("hud"):
			game.hud.visible = bool(shot["hud"])
		if shot.has("time"):
			game.time_weather.time_of_day = float(shot["time"])
		if shot.has("weather"):
			game.time_weather.set_weather(str(shot["weather"]))
		if shot.has("rainIntensity"):
			game.time_weather._rain_intensity = float(shot["rainIntensity"])
		if shot.has("pos"):
			var p: Array = shot["pos"]
			var px := float(p[0])
			var py := float(p[1])
			var pz := float(p[2])
			if bool(shot.get("ground", false)):
				py = game.terrain.get_height_at(px, pz) + py
			game.player.reset_pose(
				Vector3(px, py, pz),
				float(shot.get("yaw", 0.0)),
				float(shot.get("pitch", 0.0))
			)
		await capture(label)

	quit(1 if failed else 0)
