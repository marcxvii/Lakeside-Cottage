class_name FishingSystem
extends Node3D

## Relaxing, zero-barrier waterfront fishing system.
## Walk near any lake, stream, bay, or city river and press [E] to cast a bobber.

signal fish_bite_started()
signal fish_caught(fish_def: Dictionary)
signal fishing_cancelled(reason: String)

var is_fishing: bool = false
var is_biting: bool = false

var _bobber_root: Node3D
var _ripple_mesh: MeshInstance3D
var _ripple_mat: StandardMaterial3D
var _line_mesh: MeshInstance3D

var _cast_origin: Vector3 = Vector3.ZERO
var _bobber_pos: Vector3 = Vector3.ZERO
var _bite_countdown: float = 0.0
var _bite_window: float = 0.0
var _anim_t: float = 0.0
var _current_biome_id: String = "lakeside"
var _is_night: bool = false
var _current_weather: String = "clear"


func _ready() -> void:
	name = "FishingSystem"
	_build_bobber()


func _build_bobber() -> void:
	_bobber_root = Node3D.new()
	_bobber_root.name = "FishingBobber"
	_bobber_root.visible = false
	add_child(_bobber_root)

	var top_mat := StandardMaterial3D.new()
	top_mat.albedo_color = Color.hex(0xe8523fff)
	top_mat.roughness = 0.35
	top_mat.emission_enabled = true
	top_mat.emission = Color.hex(0xff6b4aff)
	top_mat.emission_energy_multiplier = 0.45

	var bot_mat := StandardMaterial3D.new()
	bot_mat.albedo_color = Color.hex(0xf5f2e8ff)
	bot_mat.roughness = 0.4

	var sp_top := SphereMesh.new()
	sp_top.radius = 0.075
	sp_top.height = 0.14
	var top_mi := MeshInstance3D.new()
	top_mi.mesh = sp_top
	top_mi.material_override = top_mat
	top_mi.position.y = 0.06
	_bobber_root.add_child(top_mi)

	var sp_bot := SphereMesh.new()
	sp_bot.radius = 0.068
	sp_bot.height = 0.12
	var bot_mi := MeshInstance3D.new()
	bot_mi.mesh = sp_bot
	bot_mi.material_override = bot_mat
	bot_mi.position.y = -0.02
	_bobber_root.add_child(bot_mi)

	var stem := CylinderMesh.new()
	stem.top_radius = 0.008
	stem.bottom_radius = 0.012
	stem.height = 0.22
	var stem_mi := MeshInstance3D.new()
	stem_mi.mesh = stem
	stem_mi.material_override = top_mat
	stem_mi.position.y = 0.17
	_bobber_root.add_child(stem_mi)

	# Expanding water ripple ring
	var torus := TorusMesh.new()
	torus.inner_radius = 0.16
	torus.outer_radius = 0.22
	torus.rings = 24
	torus.ring_segments = 6

	_ripple_mat = StandardMaterial3D.new()
	_ripple_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ripple_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ripple_mat.albedo_color = Color(0.92, 0.98, 1.0, 0.55)

	_ripple_mesh = MeshInstance3D.new()
	_ripple_mesh.mesh = torus
	_ripple_mesh.material_override = _ripple_mat
	_ripple_mesh.scale = Vector3(1.0, 0.12, 1.0)
	_ripple_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bobber_root.add_child(_ripple_mesh)

	# Subtle fishing line rod preview cylinder
	var line_cyl := CylinderMesh.new()
	line_cyl.top_radius = 0.006
	line_cyl.bottom_radius = 0.006
	line_cyl.height = 1.0
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color(0.95, 0.95, 0.92, 0.72)
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_mesh = MeshInstance3D.new()
	_line_mesh.mesh = line_cyl
	_line_mesh.material_override = line_mat
	_line_mesh.visible = false
	_line_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line_mesh)


## Returns a valid water point in front of the player if they are near shoreline/stream, else Vector3.INF
func find_cast_target(player_pos: Vector3, forward: Vector3, terrain: TerrainLake) -> Vector3:
	if terrain == null:
		return Vector3.INF
	var flat_fwd := Vector3(forward.x, 0.0, forward.z)
	if flat_fwd.length_squared() < 0.01:
		return Vector3.INF
	flat_fwd = flat_fwd.normalized()

	for dist: float in [2.6, 3.8, 5.0, 6.2]:
		var probe := player_pos + flat_fwd * dist
		if terrain.is_water_blocked(probe.x, probe.z):
			return Vector3(probe.x, TerrainLake.WATER_LEVEL + 0.02, probe.z)
	return Vector3.INF


func start_cast(player_pos: Vector3, water_target: Vector3, biome_id: String, is_night: bool, weather: String = "clear") -> void:
	is_fishing = true
	is_biting = false
	_cast_origin = player_pos
	_bobber_pos = water_target
	_current_biome_id = biome_id
	_is_night = is_night
	_current_weather = weather
	if CozyJournal.is_rainy_weather(weather):
		_bite_countdown = randf_range(2.0, 4.4)
	elif weather == "mist":
		_bite_countdown = randf_range(2.6, 5.2)
	else:
		_bite_countdown = randf_range(3.2, 6.8)
	_bite_window = 0.0
	_anim_t = 0.0

	_bobber_root.global_position = _bobber_pos
	_bobber_root.visible = true
	_line_mesh.visible = true


func reel_in() -> bool:
	if not is_fishing:
		return false
	if is_biting:
		var caught := CozyJournal.roll_fish_for_biome(_current_biome_id, _is_night, _current_weather)
		_stop_fishing()
		fish_caught.emit(caught)
		return true
	_stop_fishing()
	fishing_cancelled.emit("已收起鱼竿")
	return false


func cancel(reason: String = "") -> void:
	if not is_fishing:
		return
	_stop_fishing()
	if not reason.is_empty():
		fishing_cancelled.emit(reason)


func _stop_fishing() -> void:
	is_fishing = false
	is_biting = false
	_bobber_root.visible = false
	_line_mesh.visible = false


func update_fishing(dt: float, player_pos: Vector3, camera_pos: Vector3, camera_fwd: Vector3) -> void:
	if not is_fishing:
		return
	_anim_t += dt

	# Cancel gently if player walks away
	if Vector2(player_pos.x - _cast_origin.x, player_pos.z - _cast_origin.z).length() > 3.2:
		cancel("离开岸边，鱼竿已自动收起")
		return

	if not is_biting:
		_bite_countdown -= dt
		var bob_y := sin(_anim_t * 3.0) * 0.03
		_bobber_root.global_position = _bobber_pos + Vector3(0.0, bob_y, 0.0)
		var r_phase := fmod(_anim_t * 0.75, 1.0)
		var r_scale := lerpf(0.7, 2.2, r_phase)
		_ripple_mesh.scale = Vector3(r_scale, 0.12, r_scale)
		_ripple_mat.albedo_color = Color(0.92, 0.98, 1.0, (1.0 - r_phase) * 0.42)
		if _bite_countdown <= 0.0:
			is_biting = true
			_bite_window = 5.5
			fish_bite_started.emit()
	else:
		_bite_window -= dt
		var splash_y := -0.09 + absf(sin(_anim_t * 18.0)) * 0.09
		_bobber_root.global_position = _bobber_pos + Vector3(0.0, splash_y, 0.0)
		var r_phase := fmod(_anim_t * 2.8, 1.0)
		var r_scale := lerpf(0.9, 3.6, r_phase)
		_ripple_mesh.scale = Vector3(r_scale, 0.14, r_scale)
		_ripple_mat.albedo_color = Color(1.0, 0.94, 0.74, (1.0 - r_phase) * 0.85)
		if _bite_window <= 0.0:
			# Gentle retry: fish slipped away, keep waiting without punishing player
			is_biting = false
			_bite_countdown = randf_range(3.0, 5.5)

	# Update line from right-hand anchor to bobber
	var hand_pos := camera_pos + camera_fwd * 0.75 + Vector3(0.0, -0.32, 0.0)
	var bob_top := _bobber_root.global_position + Vector3(0.0, 0.18, 0.0)
	var diff := bob_top - hand_pos
	var dist := diff.length()
	if dist > 0.1:
		_line_mesh.global_position = (hand_pos + bob_top) * 0.5
		_line_mesh.scale = Vector3(1.0, dist, 1.0)
		var up_dir := diff / dist
		var ref := Vector3.FORWARD if absf(up_dir.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
		var x_axis := ref.cross(up_dir).normalized()
		var z_axis := up_dir.cross(x_axis).normalized()
		_line_mesh.global_basis = Basis(x_axis, up_dir, z_axis)
