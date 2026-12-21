extends Node3D

## Local dimensions follow Cabin._build_stage1_walls_and_roof.
const COLORS := {
	"warm_gray": ["暖灰", Color("#95877d")],
	"ivory": ["暖白", Color("#fff4dd")],
	"sand": ["浅米", Color("#e3cda8")],
	"ash": ["淡木", Color("#d5a777")],
	"sage": ["鼠尾草绿", Color("#91aa96")],
}
signal strip_finished(index: int, color: String)

const DURATION := 0.55
var shade := "warm_gray"
var strips: Array[Dictionary] = []
var finished := {}
var wall_mat: Material = null
var _preview_clock := 0.0
var _preview_mat: StandardMaterial3D = null

func _clear_strips() -> void:
	for child: Node in get_children():
		child.queue_free()
	strips.clear()
	finished.clear()


func build_for_cabin() -> void:
	_clear_strips()
	# Each wall faces inward along its local +Z.
	for side in [-1, 1]:
		var wall := _wall(Vector3(side * 3.12, Cabin.FLOOR_Y, 0), -side * PI / 2)
		for x in range(-2, 3):
			_add(wall, x, 1.0, [[0, 2.9]])
	var south := _wall(Vector3(0, Cabin.FLOOR_Y, 2.52), PI)
	for side in [-1, 1]:
		for x in [1.29, 2.51]:
			_add(south, side * x, 1.22, [[0, 2.9]])
	_add(south, 0, 1.36, [[2.28, 2.9]])
	var north := _wall(Vector3(0, Cabin.FLOOR_Y, -2.52), 0)
	for i in range(6):
		var x := (i - 2.5) * 1.04
		var parts := [[0, 0.46], [2.62, 2.9]]
		if i == 0 or i == 5:
			parts.append([0.46, 2.62, 0.21 * signf(x), 0.62])
		_add(north, x, 1.04, parts)


func build_for_shed() -> void:
	_clear_strips()
	# Node sits at the shed centre; the three timber walls face inward.
	var west := _wall(Vector3(-2.43, 0, 0), PI / 2)
	for z: float in [-1.75, -0.58, 0.58, 1.75]:
		_add(west, z, 1.18, [[0, 2.8]])
	var east := _wall(Vector3(2.43, 0, 0), -PI / 2)
	for z: float in [-1.75, -0.58, 0.58, 1.75]:
		_add(east, z, 1.18, [[0, 2.8]])
	var back := _wall(Vector3(0, 0, -2.40), 0)
	for x: float in [-1.8, -0.6, 0.6, 1.8]:
		_add(back, x, 1.18, [[0, 2.8]])


func all_painted() -> bool:
	if strips.is_empty():
		return false
	for strip: Dictionary in strips:
		if str(strip.color) == "":
			return false
	return true


func get_saved_colors() -> Array[String]:
	var out: Array[String] = []
	for strip: Dictionary in strips:
		out.append(str(strip.color))
	return out


func apply_saved_colors(colors: Array) -> void:
	for i in range(strips.size()):
		var strip: Dictionary = strips[i]
		var c := str(colors[i]) if i < colors.size() else ""
		if c != "" and not COLORS.has(c):
			c = ""
		strip.color = c
		strip.pending = ""
		strip.progress = 0.0
		var base: Node3D = strip.base
		var wet: Node3D = strip.wet
		wet.hide()
		if c == "":
			base.hide()
		else:
			var dry := _paint_material(c)
			dry.roughness = 0.64
			for face: MeshInstance3D in base.get_children():
				face.material_override = dry
			base.show()
	finished.clear()
	for strip: Dictionary in strips:
		var wall: Node3D = strip.base.get_parent()
		if finished.has(wall):
			continue
		var wall_done := true
		for other: Dictionary in strips:
			if other.base.get_parent() == wall and str(other.color) == "":
				wall_done = false
				break
		if wall_done:
			finished[wall] = true

func _wall(pos: Vector3, angle: float) -> Node3D:
	var wall := Node3D.new()
	add_child(wall)
	wall.position = pos
	wall.rotation.y = angle
	return wall

func _add(wall: Node3D, x: float, width: float, parts: Array) -> void:
	var base := Node3D.new()
	wall.add_child(base)
	base.position = Vector3(x, 0, 0.003)
	for part: Array in parts:
		var face := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(part[3] if part.size() > 2 else width, part[1] - part[0])
		face.mesh = quad
		face.position = Vector3(part[2] if part.size() > 2 else 0, (part[0] + part[1]) / 2.0, 0)
		face.layers |= 1 << Cabin.DECAL_SURFACE_LAYER_BIT
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		base.add_child(face)
	base.hide()
	var wet := base.duplicate() as Node3D
	wall.add_child(wet)
	wet.position.z = 0.005
	var preview := base.duplicate() as Node3D
	wall.add_child(preview)
	preview.position.z = 0.004
	preview.hide()
	strips.append({"base": base, "wet": wet, "preview": preview, "color": "", "pending": "", "progress": 0.0})


func update_aim_preview(aimed_strip: Dictionary, dt: float) -> void:
	_preview_clock += dt
	if _preview_mat == null:
		_preview_mat = StandardMaterial3D.new()
		_preview_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_preview_mat.roughness = 0.55
		_preview_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_preview_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var col: Color = COLORS[shade][1]
	var pulse := 0.22 + 0.05 * sin(_preview_clock * 5.0)
	_preview_mat.albedo_color = Color(col.r, col.g, col.b, pulse)
	for strip: Dictionary in strips:
		var preview: Node3D = strip.get("preview", null)
		if preview == null:
			continue
		var show_it: bool = (not aimed_strip.is_empty()) and is_same(strip, aimed_strip) and str(strip.color) != shade and float(strip.progress) <= 0.001
		preview.visible = show_it
		if show_it:
			for face: MeshInstance3D in preview.get_children():
				face.material_override = _preview_mat

func aimed(origin: Vector3, direction: Vector3) -> Dictionary:
	for strip in strips:
		var base: Node3D = strip.base
		var local := base.to_local(origin)
		var ray := base.global_basis.inverse() * direction
		if ray.z >= -0.001 or local.z <= 0 or local.z > -3.0 * ray.z:
			continue
		var hit := local - ray * (local.z / ray.z)
		for face: MeshInstance3D in base.get_children():
			var size: Vector2 = face.mesh.size
			if Rect2(Vector2(face.position.x, face.position.y) - size / 2, size).has_point(Vector2(hit.x, hit.y)):
				return strip
	return {}

func _paint_material(shade_id: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLORS[shade_id][1]
	var src: Material = wall_mat
	if src == null:
		src = get_parent()._wall_mat
	if src is StandardMaterial3D:
		var sm := src as StandardMaterial3D
		mat.albedo_texture = sm.albedo_texture
		mat.normal_texture = sm.normal_texture
	mat.roughness = 0.26
	mat.normal_enabled = true
	mat.normal_scale = 0.28
	mat.uv1_scale = Vector3.ONE * 0.42
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	return mat


func roll(strip: Dictionary, dt: float) -> bool:
	if strip.color == shade and strip.pending.is_empty():
		return false
	if strip.color == shade or strip.pending != shade:
		strip.progress = 0.0
		strip.pending = "" if strip.color == shade else shade
		strip.wet.hide()
		if strip.color == shade:
			return false
		var mat := _paint_material(shade)
		for face in strip.wet.get_children():
			face.material_override = mat
	strip.progress = minf(1, strip.progress + dt / DURATION)
	strip.wet.show()
	# Grow only within solid spans, skipping the glass between sill and lintel.
	for face in strip.wet.get_children():
		var original: MeshInstance3D = strip.base.get_child(face.get_index())
		var height: float = original.mesh.size.y
		var bottom := original.position.y - height / 2
		var amount: float = strip.progress
		if strip.wet.get_child_count() == 3:
			amount = clampf((strip.progress * Cabin.WALL_H - bottom) / height, 0, 1)
		elif strip.wet.get_child_count() == 2:
			# Window-only strips skip the empty distance across the glass.
			var offset := 0.0 if bottom < 0.01 else 0.46
			amount = clampf((strip.progress * 0.74 - offset) / height, 0, 1)
		face.visible = amount > 0
		face.scale.y = maxf(0.001, amount)
		face.position.y = bottom + height * amount / 2
	if strip.progress < 1:
		return false
	strip.color = shade
	var finished_index := strips.find(strip)
	if finished_index >= 0:
		strip_finished.emit(finished_index, shade)
	strip.progress = 0.0
	strip.pending = ""
	strip.wet.hide()
	strip.base.show()
	var dry: StandardMaterial3D = strip.wet.get_child(0).material_override
	for face in strip.base.get_children():
		face.material_override = dry
	create_tween().tween_property(dry, "roughness", 0.64, 1.4)
	var wall: Node3D = strip.base.get_parent()
	if finished.has(wall):
		return false
	for other in strips:
		if other.base.get_parent() == wall and other.color == "":
			return false
	finished[wall] = true
	return true
