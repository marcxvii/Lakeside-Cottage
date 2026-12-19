class_name MistLights
extends Node3D

## Distant warm lanterns that only shimmer across the misty water when the
## weather is "mist", giving foggy days their own quiet spectacle to walk out for.

const LANTERN_COUNT := 12

var _lanterns: Array[Dictionary] = []
var _beacon_mat: StandardMaterial3D


func _ready() -> void:
	name = "MistLights"
	_build_lanterns()


func _build_lanterns() -> void:
	var soft_tex := ProceduralTextures.create_soft_circle_texture(32)

	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo_mat.albedo_texture = soft_tex
	halo_mat.albedo_color = Color(1.0, 0.74, 0.40, 0.55)
	# Depth-tested so the far lake lanterns never bleed through the cabin roof.
	halo_mat.no_depth_test = false

	var sphere := SphereMesh.new()
	sphere.radius = 0.34
	sphere.height = 0.62
	sphere.radial_segments = 10
	sphere.rings = 5

	var halo_quad := QuadMesh.new()
	halo_quad.size = Vector2(3.4, 3.4)

	for i in range(LANTERN_COUNT):
		var t := float(i) / float(LANTERN_COUNT - 1)
		var x := lerpf(-19.0, 19.0, t) + sin(float(i) * 2.1) * 1.1
		var z := -43.0 - sin(t * PI) * 8.0 - float(i % 3) * 1.3
		var y := 7.5 + sin(float(i) * 1.7) * 2.2 + t * 3.0

		var root := Node3D.new()
		root.position = Vector3(x, y, z)
		add_child(root)

		var col := Color(1.0, 0.72, 0.38).lerp(Color(1.0, 0.86, 0.56), fmod(float(i) * 0.37, 1.0))
		var core_mat := StandardMaterial3D.new()
		core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core_mat.albedo_color = col
		core_mat.emission_enabled = true
		core_mat.emission = col
		core_mat.emission_energy_multiplier = 2.6

		var core := MeshInstance3D.new()
		core.mesh = sphere
		core.material_override = core_mat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(core)

		var halo := MeshInstance3D.new()
		halo.mesh = halo_quad
		halo.material_override = halo_mat
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(halo)

		_lanterns.append({
			"root": root,
			"base": Vector3(x, y, z),
			"phase": float(i) * 0.83,
			"amber": i % 2 == 0,
		})

	# A taller far beacon lantern anchored on one side of the foggy shore
	var beacon := Node3D.new()
	beacon.position = Vector3(-21.5, 14.5, -50.0)
	add_child(beacon)
	var beacon_sphere := SphereMesh.new()
	beacon_sphere.radius = 0.62
	beacon_sphere.height = 1.1
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mat.albedo_color = Color(1.0, 0.84, 0.52)
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(1.0, 0.78, 0.42)
	_beacon_mat.emission_energy_multiplier = 3.2
	var beacon_mesh := MeshInstance3D.new()
	beacon_mesh.mesh = beacon_sphere
	beacon_mesh.material_override = _beacon_mat
	beacon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(beacon_mesh)
	var beacon_halo := MeshInstance3D.new()
	var big_halo_quad := QuadMesh.new()
	big_halo_quad.size = Vector2(7.5, 7.5)
	beacon_halo.mesh = big_halo_quad
	beacon_halo.material_override = halo_mat
	beacon_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(beacon_halo)

	visible = false


func update_mist_lights(_dt: float, elapsed: float, active: bool) -> void:
	if visible != active:
		visible = active
	if not active:
		return
	for entry: Dictionary in _lanterns:
		var root: Node3D = entry["root"]
		var base: Vector3 = entry["base"]
		var phase := float(entry["phase"])
		var bob := sin(elapsed * 0.55 + phase) * 0.35
		var drift := sin(elapsed * 0.19 + phase * 0.5) * 0.45
		root.position = Vector3(base.x + drift, base.y + bob, base.z)
	if _beacon_mat:
		_beacon_mat.emission_energy_multiplier = 2.6 + 0.9 * (0.5 + 0.5 * sin(elapsed * 1.4))
