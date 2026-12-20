class_name LakesideShowcase
extends Node3D

## Round 1 Visual Benchmark: 88 m² Vaulted Lakeside Panoramic Residence + 37 m² Cantilevered Deck
## Synthesizes the 6 reference images in docs/references/interior_vision/:
## - Wide-plank honey-oak vaulted ceiling with exposed rafters & indirect warm cove lighting
## - Floor-to-ceiling panoramic north + east corner glazing with gable clerestory
## - Full-height stacked stone fireplace chimney breast with live flame & hearth glow
## - Vertical oak wood-slat feature wall & warm matte plaster surfaces
## - Curated 18-piece high-poly CC0 & workshop furniture ensemble with live sitting interaction
## - Window-framed distant forested shoreline, snow-dusted alpine peaks & lakeside jetty

const FLAME_SHADER := preload("res://shaders/flame.gdshader")
const WINDOW_RAIN_SHADER := preload("res://shaders/window_rain.gdshader")

const FLOOR_Y := 0.78
const HALF_W := 5.8
const HALF_D := 3.8
const EAVE_H := 3.35
const RIDGE_H := 5.05
const DECK_DEPTH := 3.15
# West Master Bedroom Suite Wing (X = -11.8 to -5.8, Z = -4.4 to +3.8 -> 49 m² private L-shaped wing)
const BED_WEST_X := -11.8
const BED_NORTH_Z := -4.4
const BED_CEIL_H := 3.25

var is_showcase_active: bool = false
var terrace_door_open: bool = false
var fireplace_lit: bool = true
var lamps_on: bool = true

var _root: Node3D
var _terrace_door_node: Node3D
var _terrace_door_col: CollisionShape3D
var _terrace_door_slide: float = 0.0
var _flame_group: Node3D
var _flame_mats: Array[ShaderMaterial] = []
var _hearth_light: OmniLight3D
var _cove_lights: Array[OmniLight3D] = []
var _accent_lights: Array[OmniLight3D] = []
var _deck_lights: Array[OmniLight3D] = []
var _emissive_mats: Array[StandardMaterial3D] = []
var _window_rain_mats: Array[ShaderMaterial] = []
var _reflection_probe: ReflectionProbe
var _probe_settle_frames: int = 0
var _anim_time: float = 0.0
var _seats: Array[Dictionary] = []


func _ready() -> void:
	name = "LakesideShowcase"
	visible = false


func activate() -> void:
	if _root == null:
		_build_all()
	is_showcase_active = true
	visible = true
	_set_colliders_enabled(true)
	_request_probe_refresh()


func deactivate() -> void:
	is_showcase_active = false
	visible = false
	_set_colliders_enabled(false)


func is_on_deck_or_interior(world_pos: Vector3) -> bool:
	if not is_showcase_active:
		return false
	var lp := to_local(world_pos)
	return lp.x >= BED_WEST_X - 0.65 and lp.x <= HALF_W + 0.65 and lp.z >= -(HALF_D + DECK_DEPTH + 0.45) and lp.z <= HALF_D + 0.85


func is_player_inside(world_pos: Vector3) -> bool:
	if not is_showcase_active:
		return false
	var lp := to_local(world_pos)
	if lp.y < FLOOR_Y - 0.25:
		return false
	var in_great_room := lp.x >= -HALF_W + 0.12 and lp.x <= HALF_W - 0.12 and absf(lp.z) < HALF_D - 0.12
	var in_bedroom := lp.x >= BED_WEST_X + 0.12 and lp.x <= -HALF_W + 0.15 and lp.z >= BED_NORTH_Z + 0.12 and lp.z <= HALF_D - 0.12
	return in_great_room or in_bedroom


func get_spawn_pose() -> Dictionary:
	# Spawn inside the living area looking slightly toward the panoramic lakefront, fireplace, and mountain vista.
	return {
		"pos": to_global(Vector3(1.55, FLOOR_Y + 0.04, 2.55)),
		"yaw": 0.42,
		"pitch": -0.04,
	}


func get_interaction_prompt(player_pos: Vector3, camera_forward: Vector3) -> Dictionary:
	if not is_showcase_active:
		return {}
	var lp := to_local(player_pos)

	# 1. Sliding glass terrace door
	var door_pos := Vector3(3.55, FLOOR_Y + 1.2, -HALF_D)
	if lp.distance_to(door_pos) < 2.35:
		return {
			"kind": "terrace_door",
			"prompt": "[E] 关上露台玻璃移门" if terrace_door_open else "[E] 推开露台玻璃移门",
		}

	# 2. Stone fireplace toggle
	var hearth_pos := Vector3(-4.85, FLOOR_Y + 0.9, 0.0)
	if lp.distance_to(hearth_pos) < 2.35:
		return {
			"kind": "fireplace",
			"prompt": "[E] 熄灭石砌壁炉" if fireplace_lit else "[E] 点燃石砌壁炉",
		}

	# 3. Interactive seats (lakefront sofa, fireside armchair, corner lounge chair, deck loungers)
	var best_seat: Dictionary = {}
	var best_score: float = 999.0
	for seat: Dictionary in _seats:
		var spos: Vector3 = seat["local_pos"]
		var d := lp.distance_to(spos)
		if d > float(seat.get("radius", 1.85)):
			continue
		var dir := (spos - lp)
		dir.y = 0.0
		var align := 0.5
		if dir.length_squared() > 0.01:
			var cf := Vector3(camera_forward.x, 0.0, camera_forward.z).normalized()
			align = cf.dot(dir.normalized())
		if align < -0.15:
			continue
		var score := d - align * 0.55
		if score < best_score:
			best_score = score
			best_seat = seat
	if not best_seat.is_empty():
		return {
			"kind": "seat",
			"prompt": "[E] %s" % str(best_seat["prompt"]),
			"seat": best_seat,
		}

	# 4. Wall light switch beside south entry door
	var switch_pos := Vector3(1.95, FLOOR_Y + 1.25, HALF_D - 0.15)
	if lp.distance_to(switch_pos) < 1.95:
		return {
			"kind": "lamps",
			"prompt": "[E] 关闭室内氛围灯" if lamps_on else "[E] 打开室内氛围灯",
		}

	return {}


func toggle_terrace_door() -> bool:
	terrace_door_open = not terrace_door_open
	return terrace_door_open


func toggle_fireplace() -> bool:
	fireplace_lit = not fireplace_lit
	if _flame_group:
		_flame_group.visible = fireplace_lit
	_request_probe_refresh()
	return fireplace_lit


func toggle_lamps() -> bool:
	lamps_on = not lamps_on
	_request_probe_refresh()
	return lamps_on


func update_showcase(dt: float, night_factor: float, rain_intensity: float, dusk_factor: float) -> void:
	if not is_showcase_active:
		return
	_anim_time += dt

	# Smoothly slide glass terrace door
	var target_slide := 1.75 if terrace_door_open else 0.0
	_terrace_door_slide = lerpf(_terrace_door_slide, target_slide, minf(1.0, dt * 6.5))
	if _terrace_door_node:
		_terrace_door_node.position.x = 3.55 - _terrace_door_slide
	if _terrace_door_col:
		_terrace_door_col.disabled = terrace_door_open

	# Animate fireplace shader & natural warm hearth flicker
	for fmat: ShaderMaterial in _flame_mats:
		fmat.set_shader_parameter("u_time", _anim_time)

	# Raindrops on panoramic glass
	for rmat: ShaderMaterial in _window_rain_mats:
		rmat.set_shader_parameter("rain_amount", clampf(rain_intensity, 0.0, 1.0))

	# Layered interior lighting: airy sunlit daytime, dramatic cozy Dusk/Night/Rain contrast
	var warmth_drive := clampf(maxf(night_factor, maxf(dusk_factor * 0.95, rain_intensity * 0.68)), 0.0, 1.0)
	if _hearth_light:
		if fireplace_lit:
			var flicker := 1.0 + sin(_anim_time * 7.8) * 0.08 + sin(_anim_time * 14.3) * 0.045
			var base_hearth := lerpf(0.45, 2.55, warmth_drive)
			_hearth_light.light_energy = base_hearth * flicker
		else:
			_hearth_light.light_energy = 0.0

	var lamp_mult := 1.0 if lamps_on else 0.0
	var cove_energy := lerpf(0.10, 1.15, warmth_drive) * lamp_mult
	for cl: OmniLight3D in _cove_lights:
		cl.light_energy = cove_energy

	var accent_energy := lerpf(0.06, 0.78, warmth_drive) * lamp_mult
	for al: OmniLight3D in _accent_lights:
		al.light_energy = accent_energy

	var deck_energy := lerpf(0.02, 1.15, warmth_drive) * lamp_mult
	for dl: OmniLight3D in _deck_lights:
		dl.light_energy = deck_energy

	var emit_energy := lerpf(0.35, 2.25, warmth_drive) * lamp_mult
	for em: StandardMaterial3D in _emissive_mats:
		em.emission_energy_multiplier = emit_energy

	if _probe_settle_frames > 0:
		_probe_settle_frames -= 1
		if _probe_settle_frames == 0 and _reflection_probe:
			_reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE


func _request_probe_refresh() -> void:
	if _reflection_probe:
		_reflection_probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
		_probe_settle_frames = 3


func _set_colliders_enabled(enabled: bool) -> void:
	if _root == null:
		return
	var stack: Array[Node] = [_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CollisionShape3D:
			var cs := cur as CollisionShape3D
			if cs == _terrace_door_col:
				cs.disabled = (not enabled) or terrace_door_open
			else:
				cs.disabled = not enabled
		for child in cur.get_children():
			stack.append(child)


func _build_all() -> void:
	_root = Node3D.new()
	_root.name = "ShowcaseRoot"
	add_child(_root)

	_build_architecture()
	_build_bedroom_wing()
	_build_fireplace()
	_build_drapery_and_art()
	_build_curated_furniture()
	_build_tabletop_vignettes()
	_build_lakeside_vista()
	_build_lighting_and_probe()


func _build_architecture() -> void:
	var arch := Node3D.new()
	arch.name = "Architecture"
	_root.add_child(arch)

	# --- Cohesive Nordic-Alpine Material Palette (matte natural textures, zero plastic look) ---
	var mat_oak_floor := ProceduralTextures.make_material(
		"parquet", Color(0.84, 0.74, 0.62, 1.0), 0.56, 0.0, Vector3(0.45, 0.45, 0.45), "parquet_normal", 0.52, true, "parquet_rough"
	)
	var mat_oak_ceiling := ProceduralTextures.make_material(
		"wood_planks", Color(0.80, 0.66, 0.50, 1.0), 0.74, 0.0, Vector3(0.42, 0.42, 0.42), "wood_planks_normal", 0.58, true, "wood_planks_rough"
	)
	var mat_timber_beam := ProceduralTextures.make_material(
		"wood_planks", Color(0.46, 0.34, 0.23, 1.0), 0.72, 0.0, Vector3(0.55, 0.55, 0.55), "wood_planks_normal", 0.60, true, "wood_planks_rough"
	)
	var mat_oak_slat := ProceduralTextures.make_material(
		"wood_planks", Color(0.68, 0.52, 0.36, 1.0), 0.66, 0.0, Vector3(0.6, 0.6, 0.6), "wood_planks_normal", 0.52, true, "wood_planks_rough"
	)
	var mat_plaster := ProceduralTextures.make_material(
		"plaster", Color(0.92, 0.89, 0.84, 1.0), 0.88, 0.0, Vector3(0.55, 0.55, 0.55), "plaster_normal", 0.32, true, "plaster_rough"
	)
	var mat_exterior_cladding := ProceduralTextures.make_material(
		"wood_planks", Color(0.48, 0.37, 0.27, 1.0), 0.78, 0.0, Vector3(0.5, 0.5, 0.5), "wood_planks_normal", 0.65, true, "wood_planks_rough"
	)
	var mat_stone := ProceduralTextures.make_material(
		"stone_wall", Color(0.76, 0.73, 0.68, 1.0), 0.90, 0.0, Vector3(0.55, 0.55, 0.55), "stone_wall_normal", 0.92, true, "stone_wall_rough"
	)
	var mat_deck_wood := ProceduralTextures.make_material(
		"wood_planks", Color(0.66, 0.54, 0.42, 1.0), 0.76, 0.0, Vector3(0.48, 0.48, 0.48), "wood_planks_normal", 0.62, true, "wood_planks_rough"
	)
	var mat_roof_slate := ProceduralTextures.make_material(
		"roof_shingles", Color(0.28, 0.30, 0.33, 1.0), 0.82, 0.04, Vector3(0.42, 0.42, 0.42), "roof_shingles_normal", 0.72, true, "roof_shingles_rough"
	)
	var mat_charcoal_mullion := StandardMaterial3D.new()
	mat_charcoal_mullion.albedo_color = Color(0.14, 0.15, 0.17, 1.0)
	mat_charcoal_mullion.roughness = 0.42
	mat_charcoal_mullion.metallic = 0.58

	var mat_cove_led := StandardMaterial3D.new()
	mat_cove_led.albedo_color = Color(1.0, 0.94, 0.82, 1.0)
	mat_cove_led.emission_enabled = true
	mat_cove_led.emission = Color(1.0, 0.80, 0.52, 1.0)
	mat_cove_led.emission_energy_multiplier = 1.6
	_emissive_mats.append(mat_cove_led)

	var mat_glass := _make_architectural_glass()
	var mat_rail_glass := _make_railing_glass()

	# 1. Natural Stone Foundation Plinth (top sits strictly BELOW oak floor slab at FLOOR_Y - 0.14 so zero Z-fighting!)
	var plinth_top := FLOOR_Y - 0.15
	var plinth_bot := -0.85
	var plinth_h := plinth_top - plinth_bot
	arch.add_child(_box(Vector3(HALF_W * 2.0 + 0.36, plinth_h, HALF_D * 2.0 + 0.36), mat_stone, Vector3(0.0, plinth_bot + plinth_h * 0.5, 0.0), true))

	# 2. Main Interior Warm Honey-Oak Herringbone Floor Slab (88.2 m²)
	arch.add_child(_box(Vector3(HALF_W * 2.0, 0.14, HALF_D * 2.0), mat_oak_floor, Vector3(0.0, FLOOR_Y - 0.07, 0.0), true, Cabin.LAYER_WORLD | Cabin.LAYER_FLOOR))

	# 3. Cantilevered Lakeside Timber Deck extending cleanly above shoreline reeds (Z = -3.8 to -6.95)
	var deck_z := -HALF_D - DECK_DEPTH * 0.5
	arch.add_child(_box(Vector3(HALF_W * 2.0 + 0.4, 0.16, DECK_DEPTH), mat_deck_wood, Vector3(0.0, FLOOR_Y - 0.10, deck_z), true, Cabin.LAYER_WORLD | Cabin.LAYER_FLOOR))
	# Stone deck piers descending into lake shore
	for px: float in [-5.4, -1.8, 1.8, 5.4]:
		arch.add_child(_box(Vector3(0.42, 1.85, 0.42), mat_stone, Vector3(px, FLOOR_Y - 1.05, -HALF_D - DECK_DEPTH + 0.32), false))
	# Frameless glass balustrade along lakefront deck edge + oak top rail
	var rail_y := FLOOR_Y + 0.48
	arch.add_child(_box(Vector3(HALF_W * 2.0 + 0.1, 0.92, 0.03), mat_rail_glass, Vector3(0.0, rail_y, -HALF_D - DECK_DEPTH + 0.06), true))
	arch.add_child(_box(Vector3(HALF_W * 2.0 + 0.24, 0.055, 0.08), mat_timber_beam, Vector3(0.0, FLOOR_Y + 0.96, -HALF_D - DECK_DEPTH + 0.06), false))
	for rx: float in [-HALF_W - 0.12, HALF_W + 0.12]:
		arch.add_child(_box(Vector3(0.03, 0.92, DECK_DEPTH - 0.12), mat_rail_glass, Vector3(rx, rail_y, deck_z), true))
		arch.add_child(_box(Vector3(0.08, 0.055, DECK_DEPTH), mat_timber_beam, Vector3(rx, FLOOR_Y + 0.96, deck_z), false))
	for post_x: float in [-HALF_W - 0.12, -3.0, 0.0, 3.0, HALF_W + 0.12]:
		arch.add_child(_box(Vector3(0.065, 0.98, 0.065), mat_charcoal_mullion, Vector3(post_x, rail_y, -HALF_D - DECK_DEPTH + 0.06), false))

	# 4. Corner Stone & Timber Architectural Piers (exterior solidity + interior frame)
	for cx: float in [-HALF_W, HALF_W]:
		for cz: float in [-HALF_D, HALF_D]:
			arch.add_child(_box(Vector3(0.46, EAVE_H + 0.12, 0.46), mat_stone, Vector3(cx, FLOOR_Y + EAVE_H * 0.5, cz), true))

	# 5. NORTH LAKEFRONT PANORAMIC WALL (Z = -HALF_D)
	# Low curb sill + thick header beam at EAVE_H
	arch.add_child(_box(Vector3(HALF_W * 2.0, 0.16, 0.26), mat_timber_beam, Vector3(0.0, FLOOR_Y + 0.08, -HALF_D), false))
	arch.add_child(_box(Vector3(HALF_W * 2.0 + 0.4, 0.24, 0.28), mat_timber_beam, Vector3(0.0, FLOOR_Y + EAVE_H - 0.10, -HALF_D), true))
	# Structural mullions dividing the 10.6m lakefront view into 4 crisp bays
	for mx: float in [-5.45, -2.55, 0.35, 2.35, 5.45]:
		arch.add_child(_box(Vector3(0.11, EAVE_H - 0.22, 0.18), mat_charcoal_mullion, Vector3(mx, FLOOR_Y + EAVE_H * 0.5, -HALF_D), true))
	# Fixed panoramic glass panes (west & center bays: X = -5.45 to +2.35)
	arch.add_child(_box(Vector3(7.76, EAVE_H - 0.34, 0.03), mat_glass, Vector3(-1.55, FLOOR_Y + EAVE_H * 0.5, -HALF_D), true))
	# Sliding glass terrace door (east bay: X = +2.35 to +4.75)
	_terrace_door_node = Node3D.new()
	_terrace_door_node.name = "SlidingTerraceDoor"
	_terrace_door_node.position = Vector3(3.55, FLOOR_Y + (EAVE_H - 0.34) * 0.5, -HALF_D + 0.05)
	_terrace_door_node.add_child(_box(Vector3(2.38, EAVE_H - 0.38, 0.03), mat_glass, Vector3.ZERO, false))
	_terrace_door_node.add_child(_box(Vector3(2.42, 0.08, 0.07), mat_charcoal_mullion, Vector3(0.0, (EAVE_H - 0.38) * 0.5, 0.0), false))
	_terrace_door_node.add_child(_box(Vector3(2.42, 0.08, 0.07), mat_charcoal_mullion, Vector3(0.0, -(EAVE_H - 0.38) * 0.5, 0.0), false))
	for sx: float in [-1.18, 1.18]:
		_terrace_door_node.add_child(_box(Vector3(0.08, EAVE_H - 0.34, 0.07), mat_charcoal_mullion, Vector3(sx, 0.0, 0.0), false))
	# Brushed brass vertical door pull handle
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.80, 0.65, 0.38, 1.0)
	brass_mat.metallic = 0.82
	brass_mat.roughness = 0.28
	_terrace_door_node.add_child(_box(Vector3(0.03, 0.62, 0.11), brass_mat, Vector3(1.04, -0.25, 0.0), false))
	arch.add_child(_terrace_door_node)
	# Door collider (disabled when open)
	var door_body := StaticBody3D.new()
	door_body.collision_layer = Cabin.LAYER_WORLD | Cabin.LAYER_WALL
	door_body.position = Vector3(3.55, FLOOR_Y + (EAVE_H - 0.34) * 0.5, -HALF_D)
	_terrace_door_col = CollisionShape3D.new()
	var dshape := BoxShape3D.new()
	dshape.size = Vector3(2.38, EAVE_H - 0.34, 0.12)
	_terrace_door_col.shape = dshape
	door_body.add_child(_terrace_door_col)
	arch.add_child(door_body)
	# Fixed east-most narrow glass sidelight (X = +4.75 to +5.45)
	arch.add_child(_box(Vector3(0.70, EAVE_H - 0.34, 0.03), mat_glass, Vector3(5.10, FLOOR_Y + EAVE_H * 0.5, -HALF_D), true))

	# 6. NORTH GABLE TRIANGULAR CLERESTORY WINDOW (above EAVE_H up to RIDGE_H, like Reference 04 & 06)
	var gable_glass := _build_gable_triangle_mesh(HALF_W - 0.25, RIDGE_H - EAVE_H - 0.08, mat_glass)
	gable_glass.position = Vector3(0.0, FLOOR_Y + EAVE_H - 0.02, -HALF_D)
	arch.add_child(gable_glass)
	# Center king-post & side mullions in north gable triangle
	arch.add_child(_box(Vector3(0.14, RIDGE_H - EAVE_H, 0.22), mat_timber_beam, Vector3(0.0, FLOOR_Y + (EAVE_H + RIDGE_H) * 0.5, -HALF_D), false))
	for gx: float in [-2.55, 2.55]:
		var gh := (RIDGE_H - EAVE_H) * (1.0 - absf(gx) / HALF_W)
		arch.add_child(_box(Vector3(0.10, gh, 0.16), mat_charcoal_mullion, Vector3(gx, FLOOR_Y + EAVE_H + gh * 0.5, -HALF_D), false))

	# 7. EAST CORNER PANORAMIC WALL (X = +HALF_W)
	# Wide 4.9m corner window from Z = -3.55 to +1.35 (Reference 01 & 02 270-degree wrap)
	arch.add_child(_box(Vector3(0.24, 0.38, 5.0), mat_plaster, Vector3(HALF_W, FLOOR_Y + 0.19, -1.10), true))
	arch.add_child(_box(Vector3(0.28, 0.07, 5.0), mat_oak_slat, Vector3(HALF_W - 0.04, FLOOR_Y + 0.39, -1.10), false))
	arch.add_child(_box(Vector3(0.24, 0.26, 5.0), mat_plaster, Vector3(HALF_W, FLOOR_Y + EAVE_H - 0.13, -1.10), true))
	arch.add_child(_box(Vector3(0.03, EAVE_H - 0.62, 4.95), mat_glass, Vector3(HALF_W, FLOOR_Y + 0.38 + (EAVE_H - 0.62) * 0.5, -1.10), true))
	for emz: float in [-3.55, -1.10, 1.35]:
		arch.add_child(_box(Vector3(0.16, EAVE_H - 0.52, 0.10), mat_charcoal_mullion, Vector3(HALF_W, FLOOR_Y + 0.38 + (EAVE_H - 0.52) * 0.5, emz), false))
	# Solid SE plaster bay (Z = +1.35 to +3.8) behind coffee bar
	arch.add_child(_box(Vector3(0.22, EAVE_H, 2.55), mat_plaster, Vector3(HALF_W - 0.02, FLOOR_Y + EAVE_H * 0.5, 2.52), true, Cabin.LAYER_WORLD | Cabin.LAYER_WALL))
	arch.add_child(_box(Vector3(0.08, EAVE_H, 2.55), mat_exterior_cladding, Vector3(HALF_W + 0.12, FLOOR_Y + EAVE_H * 0.5, 2.52), false))

	# 8. WEST HEARTH PARTITION WALL (X = -HALF_W) — separates Great Room from Master Bedroom Wing
	# Center solid core behind the stone fireplace (Z = -1.45 to +1.45)
	arch.add_child(_box(Vector3(0.24, EAVE_H, 2.95), mat_plaster, Vector3(-HALF_W, FLOOR_Y + EAVE_H * 0.5, 0.0), true, Cabin.LAYER_WORLD | Cabin.LAYER_WALL))
	# North semi-private vertical oak-slat screen (Z = -3.65 to -1.55) letting lake light filter across wings
	for nsi in range(11):
		var nsz := -3.52 + float(nsi) * 0.19
		arch.add_child(_box(Vector3(0.08, EAVE_H - 0.18, 0.065), mat_oak_slat, Vector3(-HALF_W, FLOOR_Y + EAVE_H * 0.5, nsz), true))
	# South Gallery Corridor Portal opening (Z = +1.45 to +3.55, H = 2.48m) framed in warm dark timber!
	arch.add_child(_box(Vector3(0.26, EAVE_H - 2.48, 2.25), mat_plaster, Vector3(-HALF_W, FLOOR_Y + 2.48 + (EAVE_H - 2.48) * 0.5, 2.52), true))
	arch.add_child(_box(Vector3(0.30, 0.10, 2.18), mat_timber_beam, Vector3(-HALF_W, FLOOR_Y + 2.48, 2.52), false))
	arch.add_child(_box(Vector3(0.30, 2.48, 0.12), mat_timber_beam, Vector3(-HALF_W, FLOOR_Y + 1.24, 1.48), true))
	arch.add_child(_box(Vector3(0.30, 2.48, 0.12), mat_timber_beam, Vector3(-HALF_W, FLOOR_Y + 1.24, 3.58), true))

	# Entry Foyer Architectural Wood-Slat Divider (separates South entry & coffee bar from Living Room sofa!)
	for fsi in range(9):
		var fsz := 2.02 + float(fsi) * 0.185
		arch.add_child(_box(Vector3(0.06, EAVE_H - 0.12, 0.08), mat_oak_slat, Vector3(1.92, FLOOR_Y + EAVE_H * 0.5, fsz), true))
	arch.add_child(_box(Vector3(0.10, 0.08, 1.72), mat_timber_beam, Vector3(1.92, FLOOR_Y + 0.04, 2.78), false))
	arch.add_child(_box(Vector3(0.10, 0.08, 1.72), mat_timber_beam, Vector3(1.92, FLOOR_Y + EAVE_H - 0.08, 2.78), false))

	# 9. SOUTH FEATURE WALL & GARDEN ENTRY (Z = +HALF_D)
	# Main south wall with entry doorway opening at X ∈ [+0.25, +1.55]
	arch.add_child(_box(Vector3(6.05, EAVE_H, 0.22), mat_plaster, Vector3(-2.78, FLOOR_Y + EAVE_H * 0.5, HALF_D - 0.02), true, Cabin.LAYER_WORLD | Cabin.LAYER_WALL))
	arch.add_child(_box(Vector3(4.25, EAVE_H, 0.22), mat_plaster, Vector3(3.68, FLOOR_Y + EAVE_H * 0.5, HALF_D - 0.02), true, Cabin.LAYER_WORLD | Cabin.LAYER_WALL))
	arch.add_child(_box(Vector3(1.35, EAVE_H - 2.32, 0.22), mat_plaster, Vector3(0.90, FLOOR_Y + 2.32 + (EAVE_H - 2.32) * 0.5, HALF_D - 0.02), true))
	# Exterior wood cladding on south wall
	arch.add_child(_box(Vector3(6.05, EAVE_H, 0.08), mat_exterior_cladding, Vector3(-2.78, FLOOR_Y + EAVE_H * 0.5, HALF_D + 0.12), false))
	arch.add_child(_box(Vector3(4.25, EAVE_H, 0.08), mat_exterior_cladding, Vector3(3.68, FLOOR_Y + EAVE_H * 0.5, HALF_D + 0.12), false))
	# South gable solid wall (interior warm plaster, exterior dark timber)
	var south_gable_in := _build_gable_triangle_mesh(HALF_W, RIDGE_H - EAVE_H, mat_plaster)
	south_gable_in.position = Vector3(0.0, FLOOR_Y + EAVE_H - 0.02, HALF_D - 0.08)
	arch.add_child(south_gable_in)
	var south_gable_out := _build_gable_triangle_mesh(HALF_W + 0.12, RIDGE_H - EAVE_H + 0.04, mat_exterior_cladding)
	south_gable_out.position = Vector3(0.0, FLOOR_Y + EAVE_H - 0.02, HALF_D + 0.12)
	arch.add_child(south_gable_out)
	# Entry oak door frame & solid timber steps outside south entry
	arch.add_child(_box(Vector3(1.36, 0.10, 0.26), mat_timber_beam, Vector3(0.90, FLOOR_Y + 2.32, HALF_D), false))
	for ex: float in [0.24, 1.56]:
		arch.add_child(_box(Vector3(0.10, 2.32, 0.26), mat_timber_beam, Vector3(ex, FLOOR_Y + 1.16, HALF_D), false))
	arch.add_child(_box(Vector3(2.2, 0.22, 0.95), mat_deck_wood, Vector3(0.90, FLOOR_Y - 0.14, HALF_D + 0.56), true))
	arch.add_child(_box(Vector3(2.2, 0.22, 0.52), mat_deck_wood, Vector3(0.90, FLOOR_Y - 0.36, HALF_D + 1.18), true))
	arch.add_child(_box(Vector3(2.2, 0.22, 0.52), mat_deck_wood, Vector3(0.90, FLOOR_Y - 0.58, HALF_D + 1.66), true))
	# Architectural Vertical Oak Wood-Slat Accent Wall on South Interior (X = -4.2 to -0.5, inspired by Reference 03)
	var slat_count := 26
	for si in range(slat_count):
		var sx := -4.15 + float(si) * 0.145
		arch.add_child(_box(Vector3(0.055, EAVE_H - 0.24, 0.055), mat_oak_slat, Vector3(sx, FLOOR_Y + EAVE_H * 0.5, HALF_D - 0.15), false))
	# Subtle warm vertical LED cove flanking the oak slat wall
	arch.add_child(_box(Vector3(0.03, EAVE_H - 0.36, 0.03), mat_cove_led, Vector3(-4.26, FLOOR_Y + EAVE_H * 0.5, HALF_D - 0.15), false))
	arch.add_child(_box(Vector3(0.03, EAVE_H - 0.36, 0.03), mat_cove_led, Vector3(-0.36, FLOOR_Y + EAVE_H * 0.5, HALF_D - 0.15), false))

	# 10. VAULTED TIMBER GABLE ROOF & EXPOSED RAFTERS (synthesizing Reference 01, 02, 03, 04)
	var rise := RIDGE_H - EAVE_H
	var run := HALF_W + 1.05 # 1.05m deep alpine eaves overhang
	var slope_len := sqrt(rise * rise + run * run)
	var pitch_ang := atan2(rise, HALF_W)
	var roof_len_z := HALF_D * 2.0 + 2.35 # generous north overhang shading the deck + south overhang

	for side: float in [-1.0, 1.0]:
		var mid_x := side * (run * 0.5 - 0.08)
		var mid_y := FLOOR_Y + RIDGE_H - (rise * 0.5) * (run / HALF_W)
		# Interior warm honey-oak ceiling soffit plane
		var ceil_slab := _box(Vector3(slope_len, 0.10, roof_len_z), mat_oak_ceiling, Vector3(mid_x, mid_y, -0.35), true, Cabin.LAYER_WORLD | Cabin.LAYER_CEILING)
		ceil_slab.rotation.z = -side * pitch_ang
		arch.add_child(ceil_slab)
		# Exterior dark architectural slate roof plane
		var roof_slab := _box(Vector3(slope_len + 0.12, 0.16, roof_len_z + 0.16), mat_roof_slate, Vector3(mid_x, mid_y + 0.14, -0.35), false)
		roof_slab.rotation.z = -side * pitch_ang
		arch.add_child(roof_slab)

	# Central heavy timber ridge beam
	arch.add_child(_box(Vector3(0.24, 0.30, roof_len_z - 0.1), mat_timber_beam, Vector3(0.0, FLOOR_Y + RIDGE_H - 0.14, -0.35), false))

	# 8 Exposed Rhythmic Timber Rafters (Reference 02 & 04 warmth overhead)
	for rz: float in [-3.55, -2.50, -1.45, -0.40, 0.65, 1.70, 2.75, 3.60]:
		for side: float in [-1.0, 1.0]:
			var rlen := sqrt(rise * rise + HALF_W * HALF_W)
			var rafter := _box(Vector3(rlen, 0.16, 0.12), mat_timber_beam, Vector3(side * HALF_W * 0.5, FLOOR_Y + (EAVE_H + RIDGE_H) * 0.5 - 0.08, rz), false)
			rafter.rotation.z = -side * pitch_ang
			arch.add_child(rafter)

	# Recessed Warm Indirect Cove LED Strips tucked along East & West eaves (Reference 03 glow)
	for side: float in [-1.0, 1.0]:
		arch.add_child(_box(Vector3(0.04, 0.04, HALF_D * 2.0 - 0.6), mat_cove_led, Vector3(side * (HALF_W - 0.22), FLOOR_Y + EAVE_H - 0.12, 0.0), false))
	# Exterior soffit warm downlight trim pods over the lakeside deck (Reference 05 & 06 dusk silhouette)
	for dx: float in [-4.2, -1.4, 1.4, 4.2]:
		arch.add_child(_box(Vector3(0.18, 0.04, 0.18), mat_cove_led, Vector3(dx, FLOOR_Y + EAVE_H + 0.18 - absf(dx) * (rise / HALF_W) * 0.12, -HALF_D - 0.72), false))

	# Baseboard trim along solid walls
	arch.add_child(_box(Vector3(HALF_W * 2.0 - 0.2, 0.11, 0.04), mat_timber_beam, Vector3(0.0, FLOOR_Y + 0.055, HALF_D - 0.13), false))


func _build_bedroom_wing() -> void:
	# West Master Lakeview Bedroom Suite Wing (X = -11.8 to -5.8, Z = -4.4 to +3.8 -> 49 m²)
	# Inspired by Reference 09 (L-shaped multi-zone wing transition) & Reference 10 (twilight 270° wood-ceiling bedroom)
	var wing := Node3D.new()
	wing.name = "MasterBedroomWing"
	_root.add_child(wing)

	var wing_w := (-HALF_W) - BED_WEST_X # 6.0 m
	var wing_cx := (BED_WEST_X - HALF_W) * 0.5 # -8.8 m
	var wing_d := HALF_D - BED_NORTH_Z # 8.2 m
	var wing_cz := (BED_NORTH_Z + HALF_D) * 0.5 # -0.3 m

	var mat_oak_floor := ProceduralTextures.make_material(
		"parquet", Color(0.84, 0.74, 0.62, 1.0), 0.56, 0.0, Vector3(0.45, 0.45, 0.45), "parquet_normal", 0.52, true, "parquet_rough"
	)
	var mat_oak_ceiling := ProceduralTextures.make_material(
		"wood_planks", Color(0.76, 0.60, 0.44, 1.0), 0.72, 0.0, Vector3(0.42, 0.42, 0.42), "wood_planks_normal", 0.58, true, "wood_planks_rough"
	)
	var mat_timber_beam := ProceduralTextures.make_material(
		"wood_planks", Color(0.44, 0.32, 0.22, 1.0), 0.72, 0.0, Vector3(0.55, 0.55, 0.55), "wood_planks_normal", 0.60, true, "wood_planks_rough"
	)
	var mat_oak_slat := ProceduralTextures.make_material(
		"wood_planks", Color(0.68, 0.52, 0.36, 1.0), 0.66, 0.0, Vector3(0.6, 0.6, 0.6), "wood_planks_normal", 0.52, true, "wood_planks_rough"
	)
	var mat_plaster := ProceduralTextures.make_material(
		"plaster", Color(0.91, 0.88, 0.83, 1.0), 0.88, 0.0, Vector3(0.55, 0.55, 0.55), "plaster_normal", 0.32, true, "plaster_rough"
	)
	var mat_exterior_cladding := ProceduralTextures.make_material(
		"wood_planks", Color(0.46, 0.35, 0.26, 1.0), 0.78, 0.0, Vector3(0.5, 0.5, 0.5), "wood_planks_normal", 0.65, true, "wood_planks_rough"
	)
	var mat_stone := ProceduralTextures.make_material(
		"stone_wall", Color(0.76, 0.73, 0.68, 1.0), 0.90, 0.0, Vector3(0.55, 0.55, 0.55), "stone_wall_normal", 0.92, true, "stone_wall_rough"
	)
	var mat_deck_wood := ProceduralTextures.make_material(
		"wood_planks", Color(0.66, 0.54, 0.42, 1.0), 0.76, 0.0, Vector3(0.48, 0.48, 0.48), "wood_planks_normal", 0.62, true, "wood_planks_rough"
	)
	var mat_charcoal := StandardMaterial3D.new()
	mat_charcoal.albedo_color = Color(0.14, 0.15, 0.17, 1.0)
	mat_charcoal.roughness = 0.42
	mat_charcoal.metallic = 0.58

	var mat_pin_led := StandardMaterial3D.new()
	mat_pin_led.albedo_color = Color(1.0, 0.94, 0.82, 1.0)
	mat_pin_led.emission_enabled = true
	mat_pin_led.emission = Color(1.0, 0.78, 0.48, 1.0)
	mat_pin_led.emission_energy_multiplier = 2.0
	_emissive_mats.append(mat_pin_led)

	var mat_glass := _make_architectural_glass()
	var mat_rail_glass := _make_railing_glass()

	# 1. Foundation Plinth (strictly below oak floor) + Bedroom Floor Slab
	var plinth_top := FLOOR_Y - 0.15
	var plinth_bot := -0.85
	var plinth_h := plinth_top - plinth_bot
	wing.add_child(_box(Vector3(wing_w + 0.36, plinth_h, wing_d + 0.36), mat_stone, Vector3(wing_cx, plinth_bot + plinth_h * 0.5, wing_cz), true))
	wing.add_child(_box(Vector3(wing_w + 0.06, 0.14, wing_d), mat_oak_floor, Vector3(wing_cx, FLOOR_Y - 0.07, wing_cz), true, Cabin.LAYER_WORLD | Cabin.LAYER_FLOOR))

	# 2. Wrap-Around Lakeside Deck Extension in front of Master Bedroom (Z = -4.4 to -6.95)
	var wdeck_d := (HALF_D + DECK_DEPTH) - absf(BED_NORTH_Z) # 2.55 m
	var wdeck_cz := BED_NORTH_Z - wdeck_d * 0.5
	wing.add_child(_box(Vector3(wing_w + 0.42, 0.16, wdeck_d), mat_deck_wood, Vector3(wing_cx - 0.12, FLOOR_Y - 0.10, wdeck_cz), true, Cabin.LAYER_WORLD | Cabin.LAYER_FLOOR))
	for wpx: float in [BED_WEST_X + 0.25, wing_cx]:
		wing.add_child(_box(Vector3(0.42, 1.85, 0.42), mat_stone, Vector3(wpx, FLOOR_Y - 1.05, -HALF_D - DECK_DEPTH + 0.32), false))
	var rail_y := FLOOR_Y + 0.48
	wing.add_child(_box(Vector3(wing_w + 0.32, 0.92, 0.03), mat_rail_glass, Vector3(wing_cx - 0.10, rail_y, -HALF_D - DECK_DEPTH + 0.06), true))
	wing.add_child(_box(Vector3(wing_w + 0.42, 0.055, 0.08), mat_timber_beam, Vector3(wing_cx - 0.10, FLOOR_Y + 0.96, -HALF_D - DECK_DEPTH + 0.06), false))
	wing.add_child(_box(Vector3(0.03, 0.92, wdeck_d), mat_rail_glass, Vector3(BED_WEST_X - 0.16, rail_y, wdeck_cz), true))
	wing.add_child(_box(Vector3(0.08, 0.055, wdeck_d + 0.1), mat_timber_beam, Vector3(BED_WEST_X - 0.16, FLOOR_Y + 0.96, wdeck_cz), false))
	wing.add_child(_box(Vector3(0.065, 0.98, 0.065), mat_charcoal, Vector3(BED_WEST_X - 0.16, rail_y, -HALF_D - DECK_DEPTH + 0.06), false))
	wing.add_child(_box(Vector3(0.065, 0.98, 0.065), mat_charcoal, Vector3(wing_cx, rail_y, -HALF_D - DECK_DEPTH + 0.06), false))

	# 3. Intimate Warm Honey-Oak Flat Plank Ceiling (H = 3.25m) + Architectural Flat Roof Fascia + Warm Pin-Spot Downlights (Ref 10!)
	wing.add_child(_box(Vector3(wing_w + 1.15, 0.14, wing_d + 1.55), mat_oak_ceiling, Vector3(wing_cx - 0.35, FLOOR_Y + BED_CEIL_H + 0.07, wing_cz - 0.25), true, Cabin.LAYER_WORLD | Cabin.LAYER_CEILING))
	wing.add_child(_box(Vector3(wing_w + 1.35, 0.24, wing_d + 1.75), mat_charcoal, Vector3(wing_cx - 0.35, FLOOR_Y + BED_CEIL_H + 0.24, wing_cz - 0.25), false))
	# Recessed warm pin-spot downlights across bedroom & gallery corridor (Ref 10 ceiling vibe!)
	for px: float in [-10.4, -8.8, -7.2, -6.2]:
		for pz: float in [-2.6, 0.2, 2.5]:
			wing.add_child(_box(Vector3(0.09, 0.02, 0.09), mat_pin_led, Vector3(px, FLOOR_Y + BED_CEIL_H - 0.01, pz), false))

	# 4. Corner Stone Piers & 270° Floor-to-Ceiling Panoramic North + West Bedroom Glass (Ref 10!)
	wing.add_child(_box(Vector3(0.36, BED_CEIL_H + 0.1, 0.36), mat_charcoal, Vector3(BED_WEST_X, FLOOR_Y + BED_CEIL_H * 0.5, BED_NORTH_Z), true))
	wing.add_child(_box(Vector3(0.44, BED_CEIL_H + 0.1, 0.44), mat_stone, Vector3(BED_WEST_X, FLOOR_Y + BED_CEIL_H * 0.5, HALF_D), true))
	# North bedroom panoramic glass wall (Z = BED_NORTH_Z, X = -11.65 to -5.95)
	wing.add_child(_box(Vector3(wing_w, 0.14, 0.22), mat_timber_beam, Vector3(wing_cx, FLOOR_Y + 0.07, BED_NORTH_Z), false))
	wing.add_child(_box(Vector3(wing_w, 0.20, 0.24), mat_charcoal, Vector3(wing_cx, FLOOR_Y + BED_CEIL_H - 0.10, BED_NORTH_Z), true))
	wing.add_child(_box(Vector3(wing_w - 0.32, BED_CEIL_H - 0.28, 0.03), mat_glass, Vector3(wing_cx, FLOOR_Y + BED_CEIL_H * 0.5, BED_NORTH_Z), true))
	for bmx: float in [-9.8, -7.8]:
		wing.add_child(_box(Vector3(0.09, BED_CEIL_H - 0.22, 0.14), mat_charcoal, Vector3(bmx, FLOOR_Y + BED_CEIL_H * 0.5, BED_NORTH_Z), false))
	# Short return glass connecting BED_NORTH_Z (-4.4) back to Great Room north line (-3.8)
	wing.add_child(_box(Vector3(0.03, BED_CEIL_H - 0.28, 0.62), mat_glass, Vector3(-HALF_W - 0.05, FLOOR_Y + BED_CEIL_H * 0.5, -4.10), true))

	# West bedroom panoramic glass bay (X = BED_WEST_X, Z = -4.25 to +0.85) + solid SW plaster wall (+0.85 to +3.8)
	wing.add_child(_box(Vector3(0.22, 0.14, 5.2), mat_timber_beam, Vector3(BED_WEST_X, FLOOR_Y + 0.07, -1.70), false))
	wing.add_child(_box(Vector3(0.24, 0.20, 5.2), mat_charcoal, Vector3(BED_WEST_X, FLOOR_Y + BED_CEIL_H - 0.10, -1.70), true))
	wing.add_child(_box(Vector3(0.03, BED_CEIL_H - 0.28, 5.05), mat_glass, Vector3(BED_WEST_X, FLOOR_Y + BED_CEIL_H * 0.5, -1.70), true))
	for bmz: float in [-2.6, -0.8, 0.85]:
		wing.add_child(_box(Vector3(0.14, BED_CEIL_H - 0.22, 0.09), mat_charcoal, Vector3(BED_WEST_X, FLOOR_Y + BED_CEIL_H * 0.5, bmz), false))
	wing.add_child(_box(Vector3(0.22, BED_CEIL_H, 3.0), mat_plaster, Vector3(BED_WEST_X + 0.02, FLOOR_Y + BED_CEIL_H * 0.5, 2.35), true, Cabin.LAYER_WORLD | Cabin.LAYER_WALL))
	wing.add_child(_box(Vector3(0.08, BED_CEIL_H, 3.0), mat_exterior_cladding, Vector3(BED_WEST_X - 0.12, FLOOR_Y + BED_CEIL_H * 0.5, 2.35), false))

	# 5. South Master Headboard Wall (Z = HALF_D) with Vertical Oak Slat Accent & Warm Grazing Cove (Ref 10!)
	wing.add_child(_box(Vector3(wing_w + 0.2, BED_CEIL_H, 0.22), mat_plaster, Vector3(wing_cx, FLOOR_Y + BED_CEIL_H * 0.5, HALF_D - 0.02), true, Cabin.LAYER_WORLD | Cabin.LAYER_WALL))
	wing.add_child(_box(Vector3(wing_w + 0.2, BED_CEIL_H, 0.08), mat_exterior_cladding, Vector3(wing_cx, FLOOR_Y + BED_CEIL_H * 0.5, HALF_D + 0.12), false))
	# Full-height vertical oak slat headboard feature behind the king bed (X = -10.6 to -7.0)
	for hsi in range(25):
		var hsx := -10.55 + float(hsi) * 0.145
		wing.add_child(_box(Vector3(0.055, BED_CEIL_H - 0.18, 0.055), mat_oak_slat, Vector3(hsx, FLOOR_Y + BED_CEIL_H * 0.5, HALF_D - 0.15), false))
	# Warm grazing LED strip at top of headboard slats
	wing.add_child(_box(Vector3(3.65, 0.03, 0.03), mat_pin_led, Vector3(-8.80, FLOOR_Y + BED_CEIL_H - 0.14, HALF_D - 0.16), false))

	# 6. Plush Low-Platform King Bed + Layered Soft Bedding & Nightstands (Ref 10 centerpiece!)
	var mat_bed_wood := ProceduralTextures.make_material(
		"wood_planks", Color(0.56, 0.42, 0.29, 1.0), 0.65, 0.0, Vector3(0.7, 0.7, 0.7), "wood_planks_normal", 0.5, true
	)
	var mat_sheet := StandardMaterial3D.new()
	mat_sheet.albedo_color = Color(0.95, 0.92, 0.87, 1.0)
	mat_sheet.roughness = 0.92
	var mat_duvet := StandardMaterial3D.new()
	mat_duvet.albedo_color = Color(0.86, 0.82, 0.76, 1.0)
	mat_duvet.roughness = 0.94
	var mat_throw := StandardMaterial3D.new()
	mat_throw.albedo_color = Color(0.28, 0.30, 0.32, 1.0)
	mat_throw.roughness = 0.95
	var mat_pillow := StandardMaterial3D.new()
	mat_pillow.albedo_color = Color(0.96, 0.94, 0.90, 1.0)
	mat_pillow.roughness = 0.90

	var bx := -8.80
	var bz := 1.85 # Headboard toward South (+Z), foot facing North (-Z) panoramic lake & mountains!
	# Wide low oak platform base & upholstered headboard cushion
	wing.add_child(_box(Vector3(2.38, 0.24, 2.48), mat_bed_wood, Vector3(bx, FLOOR_Y + 0.12, bz), true))
	wing.add_child(_box(Vector3(2.44, 0.92, 0.14), mat_duvet, Vector3(bx, FLOOR_Y + 0.58, bz + 1.24), true))
	# Thick plush mattress + folded duvet + textured charcoal throw blanket across foot of bed
	wing.add_child(_box(Vector3(2.12, 0.26, 2.24), mat_sheet, Vector3(bx, FLOOR_Y + 0.36, bz - 0.04), true))
	wing.add_child(_box(Vector3(2.18, 0.18, 1.56), mat_duvet, Vector3(bx, FLOOR_Y + 0.44, bz - 0.36), false))
	wing.add_child(_box(Vector3(2.22, 0.12, 0.62), mat_throw, Vector3(bx, FLOOR_Y + 0.49, bz - 0.82), false))
	# 4 layered plump pillows leaning against the headboard
	for p_spec: Array in [
		[Vector3(bx - 0.52, FLOOR_Y + 0.62, bz + 0.92), Vector3(0.82, 0.34, 0.20), -0.35],
		[Vector3(bx + 0.52, FLOOR_Y + 0.62, bz + 0.92), Vector3(0.82, 0.34, 0.20), -0.35],
		[Vector3(bx - 0.46, FLOOR_Y + 0.56, bz + 0.72), Vector3(0.62, 0.26, 0.16), -0.25],
		[Vector3(bx + 0.46, FLOOR_Y + 0.56, bz + 0.72), Vector3(0.62, 0.26, 0.16), -0.25],
	]:
		var pil := _box(p_spec[1], mat_pillow, p_spec[0], false)
		pil.rotation.x = float(p_spec[2])
		wing.add_child(pil)

	# Flanking oak floating nightstands + warm glowing linen bedside table lamps
	for side: float in [-1.0, 1.0]:
		var nx := bx + side * 1.56
		wing.add_child(_box(Vector3(0.56, 0.46, 0.46), mat_bed_wood, Vector3(nx, FLOOR_Y + 0.23, bz + 0.92), true))
		# Bedside lamp base & warm glowing shade
		var lbase := CylinderMesh.new()
		lbase.top_radius = 0.05
		lbase.bottom_radius = 0.075
		lbase.height = 0.20
		var lbi := MeshInstance3D.new()
		lbi.mesh = lbase
		lbi.material_override = mat_charcoal
		lbi.position = Vector3(nx, FLOOR_Y + 0.56, bz + 0.92)
		wing.add_child(lbi)
		var lshade := CylinderMesh.new()
		lshade.top_radius = 0.11
		lshade.bottom_radius = 0.15
		lshade.height = 0.22
		var lsi := MeshInstance3D.new()
		lsi.mesh = lshade
		lsi.material_override = mat_pin_led
		lsi.position = Vector3(nx, FLOOR_Y + 0.74, bz + 0.92)
		wing.add_child(lsi)

	# Register interactive lakeview king bed seat ("lie" pose facing the 270° panoramic windows!)
	_seats.append({
		"prompt": "躺在湖景主卧休息看风景",
		"local_pos": Vector3(bx, FLOOR_Y + 0.58, bz + 0.35),
		"look_yaw": 0.08,
		"pitch": -0.02,
		"pose_type": "lie",
		"radius": 2.45,
	})


func _build_fireplace() -> void:
	# Architectural Full-Height Stacked Stone Fireplace Chimney Breast on West Wall (Reference 04)
	var fp := Node3D.new()
	fp.name = "StoneFireplace"
	_root.add_child(fp)

	var mat_stone := ProceduralTextures.make_material(
		"stone_wall", Color(0.75, 0.71, 0.65, 1.0), 0.90, 0.0, Vector3(0.65, 0.65, 0.65), "stone_wall_normal", 0.95, true, "stone_wall_rough"
	)
	var mat_firebox := StandardMaterial3D.new()
	mat_firebox.albedo_color = Color(0.10, 0.09, 0.09, 1.0)
	mat_firebox.roughness = 0.95
	var mat_mantel := ProceduralTextures.make_material(
		"wood_planks", Color(0.42, 0.30, 0.20, 1.0), 0.68, 0.0, Vector3(0.6, 0.6, 0.6), "wood_planks_normal", 0.55, true
	)
	var mat_ember := StandardMaterial3D.new()
	mat_ember.albedo_color = Color(0.95, 0.36, 0.10, 1.0)
	mat_ember.emission_enabled = true
	mat_ember.emission = Color(1.0, 0.42, 0.10, 1.0)
	mat_ember.emission_energy_multiplier = 3.6
	var mat_charred_log := ProceduralTextures.make_material(
		"bark", Color(0.24, 0.16, 0.12, 1.0), 0.92, 0.0, Vector3(1.0, 1.0, 1.0), "bark_normal", 0.85, true
	)

	var cx := -HALF_W + 0.44
	# Raised stone hearth bench
	fp.add_child(_box(Vector3(1.18, 0.34, 3.15), mat_stone, Vector3(cx + 0.12, FLOOR_Y + 0.17, 0.0), true))
	# Left & right stone piers framing the firebox
	fp.add_child(_box(Vector3(0.86, 1.05, 0.68), mat_stone, Vector3(cx, FLOOR_Y + 0.34 + 0.525, -0.96), true))
	fp.add_child(_box(Vector3(0.86, 1.05, 0.68), mat_stone, Vector3(cx, FLOOR_Y + 0.34 + 0.525, 0.96), true))
	# Recessed dark firebox back & surround
	fp.add_child(_box(Vector3(0.22, 1.02, 1.32), mat_firebox, Vector3(-HALF_W + 0.22, FLOOR_Y + 0.34 + 0.51, 0.0), false))
	fp.add_child(_box(Vector3(0.68, 0.08, 1.28), mat_firebox, Vector3(cx - 0.04, FLOOR_Y + 0.38, 0.0), false))
	# Upper stone chimney breast rising cleanly through the vaulted ceiling & above roof
	var upper_h := 3.65
	fp.add_child(_box(Vector3(0.84, upper_h, 2.58), mat_stone, Vector3(cx, FLOOR_Y + 1.39 + upper_h * 0.5, 0.0), true))
	# Thick solid-oak mantel beam + heavy alpine timber corbel brackets (Reference 08)
	fp.add_child(_box(Vector3(0.40, 0.17, 2.76), mat_mantel, Vector3(cx + 0.34, FLOOR_Y + 1.48, 0.0), true))
	for bkz: float in [-0.95, 0.95]:
		fp.add_child(_box(Vector3(0.28, 0.22, 0.14), mat_mantel, Vector3(cx + 0.26, FLOOR_Y + 1.30, bkz), false))

	# Recessed Vertical Stacked-Firewood Niche built right into the stone masonry (Reference 07!)
	fp.add_child(_box(Vector3(0.46, 0.96, 0.44), mat_firebox, Vector3(cx + 0.24, FLOOR_Y + 0.84, -1.04), false))
	for wi in range(5):
		var wy := FLOOR_Y + 0.44 + float(wi) * 0.165
		for wj in range(2):
			var wz := -1.14 + float(wj) * 0.19
			var wlog := MeshInstance3D.new()
			var wcyl := CylinderMesh.new()
			wcyl.top_radius = 0.058
			wcyl.bottom_radius = 0.064
			wcyl.height = 0.42
			wlog.mesh = wcyl
			wlog.material_override = mat_mantel
			wlog.position = Vector3(cx + 0.26, wy, wz)
			wlog.rotation = Vector3(0.0, 0.0, PI * 0.5)
			fp.add_child(wlog)

	# Split logs & live shader flames inside firebox
	_flame_group = Node3D.new()
	_flame_group.name = "HearthFlames"
	_flame_group.position = Vector3(cx + 0.06, FLOOR_Y + 0.46, 0.0)
	fp.add_child(_flame_group)

	# Glowing ember bed
	_flame_group.add_child(_box(Vector3(0.32, 0.07, 0.72), mat_ember, Vector3(0.0, 0.02, 0.0), false))
	# Crossed firewood logs
	for log_spec: Array in [
		[Vector3(0.0, 0.09, -0.14), Vector3(0.12, 0.35, 1.57)],
		[Vector3(0.02, 0.11, 0.14), Vector3(-0.15, -0.28, 1.57)],
		[Vector3(-0.04, 0.16, 0.0), Vector3(0.0, 0.12, 1.48)],
	]:
		var log_m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.055
		cyl.bottom_radius = 0.068
		cyl.height = 0.62
		log_m.mesh = cyl
		log_m.material_override = mat_charred_log
		log_m.position = log_spec[0]
		log_m.rotation = log_spec[1]
		_flame_group.add_child(log_m)

	# 3 crossed animated flame cards using flame.gdshader
	for fi in range(3):
		var fm := ShaderMaterial.new()
		fm.shader = FLAME_SHADER
		_flame_mats.append(fm)
		var q := QuadMesh.new()
		q.size = Vector2(0.56 - float(fi) * 0.08, 0.68 - float(fi) * 0.06)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = fm
		mi.position = Vector3(0.02, 0.36, (float(fi) - 1.0) * 0.18)
		mi.rotation.y = PI * 0.5 + (float(fi) - 1.0) * 0.42
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flame_group.add_child(mi)

	# Framed Alpine Lake Oil Painting above the stone fireplace mantel (Reference 04 focal accent)
	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.24, 0.17, 0.12, 1.0)
	frame_mat.roughness = 0.52
	var brass_pic := StandardMaterial3D.new()
	brass_pic.albedo_color = Color(0.78, 0.63, 0.36, 1.0)
	brass_pic.metallic = 0.84
	brass_pic.roughness = 0.28
	var art_mat := StandardMaterial3D.new()
	art_mat.roughness = 0.68
	art_mat.albedo_texture = _generate_alpine_painting_texture()
	fp.add_child(_box(Vector3(0.07, 1.04, 1.44), frame_mat, Vector3(cx + 0.44, FLOOR_Y + 2.26, 0.0), false))
	var art_quad := QuadMesh.new()
	art_quad.size = Vector2(1.30, 0.90)
	var art_mi := MeshInstance3D.new()
	art_mi.mesh = art_quad
	art_mi.material_override = art_mat
	art_mi.position = Vector3(cx + 0.482, FLOOR_Y + 2.26, 0.0)
	art_mi.rotation.y = PI * 0.5
	fp.add_child(art_mi)
	# Slim brass gallery picture light bar above frame
	fp.add_child(_box(Vector3(0.16, 0.03, 0.68), brass_pic, Vector3(cx + 0.52, FLOOR_Y + 2.86, 0.0), false))


func _build_drapery_and_art() -> void:
	# Soft floor-to-ceiling sheer linen drapes framing the panoramic north glass bays (Reference 01 & 03)
	var decor := Node3D.new()
	decor.name = "ArchitecturalDrapery"
	_root.add_child(decor)

	var mat_linen := StandardMaterial3D.new()
	mat_linen.albedo_color = Color(0.93, 0.90, 0.85, 1.0)
	mat_linen.roughness = 0.92
	mat_linen.metallic = 0.0
	if ResourceLoader.exists("res://assets/textures/rough_linen/Diffuse.jpg"):
		mat_linen.albedo_texture = load("res://assets/textures/rough_linen/Diffuse.jpg")
		mat_linen.uv1_scale = Vector3(4.0, 8.0, 4.0)
	if ResourceLoader.exists("res://assets/textures/rough_linen/nor_gl.jpg"):
		mat_linen.normal_enabled = true
		mat_linen.normal_texture = load("res://assets/textures/rough_linen/nor_gl.jpg")
		mat_linen.normal_scale = 0.35
	var mat_rod := StandardMaterial3D.new()
	mat_rod.albedo_color = Color(0.15, 0.16, 0.18, 1.0)
	mat_rod.metallic = 0.72
	mat_rod.roughness = 0.35

	# Curtain track across north window header
	decor.add_child(_box(Vector3(HALF_W * 2.0 - 0.5, 0.035, 0.035), mat_rod, Vector3(0.0, FLOOR_Y + EAVE_H - 0.24, -HALF_D + 0.22), false))

	# Pleated linen curtain stacks at far-west (-5.20) and far-east (+5.28) window edges (never blocking the lake view!)
	for base_x: float in [-5.18, 5.24]:
		for pi in range(5):
			var px := base_x + (float(pi) - 2.0) * 0.105
			var pz := -HALF_D + 0.24 + (0.045 if pi % 2 == 0 else -0.025)
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.062
			cyl.bottom_radius = 0.072
			cyl.height = EAVE_H - 0.30
			cyl.radial_segments = 12
			var mi := MeshInstance3D.new()
			mi.mesh = cyl
			mi.material_override = mat_linen
			mi.position = Vector3(px, FLOOR_Y + (EAVE_H - 0.30) * 0.5 + 0.02, pz)
			decor.add_child(mi)


func _build_curated_furniture() -> void:
	# Curated High-Quality Furniture Ensemble across Great Room, Dining, Deck & Master Bedroom Suite
	var group := Node3D.new()
	group.name = "CuratedFurniture"
	_root.add_child(group)

	# Format: [catalog_id, local_pos, rot_y, scale_vec, seat_info_or_null]
	var specs: Array[Array] = [
		# --- Zone 1: Panoramic Living Room (facing Lake & Stone Fireplace) ---
		["cat_shaggy_rug", Vector3(-1.35, FLOOR_Y + 0.008, -0.35), 0.0, Vector3(1.58, 1.0, 1.58), null],
		["cat_modern_l_sofa", Vector3(-1.55, FLOOR_Y, 1.05), PI, Vector3(1.04, 1.02, 1.04), {
			"prompt": "坐在湖景转角沙发上欣赏风景",
			"local_pos": Vector3(-1.35, FLOOR_Y + 0.44, 1.02),
			"look_yaw": 0.0,
			"pitch": -0.02,
			"radius": 2.45,
		}],
		["cat_cc0_modern_armchair", Vector3(-3.35, FLOOR_Y, -1.25), -0.68, Vector3(1.10, 1.10, 1.10), {
			"prompt": "坐在壁炉旁扶手椅休憩",
			"local_pos": Vector3(-3.28, FLOOR_Y + 0.42, -1.18),
			"look_yaw": 0.72,
			"pitch": -0.02,
			"radius": 1.85,
		}],
		["cat_cc0_lounge_chair", Vector3(1.42, FLOOR_Y, -0.78), -0.68, Vector3(1.08, 1.08, 1.08), {
			"prompt": "坐在临窗休闲椅看湖",
			"local_pos": Vector3(1.36, FLOOR_Y + 0.42, -0.72),
			"look_yaw": 0.45,
			"pitch": -0.02,
			"radius": 1.85,
		}],
		["cat_cc0_round_coffee_table", Vector3(-1.35, FLOOR_Y, -0.35), 0.0, Vector3(1.18, 1.05, 1.18), null],
		["cat_cc0_ottoman", Vector3(0.05, FLOOR_Y, 0.55), 0.35, Vector3(1.05, 1.02, 1.05), null],
		["cat_floor_lamp", Vector3(-3.05, FLOOR_Y, 1.48), 0.35, Vector3(1.05, 1.08, 1.05), null],
		["cat_cc0_ceiling_lamp", Vector3(-1.35, FLOOR_Y + 3.05, -0.35), 0.0, Vector3(1.25, 1.25, 1.25), null],

		# --- Zone 2: Botanical Framing (Reference 01 lush corner greenery) ---
		["cat_cc0_potted_tall", Vector3(-4.45, FLOOR_Y, -2.85), 0.5, Vector3(1.25, 1.32, 1.25), null],
		["cat_olive_tree_pot", Vector3(4.85, FLOOR_Y, -2.65), -0.4, Vector3(1.12, 1.18, 1.12), null],
		["cat_cc0_potted_monstera", Vector3(4.95, FLOOR_Y, 0.85), 1.2, Vector3(1.18, 1.18, 1.18), null],

		# --- Zone 3: Dining & Coffee Bar Nook (East-South) ---
		["cat_dining_table", Vector3(3.25, FLOOR_Y, 0.55), PI * 0.5, Vector3(1.18, 1.05, 1.18), null],
		["cat_cc0_modern_armchair", Vector3(2.35, FLOOR_Y, 0.55), PI * 0.5, Vector3(0.92, 0.96, 0.92), null],
		["cat_cc0_modern_armchair", Vector3(4.15, FLOOR_Y, 0.55), -PI * 0.5, Vector3(0.92, 0.96, 0.92), null],
		["cat_coffee_bar", Vector3(4.88, FLOOR_Y, 2.55), -PI * 0.5, Vector3(1.10, 1.05, 1.08), null],
		["cat_cc0_ceiling_lamp", Vector3(3.25, FLOOR_Y + 2.72, 0.55), 0.0, Vector3(1.05, 1.05, 1.05), null],

		# --- Zone 4: South Feature Wall ---
		["cat_cc0_modern_cabinet", Vector3(-2.25, FLOOR_Y, 3.22), PI, Vector3(1.22, 1.08, 1.08), null],
		["cat_cc0_desk_lamp", Vector3(-1.62, FLOOR_Y + 0.91, 3.22), -2.4, Vector3(1.0, 1.0, 1.0), null],

		# --- Zone 5: Cantilevered Lakeside Deck Lounge ---
		["cat_cc0_lounge_chair", Vector3(-2.65, FLOOR_Y - 0.02, -5.35), PI + 0.14, Vector3(1.06, 1.06, 1.06), {
			"prompt": "坐在湖畔露台椅吹风看湖",
			"local_pos": Vector3(-2.65, FLOOR_Y + 0.40, -5.35),
			"look_yaw": 0.14,
			"pitch": -0.02,
			"radius": 1.9,
		}],
		["cat_cc0_lounge_chair", Vector3(-0.95, FLOOR_Y - 0.02, -5.35), PI - 0.14, Vector3(1.06, 1.06, 1.06), null],

		# --- Zone 6: Private Master Lakeview Bedroom Suite Furnishings (Reference 10) ---
		["cat_woven_rug", Vector3(-8.80, FLOOR_Y + 0.008, 1.15), 0.0, Vector3(1.65, 1.0, 1.85), null],
		["cat_cozy_sofa", Vector3(-8.95, FLOOR_Y, -2.55), 0.18, Vector3(1.05, 1.02, 1.05), {
			"prompt": "坐在主卧临窗沙发观景",
			"local_pos": Vector3(-8.95, FLOOR_Y + 0.42, -2.55),
			"look_yaw": -0.18,
			"pitch": -0.02,
			"radius": 2.1,
		}],
		["cat_cc0_modern_coffee_table", Vector3(-8.95, FLOOR_Y, -1.45), 0.0, Vector3(0.92, 0.95, 0.92), null],
		["cat_olive_tree_pot", Vector3(-11.05, FLOOR_Y, -3.55), 0.4, Vector3(1.08, 1.12, 1.08), null],
		["cat_bookshelf", Vector3(-6.22, FLOOR_Y, -0.10), -PI * 0.5, Vector3(1.08, 1.10, 1.05), null],
	]

	var mat_rod := StandardMaterial3D.new()
	mat_rod.albedo_color = Color(0.14, 0.15, 0.17, 1.0)
	mat_rod.metallic = 0.72
	mat_rod.roughness = 0.35

	for idx in range(specs.size()):
		var sp: Array = specs[idx]
		var cid: String = str(sp[0])
		var pos: Vector3 = sp[1]
		var rot_y: float = float(sp[2])
		var scl: Vector3 = sp[3]
		var bp := CraftCatalog.get_by_id(cid)
		if bp.is_empty():
			continue
		var node := MeshBuilder.build_blueprint(bp, false)
		node.name = "Showcase_%02d_%s" % [idx, cid]
		node.position = pos
		node.rotation.y = rot_y
		node.scale = scl
		group.add_child(node)

		# Connect suspended ceiling lamps cleanly up to the vaulted timber ceiling
		if cid == "cat_cc0_ceiling_lamp":
			var rod_h := (FLOOR_Y + RIDGE_H - absf(pos.x) * ((RIDGE_H - EAVE_H) / HALF_W)) - (pos.y + 0.75)
			if rod_h > 0.08:
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.012
				cyl.bottom_radius = 0.012
				cyl.height = rod_h
				var rod := MeshInstance3D.new()
				rod.mesh = cyl
				rod.material_override = mat_rod
				rod.position = Vector3(pos.x, pos.y + 0.75 + rod_h * 0.5, pos.z)
				group.add_child(rod)

		if sp[4] is Dictionary:
			_seats.append(sp[4])


func _build_tabletop_vignettes() -> void:
	# Lived-in tactile micro-details on fireplace mantel & deck side table (round coffee table already includes candles)
	var vig := Node3D.new()
	vig.name = "TabletopVignettes"
	_root.add_child(vig)

	var mat_ceramic := StandardMaterial3D.new()
	mat_ceramic.albedo_color = Color(0.90, 0.87, 0.81, 1.0)
	mat_ceramic.roughness = 0.36
	var mat_ceramic_dark := StandardMaterial3D.new()
	mat_ceramic_dark.albedo_color = Color(0.28, 0.31, 0.29, 1.0)
	mat_ceramic_dark.roughness = 0.44

	# Ceramic vases on fireplace mantel (Y = FLOOR_Y + 1.565)
	var my := FLOOR_Y + 1.565
	for vz: float in [-0.95, 0.92]:
		var vm := CylinderMesh.new()
		vm.top_radius = 0.055
		vm.bottom_radius = 0.085
		vm.height = 0.26 if vz < 0.0 else 0.20
		var vi := MeshInstance3D.new()
		vi.mesh = vm
		vi.material_override = mat_ceramic if vz < 0.0 else mat_ceramic_dark
		vi.position = Vector3(-HALF_W + 0.78, my + vm.height * 0.5, vz)
		vig.add_child(vi)

	# Low outdoor teak side table between the two lakeside deck lounge chairs
	var mat_teak := ProceduralTextures.make_material(
		"wood_planks", Color(0.58, 0.45, 0.33, 1.0), 0.72, 0.0, Vector3(0.8, 0.8, 0.8), "wood_planks_normal", 0.55, true
	)
	vig.add_child(_box(Vector3(0.52, 0.42, 0.52), mat_teak, Vector3(-1.80, FLOOR_Y - 0.02 + 0.21, -5.35), false))


func _build_lakeside_vista() -> void:
	# Dedicated lakeside vista visible through the panoramic north & east windows:
	# Continuous sculpted alpine mountain range + dark conifer far-shore treeline + lakeside jetty (Reference 01, 04, 06)
	var vista := Node3D.new()
	vista.name = "LakesideVista"
	_root.add_child(vista)

	var mat_range := StandardMaterial3D.new()
	mat_range.vertex_color_use_as_albedo = true
	mat_range.roughness = 0.94
	mat_range.metallic = 0.02
	var bundle := ProceduralTextures.get_bundle()
	if bundle.has("stone_wall_normal") and bundle["stone_wall_normal"] is Texture2D:
		mat_range.normal_enabled = true
		mat_range.normal_texture = bundle["stone_wall_normal"]
		mat_range.normal_scale = 0.45
		mat_range.uv1_triplanar = true
		mat_range.uv1_scale = Vector3(0.05, 0.05, 0.05)

	# 1. Continuous panoramic sculpted alpine mountain range across the far lake (NO cones!)
	var range_mesh := _create_panoramic_mountain_range(290.0, 58.0, 38.0, 7711)
	var range_inst := MeshInstance3D.new()
	range_inst.mesh = range_mesh
	range_inst.material_override = mat_range
	range_inst.position = Vector3(0.0, -2.8, -112.0)
	range_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vista.add_child(range_inst)

	# 2. Closer dark-pine forested far shoreline ridge across the lake (Reference 01 treeline!)
	var shore_mesh := _create_forested_shore_ridge(240.0, 26.0, 11.5, 5209)
	var shore_inst := MeshInstance3D.new()
	shore_inst.mesh = shore_mesh
	shore_inst.material_override = mat_range
	shore_inst.position = Vector3(0.0, -2.2, -74.0)
	shore_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vista.add_child(shore_inst)

	# 3. Wooden lakeside jetty + warm bollard lantern visible from east corner window & deck (Reference 06)
	var mat_jetty := ProceduralTextures.make_material(
		"wood_planks", Color(0.55, 0.44, 0.34, 1.0), 0.80, 0.0, Vector3(0.55, 0.55, 0.55), "wood_planks_normal", 0.60, true
	)
	vista.add_child(_box(Vector3(1.65, 0.14, 7.6), mat_jetty, Vector3(9.4, 0.04, -10.8), false))
	for jz: float in [-7.6, -10.0, -12.4, -14.2]:
		for jx: float in [8.68, 10.12]:
			vista.add_child(_box(Vector3(0.14, 1.35, 0.14), mat_jetty, Vector3(jx, -0.35, jz), false))
	var mat_bollard := StandardMaterial3D.new()
	mat_bollard.albedo_color = Color(1.0, 0.90, 0.70, 1.0)
	mat_bollard.emission_enabled = true
	mat_bollard.emission = Color(1.0, 0.74, 0.40, 1.0)
	mat_bollard.emission_energy_multiplier = 2.6
	_emissive_mats.append(mat_bollard)
	vista.add_child(_box(Vector3(0.16, 0.24, 0.16), mat_bollard, Vector3(8.68, 0.44, -14.2), false))
	var jetty_light := OmniLight3D.new()
	jetty_light.light_color = Color(1.0, 0.76, 0.46, 1.0)
	jetty_light.light_energy = 0.8
	jetty_light.omni_range = 8.5
	jetty_light.omni_attenuation = 1.6
	jetty_light.position = Vector3(8.68, 0.65, -14.2)
	vista.add_child(jetty_light)
	_deck_lights.append(jetty_light)


func _build_lighting_and_probe() -> void:
	var lights := Node3D.new()
	lights.name = "ShowcaseLighting"
	_root.add_child(lights)

	# 1. Warm Stone Fireplace Hearth Light (primary cozy focal pool with soft shadow)
	_hearth_light = OmniLight3D.new()
	_hearth_light.name = "HearthLight"
	_hearth_light.light_color = Color(1.0, 0.62, 0.28, 1.0)
	_hearth_light.light_energy = 1.8
	_hearth_light.omni_range = 10.5
	_hearth_light.omni_attenuation = 1.45
	_hearth_light.shadow_enabled = true
	_hearth_light.shadow_bias = 0.04
	_hearth_light.shadow_blur = 2.6
	_hearth_light.position = Vector3(-HALF_W + 1.15, FLOOR_Y + 0.92, 0.0)
	lights.add_child(_hearth_light)

	# 2. Living & Dining Suspended Pendant Warm Pools (soft shadow on central living pendant)
	var living_pendant := OmniLight3D.new()
	living_pendant.light_color = Color(1.0, 0.84, 0.62, 1.0)
	living_pendant.light_energy = 1.0
	living_pendant.omni_range = 11.5
	living_pendant.omni_attenuation = 1.5
	living_pendant.shadow_enabled = true
	living_pendant.shadow_bias = 0.05
	living_pendant.shadow_blur = 2.8
	living_pendant.position = Vector3(-1.35, FLOOR_Y + 2.75, -0.35)
	lights.add_child(living_pendant)
	_cove_lights.append(living_pendant)

	var dining_pendant := OmniLight3D.new()
	dining_pendant.light_color = Color(1.0, 0.85, 0.64, 1.0)
	dining_pendant.light_energy = 0.85
	dining_pendant.omni_range = 9.5
	dining_pendant.omni_attenuation = 1.55
	dining_pendant.position = Vector3(3.25, FLOOR_Y + 2.48, 0.55)
	lights.add_child(dining_pendant)
	_cove_lights.append(dining_pendant)

	# 3. Subtle Indirect Ceiling Cove & Accent Lamps (no shadows for buttery performance)
	for ap: Vector3 in [
		Vector3(-2.6, FLOOR_Y + 3.25, 2.5),
		Vector3(2.2, FLOOR_Y + 3.25, -2.0),
		Vector3(-2.95, FLOOR_Y + 1.55, 1.45),
	]:
		var al := OmniLight3D.new()
		al.light_color = Color(1.0, 0.82, 0.56, 1.0)
		al.light_energy = 0.7
		al.omni_range = 7.8
		al.omni_attenuation = 1.65
		al.position = ap
		lights.add_child(al)
		_accent_lights.append(al)

	# 4. Exterior Lakeside Deck Eave Warm Spill (for dusk/night alpine lodge silhouette, Reference 05 & 06)
	for dp: Vector3 in [Vector3(-8.8, FLOOR_Y + 2.85, -HALF_D - 1.35), Vector3(-2.6, FLOOR_Y + 2.85, -HALF_D - 1.15), Vector3(2.6, FLOOR_Y + 2.85, -HALF_D - 1.15)]:
		var dl := OmniLight3D.new()
		dl.light_color = Color(1.0, 0.78, 0.48, 1.0)
		dl.light_energy = 0.55
		dl.omni_range = 8.0
		dl.omni_attenuation = 1.65
		dl.position = dp
		lights.add_child(dl)
		_deck_lights.append(dl)

	# 4b. Master Bedroom Suite Warm Pin-Spot & Bedside Lamps (Reference 10 cozy twilight atmosphere)
	var bed_main := OmniLight3D.new()
	bed_main.light_color = Color(1.0, 0.82, 0.56, 1.0)
	bed_main.light_energy = 0.85
	bed_main.omni_range = 9.5
	bed_main.omni_attenuation = 1.6
	bed_main.position = Vector3(-8.8, FLOOR_Y + 2.85, 0.2)
	lights.add_child(bed_main)
	_cove_lights.append(bed_main)

	for bpos: Vector3 in [
		Vector3(-7.45, FLOOR_Y + 0.95, 2.95),
		Vector3(-10.15, FLOOR_Y + 0.95, 2.95),
		Vector3(-6.2, FLOOR_Y + 2.85, 2.55),
	]:
		var bl := OmniLight3D.new()
		bl.light_color = Color(1.0, 0.78, 0.48, 1.0)
		bl.light_energy = 0.65
		bl.omni_range = 6.2
		bl.omni_attenuation = 1.7
		bl.position = bpos
		lights.add_child(bl)
		_accent_lights.append(bl)

	# 5. Interior ReflectionProbe covering BOTH Great Room & Master Bedroom Suite
	_reflection_probe = ReflectionProbe.new()
	_reflection_probe.name = "ShowcaseReflectionProbe"
	_reflection_probe.size = Vector3((HALF_W - BED_WEST_X) + 4.0, RIDGE_H + 2.5, HALF_D * 2.0 + 5.5)
	_reflection_probe.position = Vector3((HALF_W + BED_WEST_X) * 0.5, FLOOR_Y + RIDGE_H * 0.48, -0.8)
	_reflection_probe.intensity = 1.05
	_reflection_probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	_reflection_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	lights.add_child(_reflection_probe)


func _make_architectural_glass() -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = WINDOW_RAIN_SHADER
	sm.set_shader_parameter("tint_color", Color(0.84, 0.91, 0.96, 0.14))
	sm.set_shader_parameter("rain_amount", 0.0)
	_window_rain_mats.append(sm)
	return sm


func _make_railing_glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.80, 0.90, 0.95, 0.18)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.metallic = 0.06
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build_gable_triangle_mesh(half_w: float, height: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-half_w, 0.0, 0.0)
	var b := Vector3(half_w, 0.0, 0.0)
	var c := Vector3(0.0, height, 0.0)
	# Front & back faces
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(a)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(b)
	st.set_uv(Vector2(0.5, 0.0))
	st.add_vertex(c)

	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(a)
	st.set_uv(Vector2(0.5, 0.0))
	st.add_vertex(c)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(b)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi


func _create_panoramic_mountain_range(width: float, depth: float, max_height: float, seed_val: int) -> ArrayMesh:
	var n1 := FastNoiseLite.new()
	n1.seed = seed_val
	n1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n1.frequency = 0.015
	n1.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n1.fractal_octaves = 4
	var n2 := FastNoiseLite.new()
	n2.seed = seed_val + 97
	n2.frequency = 0.045
	n2.fractal_octaves = 3

	var nx := 96
	var nz := 20
	var forest_col := Color(0.11, 0.19, 0.15, 1.0)
	var rock_col := Color(0.22, 0.27, 0.33, 1.0)
	var snow_col := Color(0.86, 0.90, 0.95, 1.0)

	var grid: Array[Array] = []
	for iz in range(nz + 1):
		var tz := float(iz) / float(nz)
		var z := (tz - 0.5) * depth
		var z_env := sin(tz * PI)
		z_env = pow(maxf(0.0, z_env), 0.75)
		var row: Array[Vector3] = []
		for ix in range(nx + 1):
			var tx := float(ix) / float(nx)
			var x := (tx - 0.5) * width
			var edge_env := smoothstep(0.0, 0.14, tx) * smoothstep(1.0, 0.86, tx)
			var r := clampf((n1.get_noise_2d(x, z) + 0.55) * 0.78, 0.0, 1.2)
			var detail := (n2.get_noise_2d(x, z) + 0.5) * 0.24
			# Natural asymmetric alpine valleys & high crests
			var macro := 0.58 + 0.42 * sin(tx * PI * 3.2 + 0.7) * cos(tx * PI * 1.6 - 0.4)
			var h := maxf(0.0, (r * macro + detail * 0.45) * max_height * z_env * edge_env)
			row.append(Vector3(x, h, z))
		grid.append(row)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(nz):
		for ix in range(nx):
			var v00: Vector3 = grid[iz][ix]
			var v10: Vector3 = grid[iz][ix + 1]
			var v01: Vector3 = grid[iz + 1][ix]
			var v11: Vector3 = grid[iz + 1][ix + 1]
			for tri: Array in [[v00, v10, v01], [v10, v11, v01]]:
				for v: Vector3 in tri:
					var h_norm := clampf(v.y / max_height, 0.0, 1.0)
					var snow_n := n2.get_noise_2d(v.x * 1.4, v.z * 1.4) * 0.10
					var col := forest_col.lerp(rock_col, smoothstep(0.14, 0.46, h_norm))
					col = col.lerp(snow_col, smoothstep(0.54 + snow_n, 0.78 + snow_n, h_norm))
					st.set_color(col)
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _create_forested_shore_ridge(width: float, depth: float, max_height: float, seed_val: int) -> ArrayMesh:
	var n1 := FastNoiseLite.new()
	n1.seed = seed_val
	n1.frequency = 0.022
	n1.fractal_octaves = 3
	var n_tree := FastNoiseLite.new()
	n_tree.seed = seed_val + 33
	n_tree.frequency = 0.18
	n_tree.fractal_octaves = 2

	var nx := 96
	var nz := 10
	var dark_pine := Color(0.08, 0.16, 0.12, 1.0)
	var mid_pine := Color(0.13, 0.23, 0.16, 1.0)

	var grid: Array[Array] = []
	for iz in range(nz + 1):
		var tz := float(iz) / float(nz)
		var z := (tz - 0.5) * depth
		var z_env := sin(tz * PI)
		var row: Array[Vector3] = []
		for ix in range(nx + 1):
			var tx := float(ix) / float(nx)
			var x := (tx - 0.5) * width
			var edge_env := smoothstep(0.0, 0.12, tx) * smoothstep(1.0, 0.88, tx)
			var base_h := (n1.get_noise_2d(x, z) * 0.5 + 0.55) * max_height
			var canopy_jagged := absf(n_tree.get_noise_2d(x, z)) * 2.4
			var h := maxf(0.0, (base_h + canopy_jagged) * z_env * edge_env)
			row.append(Vector3(x, h, z))
		grid.append(row)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(nz):
		for ix in range(nx):
			var v00: Vector3 = grid[iz][ix]
			var v10: Vector3 = grid[iz][ix + 1]
			var v01: Vector3 = grid[iz + 1][ix]
			var v11: Vector3 = grid[iz + 1][ix + 1]
			for tri: Array in [[v00, v10, v01], [v10, v11, v01]]:
				for v: Vector3 in tri:
					var col := dark_pine.lerp(mid_pine, clampf(v.y / max_height, 0.0, 1.0))
					st.set_color(col)
					st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func _generate_alpine_painting_texture() -> ImageTexture:
	# Painterly sunset alpine lake & pine landscape canvas for the stone fireplace mantel
	var w := 192
	var h := 128
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var sky_top := Color(0.24, 0.34, 0.48)
	var sky_mid := Color(0.74, 0.58, 0.48)
	var sky_low := Color(0.95, 0.76, 0.52)
	var mtn_far := Color(0.26, 0.31, 0.40)
	var mtn_near := Color(0.17, 0.23, 0.25)
	var water_top := Color(0.46, 0.45, 0.48)
	var water_bot := Color(0.18, 0.24, 0.28)
	var pine_col := Color(0.09, 0.14, 0.12)

	for y in range(h):
		var ty := float(y) / float(h - 1)
		for x in range(w):
			var tx := float(x) / float(w - 1)
			var col: Color
			if ty < 0.58:
				var st := ty / 0.58
				col = sky_top.lerp(sky_mid, smoothstep(0.0, 0.65, st)).lerp(sky_low, smoothstep(0.55, 1.0, st))
				# Subtle warm sun disc glow near right-center horizon
				var sd := Vector2((tx - 0.62) * 1.5, ty - 0.47).length()
				col = col.lerp(Color(1.0, 0.90, 0.70), clampf(1.0 - sd / 0.28, 0.0, 1.0) * 0.55)
				# Far mountain silhouette
				var m1 := 0.54 - (0.14 * exp(-pow((tx - 0.28) * 4.5, 2.0)) + 0.18 * exp(-pow((tx - 0.56) * 3.8, 2.0)) + 0.12 * exp(-pow((tx - 0.84) * 4.2, 2.0)))
				if ty > m1:
					col = mtn_far.lerp(Color(0.84, 0.80, 0.76), clampf((m1 + 0.04 - ty) * 18.0, 0.0, 0.45))
				# Near forested ridge
				var m2 := 0.57 - (0.06 * sin(tx * 11.0 + 0.5) * 0.5 + 0.045 + 0.04 * exp(-pow((tx - 0.16) * 5.0, 2.0)))
				if ty > m2:
					col = mtn_near
			else:
				var wt := (ty - 0.58) / 0.42
				col = water_top.lerp(water_bot, wt)
				var shimmer := exp(-pow((tx - 0.62) * 5.5, 2.0)) * (0.55 + 0.35 * sin(float(y) * 1.7 + tx * 24.0))
				col = col.lerp(Color(0.96, 0.78, 0.54), clampf(shimmer * (1.0 - wt * 0.5), 0.0, 0.65))
			# Framing foreground pines on left & right margins
			if tx < 0.15 and ty > 0.32 + tx * 1.8 + sin(tx * 45.0) * 0.03:
				col = pine_col
			if tx > 0.86 and ty > 0.36 + (1.0 - tx) * 1.6 + cos(tx * 42.0) * 0.03:
				col = pine_col
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _box(size: Vector3, mat: Material, pos: Vector3, with_collider: bool, col_layer: int = Cabin.LAYER_WORLD) -> Node3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if with_collider:
		var sb := StaticBody3D.new()
		sb.collision_layer = col_layer
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi
