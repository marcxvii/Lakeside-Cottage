class_name CharacterMaterials
extends RefCounted

## Maps the named surfaces exported from tools/build_characters.py onto the shared
## PBR finish materials. Vertex colour RGB carries the painted tint and alpha
## stores short-range occlusion baked in Blender.

const FINISHES := {
	# kind: [texture, repeat, grain, relief, finish, matte, metal, emission, sheen, fuzz, ao]
	"Skin":     ["", 1.0, 0.0, 0.0, 0.0, 0.56, 0.0, 0.0, 0.14, 0.06, 1.0],
	"Nail":     ["", 1.0, 0.0, 0.0, 0.0, 0.32, 0.0, 0.0, 0.20, 0.0, 0.6],
	"Sleeve":   ["fabric", 5.0, 0.46, 0.42, 0.55, 0.9, 0.0, 0.0, 0.05, 0.0, 1.0],
	"Coat":     ["fabric", 4.2, 0.44, 0.42, 0.55, 0.9, 0.0, 0.0, 0.05, 0.0, 1.0],
	"Cloak":    ["fabric", 5.0, 0.46, 0.45, 0.55, 0.92, 0.0, 0.0, 0.06, 0.0, 1.0],
	"Trousers": ["fabric", 4.5, 0.40, 0.35, 0.50, 0.9, 0.0, 0.0, 0.04, 0.0, 1.0],
	"Scarf":    ["fabric", 6.5, 0.50, 0.50, 0.60, 0.92, 0.0, 0.0, 0.14, 0.04, 1.0],
	"Beanie":   ["fabric", 8.0, 0.55, 0.50, 0.60, 0.92, 0.0, 0.0, 0.14, 0.04, 1.0],
	"Shirt":    ["fabric", 6.0, 0.42, 0.35, 0.55, 0.88, 0.0, 0.0, 0.04, 0.0, 1.0],
	"Cuff":     ["fabric", 9.0, 0.58, 0.55, 0.65, 0.94, 0.0, 0.0, 0.08, 0.0, 1.0],
	"Wool":     ["fabric", 4.0, 0.55, 0.55, 0.60, 0.95, 0.0, 0.0, 0.16, 0.05, 1.0],
	"Leather":  ["fabric", 3.2, 0.22, 0.25, 0.45, 0.6, 0.0, 0.0, 0.08, 0.0, 1.0],
	"Boots":    ["fabric", 3.6, 0.28, 0.30, 0.50, 0.56, 0.0, 0.0, 0.10, 0.0, 1.0],
	"Soles":    ["", 1.0, 0.0, 0.0, 0.0, 0.86, 0.0, 0.0, 0.0, 0.0, 1.0],
	"Horn":     ["", 1.0, 0.0, 0.0, 0.0, 0.42, 0.0, 0.0, 0.26, 0.0, 0.7],
	"Brass":    ["brushed_metal", 6.0, 0.32, 0.25, 0.45, 0.34, 0.88, 0.0, 0.1, 0.0, 1.0],
	"Lamp":     ["", 1.0, 0.0, 0.0, 0.0, 0.3, 0.0, 2.3, 0.0, 0.0, 0.5],
	"Bark":     ["bark", 4.0, 0.62, 0.6, 0.55, 0.92, 0.0, 0.0, 0.0, 0.0, 1.0],
	"Fur":      ["fabric", 15.0, 0.24, 0.0, 0.0, 0.88, 0.0, 0.0, 0.34, 0.14, 1.0],
	"Eye":      ["", 1.0, 0.0, 0.0, 0.0, 0.14, 0.0, 0.08, 0.45, 0.0, 0.4],
	"Pupil":    ["", 1.0, 0.0, 0.0, 0.0, 0.08, 0.0, 0.0, 0.55, 0.0, 0.3],
	"Whisker":  ["", 1.0, 0.0, 0.0, 0.0, 0.7, 0.0, 0.0, 0.3, 0.0, 1.0],
}

static var _cache: Dictionary = {}


static func material_for(kind: String) -> Material:
	if _cache.has(kind):
		return _cache[kind] as Material
	if not FINISHES.has(kind):
		kind = "Skin"
	var spec: Array = FINISHES[kind]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/character.gdshader")
	var bundle := ProceduralTextures.get_bundle()
	var key := str(spec[0])
	if not key.is_empty() and bundle.has(key):
		mat.set_shader_parameter("grain", bundle[key])
		mat.set_shader_parameter("use_grain", float(spec[2]) > 0.0)
	if not key.is_empty() and bundle.has(key + "_normal") and float(spec[3]) > 0.0:
		mat.set_shader_parameter("relief", bundle[key + "_normal"])
		mat.set_shader_parameter("use_relief", true)
	if not key.is_empty() and bundle.has(key + "_rough") and float(spec[4]) > 0.0:
		mat.set_shader_parameter("finish_map", bundle[key + "_rough"])
		mat.set_shader_parameter("use_finish", true)
	mat.set_shader_parameter("repeat_rate", spec[1])
	mat.set_shader_parameter("grain_strength", spec[2])
	mat.set_shader_parameter("relief_depth", spec[3])
	mat.set_shader_parameter("matte", spec[5])
	mat.set_shader_parameter("metal", spec[6])
	mat.set_shader_parameter("emission", spec[7])
	mat.set_shader_parameter("sheen", spec[8])
	mat.set_shader_parameter("fuzz", spec[9])
	mat.set_shader_parameter("ao_strength", spec[10])
	_cache[kind] = mat
	return mat


static func apply(root: Node, overrides: Dictionary = {}) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			var kind := src.resource_name if src else ""
			if overrides.has(kind):
				kind = str(overrides[kind])
			mi.set_surface_override_material(i, material_for(kind))


static func disable_shadows(root: Node) -> void:
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func find_skeleton(root: Node) -> Skeleton3D:
	for node in root.find_children("*", "Skeleton3D", true, false):
		return node as Skeleton3D
	return null
