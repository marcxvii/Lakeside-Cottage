extends Node3D

signal stage_changed(stage: Stage)
enum Stage { RUIN, CLEARED, SEALED, POWERED, FURNISHED, LIT_INHABITED }

var stage := Stage.RUIN
var fuse_installed := false
var breaker_on := false
var painted_walls := 0
var remaining := 0
var grime := 0.0
var missing := ""
var lever: Node3D
var indicator := StandardMaterial3D.new()
var before: Image
var busy := false
var folder := "user://screenshots"
var last_pair := ""

const BEFORE_IMAGE_NAME := "cottage_before.png"


func before_image_path() -> String:
	return ProjectSettings.globalize_path(folder).path_join(BEFORE_IMAGE_NAME)


func load_persisted_before() -> bool:
	var path := before_image_path()
	if not FileAccess.file_exists(path):
		return false
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return false
	before = img
	return true


func persist_before(img: Image) -> void:
	if img == null or img.is_empty():
		return
	var dir := ProjectSettings.globalize_path(folder)
	if DirAccess.make_dir_recursive_absolute(dir) == OK:
		img.save_png(dir.path_join(BEFORE_IMAGE_NAME))


func delete_persisted_before() -> void:
	var path := before_image_path()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

func refresh(trash: int, ratio: float, spots: Array, walls: int) -> void:
	remaining = trash
	grime = ratio
	painted_walls = walls
	missing = ""
	fuse_installed = false
	for spot in spots:
		var done: bool = spot.step == spot.fixed.size()
		if spot.id == "install_fuse":
			fuse_installed = done
		elif not done and missing.is_empty():
			missing = spot.label
	var next := Stage.RUIN
	if remaining == 0 and grime >= CleaningDecal.CHAIN_RATIO:
		next = Stage.CLEARED
		if missing.is_empty():
			next = Stage.POWERED if breaker_on and fuse_installed else Stage.SEALED
	if next < stage:
		_set_stage(next)
	while stage < next:
		_set_stage(stage + 1)

func _set_stage(value: Stage) -> void:
	stage = value
	stage_changed.emit(stage)

func build(repairs: Node3D) -> void:
	position = Vector3(2.08, 1.78, 2.51)
	rotation.y = PI
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color("#334744")
	enamel.roughness = 0.42
	var grip := StandardMaterial3D.new()
	grip.albedo_color = Color("#ed7731")
	repairs._piece(self, Vector3.ZERO, Vector3(0.32, 0.48, 0.09), enamel)
	repairs._piece(self, Vector3(0, 0, 0.055), Vector3(0.16, 0.30, 0.04), repairs.steel)
	for x in [-0.126, 0.126]:
		for y in [-0.203, 0.203]:
			repairs._piece(self, Vector3(x, y, 0.047), Vector3(0.018, 0.018, 0.012), repairs.steel)
	indicator.emission_enabled = true
	_set_indicator(false)
	repairs._piece(self, Vector3(0, 0.192, 0.05), Vector3(0.09, 0.029, 0.015), indicator)
	lever = Node3D.new()
	add_child(lever)
	lever.position.z = 0.08
	lever.rotation.x = 0.82
	for x in [-0.064, 0.064]:
		repairs._piece(lever, Vector3(x, 0.075, 0), Vector3(0.018, 0.15, 0.024), repairs.steel)
	repairs._piece(lever, Vector3(0, 0.15, 0), Vector3(0.235, 0.055, 0.055), grip)

func _set_indicator(on: bool) -> void:
	indicator.emission = Color("#5affad") if on else Color("#ff4c19")
	indicator.albedo_color = indicator.emission
	indicator.emission_energy_multiplier = 2.0

func aimed(camera: Camera3D) -> bool:
	var origin := to_local(camera.global_position)
	var ray := global_basis.inverse() * -camera.global_basis.z
	if ray.z >= -0.001 or origin.z < 0 or origin.z > -2.6 * ray.z:
		return false
	var hit := origin - ray * (origin.z / ray.z)
	return absf(hit.x) <= 0.20 and absf(hit.y) <= 0.28

func pull() -> bool:
	if not fuse_installed or breaker_on:
		return false
	breaker_on = true
	create_tween().tween_property(lever, "rotation:x", PI - 0.82, 0.16)
	_set_indicator(true)
	return true

func hint() -> String:
	if not fuse_installed:
		return "缺保险丝，拿修补锤修好电箱"
	if not breaker_on:
		return "拉闸通电"
	if remaining > 0 or grime < CleaningDecal.CHAIN_RATIO:
		return "已通电，垃圾还剩 %d 件，擦洗进度 %d%%/90%%" % [remaining, int(grime * 100)]
	if not missing.is_empty():
		return "已通电，还需" + missing
	return "拍下修好的木屋（已刷 %d 面墙）" % painted_walls

# A one-shot viewport shares the cabin world without the player's CanvasLayers.
func snapshot() -> Image:
	busy = true
	var view := SubViewport.new()
	view.size = Vector2i(1600, 900)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.msaa_3d = get_viewport().msaa_3d
	add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.fov = 74
	var settings := CameraAttributesPractical.new()
	settings.exposure_multiplier = 1.75
	camera.attributes = settings
	camera.global_transform = get_parent().global_transform * Transform3D(Basis.from_euler(Vector3(-0.25, 1.08, 0)), Vector3(2.86, 2.13, 0.85))
	camera.set_cull_mask_value(19, false)
	await RenderingServer.frame_post_draw
	var result := view.get_texture().get_image()
	view.queue_free()
	busy = false
	return result

func deliver() -> bool:
	if stage < Stage.POWERED or busy or before == null:
		return false
	var path := ProjectSettings.globalize_path(folder)
	if DirAccess.make_dir_recursive_absolute(path) != OK:
		return false
	var prefix := path.path_join("cottage_%s_%s" % [Time.get_datetime_string_from_system().replace(":", "-"), ResourceUID.create_id()])
	var after := await snapshot()
	if after == null or before.save_png(prefix + "_before.png") != OK or after.save_png(prefix + "_after.png") != OK:
		return false
	last_pair = prefix
	return true
