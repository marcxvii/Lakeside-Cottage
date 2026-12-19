class_name ItemIcons
extends RefCounted

## Procedural crisp 64x64 2D item icons for tools, materials, and exploration relics.
## Used by the Minecraft-style 4-slot hotbar and graphical grid backpack.

const ICON_SIZE := 64
static var _cache: Dictionary = {}


static func get_icon(item_id: String) -> Texture2D:
	if _cache.has(item_id):
		return _cache[item_id] as Texture2D
	var img := Image.create_empty(ICON_SIZE, ICON_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	match item_id:
		"axe":
			_draw_axe(img)
		"pickaxe":
			_draw_pickaxe(img)
		"crowbar":
			_draw_crowbar(img)
		"flashlight":
			_draw_flashlight(img)
		"hammer", "roller":
			_draw_line(img, 25, 19, 40, 55, 7, Color("#d49354"))
			_draw_line(img, 10, 26, 43, 12, 13 if item_id == "roller" else 9,
				Color("#fff3ce") if item_id == "roller" else Color("#93a9bc"))
		"mop":
			_draw_mop(img)
		"none", "hand":
			_draw_hand(img)
		"driftwood":
			_draw_driftwood(img)
		"weathered_stone":
			_draw_stone(img)
		"salvaged_glass":
			_draw_glass(img)
		"scrap_metal":
			_draw_metal(img)
		"rough_fabric":
			_draw_fabric(img)
		"copper_wire":
			_draw_copper(img)
		"relic_tube":
			_draw_relic_tube(img)
		"relic_stained_glass":
			_draw_relic_stained(img)
		"relic_postcard":
			_draw_relic_postcard(img)
		"relic_boat_ticket":
			_draw_relic_boat_ticket(img)
		"relic_frozen_key":
			_draw_relic_frozen_key(img)
		"relic_maple_jar":
			_draw_relic_maple_jar(img)
		"relic_compass":
			_draw_relic_compass(img)
		"relic_bamboo_chime":
			_draw_relic_bamboo_chime(img)
		"relic_neon_tube":
			_draw_relic_neon_tube(img)
		"relic_snow_bell":
			_draw_relic_snow_bell(img)
		"relic_tape_lake", "relic_tape_snow", "relic_tape_maple", "relic_tape_coast", "relic_tape_bamboo", "relic_tape_city":
			_draw_relic_cassette(img, item_id)
		_:
			_draw_box(img, 18, 18, 28, 28, Color(0.72, 0.78, 0.86), Color(0.30, 0.36, 0.44))

	var tex := ImageTexture.create_from_image(img)
	_cache[item_id] = tex
	return tex


static func _set_px(img: Image, x: int, y: int, col: Color) -> void:
	if x >= 0 and x < ICON_SIZE and y >= 0 and y < ICON_SIZE:
		if col.a >= 0.99:
			img.set_pixel(x, y, col)
		elif col.a > 0.01:
			var bg := img.get_pixel(x, y)
			var a := col.a
			var out := Color(
				bg.r * (1.0 - a) + col.r * a,
				bg.g * (1.0 - a) + col.g * a,
				bg.b * (1.0 - a) + col.b * a,
				minf(1.0, bg.a + a * (1.0 - bg.a))
			)
			img.set_pixel(x, y, out)


static func _draw_disc(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	var r2 := r * r
	for y in range(int(floorf(cy - r)), int(ceilf(cy + r)) + 1):
		for x in range(int(floorf(cx - r)), int(ceilf(cx + r)) + 1):
			var dx := float(x) + 0.5 - cx
			var dy := float(y) + 0.5 - cy
			if dx * dx + dy * dy <= r2:
				_set_px(img, x, y, col)


static func _draw_line(img: Image, x0: float, y0: float, x1: float, y1: float, thickness: float, col: Color) -> void:
	var steps := int(maxf(absf(x1 - x0), absf(y1 - y0)) * 2.0) + 1
	var r := thickness * 0.5
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		_draw_disc(img, lerpf(x0, x1, t), lerpf(y0, y1, t), r, col)


static func _draw_box(img: Image, x: int, y: int, w: int, h: int, fill_c: Color, border_c: Color) -> void:
	for py in range(y, y + h):
		for px in range(x, x + w):
			var is_edge := px == x or px == x + w - 1 or py == y or py == y + h - 1
			_set_px(img, px, py, border_c if is_edge else fill_c)


static func _draw_axe(img: Image) -> void:
	# Diagonal oak handle
	_draw_line(img, 14, 52, 46, 18, 7.5, Color(0.36, 0.21, 0.11))
	_draw_line(img, 14, 52, 46, 18, 4.8, Color(0.68, 0.44, 0.24))
	# Steel axe head
	for y in range(10, 34):
		for x in range(28, 54):
			var dx := float(x - 40)
			var dy := float(y - 22)
			var dist := sqrt(dx * dx + dy * dy)
			if dist < 14.5 and (x - y) > 2 and (x + y) > 48:
				var edge := dist > 11.8
				var col := Color(0.92, 0.96, 1.0) if edge else Color(0.64, 0.70, 0.78)
				_set_px(img, x, y, col)
	# Axe collar
	_draw_line(img, 36, 26, 44, 18, 7.0, Color(0.45, 0.50, 0.56))


static func _draw_pickaxe(img: Image) -> void:
	# Handle
	_draw_line(img, 14, 52, 46, 20, 7.0, Color(0.34, 0.20, 0.10))
	_draw_line(img, 14, 52, 46, 20, 4.5, Color(0.66, 0.43, 0.23))
	# Curved pick head
	_draw_line(img, 24, 13, 44, 21, 7.5, Color(0.38, 0.44, 0.52))
	_draw_line(img, 24, 13, 44, 21, 4.5, Color(0.76, 0.84, 0.92))
	_draw_line(img, 44, 21, 52, 40, 7.5, Color(0.38, 0.44, 0.52))
	_draw_line(img, 44, 21, 52, 40, 4.5, Color(0.76, 0.84, 0.92))
	# Bright tips
	_draw_disc(img, 22, 13, 2.8, Color(0.95, 0.98, 1.0))
	_draw_disc(img, 52, 42, 2.8, Color(0.95, 0.98, 1.0))


static func _draw_crowbar(img: Image) -> void:
	# Red steel shaft
	_draw_line(img, 16, 48, 44, 18, 7.5, Color(0.44, 0.14, 0.12))
	_draw_line(img, 16, 48, 44, 18, 4.8, Color(0.86, 0.28, 0.22))
	# Curved top hook
	_draw_line(img, 44, 18, 51, 20, 6.2, Color(0.78, 0.82, 0.86))
	_draw_line(img, 51, 20, 52, 27, 5.2, Color(0.92, 0.95, 0.98))
	# Flat bottom pry tip
	_draw_line(img, 16, 48, 11, 52, 6.2, Color(0.84, 0.88, 0.92))


static func _draw_flashlight(img: Image) -> void:
	# Warm light cone glow
	for y in range(6, 36):
		for x in range(30, 62):
			var dx := float(x - 42)
			var dy := float(y - 22)
			var d := sqrt(dx * dx + dy * dy)
			if d < 18.0 and (x - y) > 10:
				var a := clampf(1.0 - d / 18.0, 0.0, 1.0) * 0.48
				_set_px(img, x, y, Color(1.0, 0.92, 0.56, a))
	# Body
	_draw_line(img, 14, 48, 36, 26, 12.0, Color(0.18, 0.22, 0.28))
	_draw_line(img, 14, 48, 36, 26, 8.2, Color(0.32, 0.37, 0.45))
	# Head bezel
	_draw_line(img, 34, 28, 42, 20, 16.0, Color(0.76, 0.60, 0.30))
	_draw_disc(img, 43, 19, 6.2, Color(1.0, 0.96, 0.78))


static func _draw_mop(img: Image) -> void:
	# Diagonal wooden handle
	_draw_line(img, 46, 10, 26, 42, 6.0, Color(0.40, 0.28, 0.16))
	_draw_line(img, 46, 10, 26, 42, 3.6, Color(0.72, 0.54, 0.34))
	# Steel clamp
	_draw_line(img, 18, 42, 38, 44, 7.0, Color(0.46, 0.52, 0.58))
	_draw_line(img, 18, 42, 38, 44, 3.6, Color(0.78, 0.84, 0.90))
	# Cotton strands
	for i in range(7):
		var x0 := 15.0 + float(i) * 3.6
		var sway := 2.4 * sin(float(i) * 1.4)
		_draw_line(img, x0, 46, x0 + 1.5 + sway, 58.0 - absf(sway) * 0.6, 3.4, Color(0.80, 0.84, 0.88))
		_draw_line(img, x0, 46, x0 + 1.5 + sway, 58.0 - absf(sway) * 0.6, 1.8, Color(0.97, 0.97, 0.94))
	# Foam bubble
	_draw_disc(img, 50, 46, 5.2, Color(0.82, 0.94, 1.0, 0.92))
	_draw_disc(img, 48.4, 44.4, 1.6, Color(1.0, 1.0, 1.0))


static func _draw_hand(img: Image) -> void:
	var skin_out := Color(0.76, 0.55, 0.42)
	var skin := Color(0.96, 0.79, 0.66)
	# Cute rounded palm
	_draw_disc(img, 33, 39, 13.5, skin_out)
	_draw_disc(img, 33, 39, 11.2, skin)
	# 4 cute fingers + thumb
	_draw_line(img, 24, 32, 22, 18, 7.2, skin_out)
	_draw_line(img, 24, 32, 22, 18, 4.8, skin)
	_draw_line(img, 31, 30, 31, 14, 7.2, skin_out)
	_draw_line(img, 31, 30, 31, 14, 4.8, skin)
	_draw_line(img, 38, 31, 40, 16, 7.2, skin_out)
	_draw_line(img, 38, 31, 40, 16, 4.8, skin)
	_draw_line(img, 44, 35, 48, 23, 6.6, skin_out)
	_draw_line(img, 44, 35, 48, 23, 4.4, skin)
	_draw_line(img, 22, 42, 14, 35, 7.0, skin_out)
	_draw_line(img, 22, 42, 14, 35, 4.6, skin)


static func _draw_driftwood(img: Image) -> void:
	# Stacked timber logs
	_draw_line(img, 14, 44, 48, 40, 13.0, Color(0.38, 0.24, 0.13))
	_draw_line(img, 14, 44, 48, 40, 9.5, Color(0.68, 0.46, 0.26))
	_draw_disc(img, 48, 40, 5.2, Color(0.86, 0.70, 0.48))
	_draw_line(img, 16, 30, 46, 26, 12.5, Color(0.36, 0.22, 0.12))
	_draw_line(img, 16, 30, 46, 26, 9.0, Color(0.74, 0.52, 0.30))
	_draw_disc(img, 46, 26, 5.0, Color(0.90, 0.74, 0.52))


static func _draw_stone(img: Image) -> void:
	# Faceted rock cluster
	_draw_disc(img, 32, 36, 16.5, Color(0.38, 0.42, 0.46))
	_draw_disc(img, 30, 33, 13.5, Color(0.62, 0.66, 0.70))
	_draw_disc(img, 26, 28, 7.5, Color(0.78, 0.82, 0.86))
	_draw_disc(img, 44, 42, 9.5, Color(0.48, 0.52, 0.57))
	_draw_disc(img, 42, 40, 6.5, Color(0.70, 0.74, 0.78))


static func _draw_glass(img: Image) -> void:
	_draw_box(img, 15, 13, 34, 38, Color(0.54, 0.84, 0.96, 0.82), Color(0.86, 0.96, 1.0))
	_draw_line(img, 21, 20, 31, 18, 2.5, Color(1.0, 1.0, 1.0, 0.85))
	_draw_line(img, 22, 38, 41, 22, 3.2, Color(1.0, 1.0, 1.0, 0.62))
	_draw_line(img, 28, 43, 43, 31, 2.2, Color(1.0, 1.0, 1.0, 0.55))


static func _draw_metal(img: Image) -> void:
	# Steel plate + gear ring
	_draw_box(img, 14, 24, 36, 24, Color(0.56, 0.62, 0.70), Color(0.32, 0.36, 0.42))
	_draw_disc(img, 20, 30, 2.2, Color(0.84, 0.88, 0.94))
	_draw_disc(img, 44, 30, 2.2, Color(0.84, 0.88, 0.94))
	_draw_disc(img, 32, 22, 11.0, Color(0.46, 0.52, 0.60))
	_draw_disc(img, 32, 22, 7.5, Color(0.76, 0.82, 0.90))
	_draw_disc(img, 32, 22, 3.5, Color(0.24, 0.28, 0.34))


static func _draw_fabric(img: Image) -> void:
	# Folded warm linen cloth
	_draw_box(img, 14, 18, 36, 30, Color(0.84, 0.76, 0.60), Color(0.56, 0.48, 0.36))
	for y in range(22, 46, 5):
		_draw_line(img, 17, y, 47, y, 1.2, Color(0.68, 0.60, 0.46, 0.65))
	for x in range(19, 48, 6):
		_draw_line(img, x, 20, x, 46, 1.2, Color(0.94, 0.88, 0.74, 0.55))


static func _draw_copper(img: Image) -> void:
	# Coiled copper wire spool
	_draw_disc(img, 32, 32, 18.0, Color(0.62, 0.34, 0.16))
	_draw_disc(img, 32, 32, 15.0, Color(0.92, 0.58, 0.30))
	_draw_disc(img, 32, 32, 11.0, Color(0.74, 0.42, 0.20))
	_draw_disc(img, 32, 32, 7.5, Color(0.14, 0.18, 0.24))
	_draw_line(img, 45, 42, 54, 50, 3.4, Color(0.96, 0.68, 0.38))


static func _draw_relic_tube(img: Image) -> void:
	_draw_disc(img, 32, 28, 15.0, Color(1.0, 0.78, 0.36, 0.32))
	_draw_box(img, 24, 38, 16, 12, Color(0.42, 0.46, 0.52), Color(0.24, 0.28, 0.32))
	_draw_disc(img, 32, 26, 10.5, Color(0.86, 0.92, 0.96, 0.75))
	_draw_line(img, 32, 22, 32, 36, 3.5, Color(1.0, 0.72, 0.28))


static func _draw_relic_stained(img: Image) -> void:
	_draw_box(img, 18, 14, 28, 36, Color(0.32, 0.78, 0.88), Color(0.95, 0.82, 0.46))
	_draw_box(img, 24, 20, 16, 24, Color(0.96, 0.68, 0.34), Color(0.98, 0.92, 0.74))


static func _draw_relic_postcard(img: Image) -> void:
	_draw_box(img, 12, 18, 40, 28, Color(0.95, 0.92, 0.84), Color(0.68, 0.60, 0.48))
	_draw_box(img, 38, 22, 10, 10, Color(0.86, 0.38, 0.34), Color(0.98, 0.94, 0.86))
	_draw_line(img, 17, 26, 32, 26, 2.0, Color(0.48, 0.54, 0.62))
	_draw_line(img, 17, 33, 34, 33, 2.0, Color(0.48, 0.54, 0.62))
	_draw_line(img, 17, 40, 28, 40, 2.0, Color(0.48, 0.54, 0.62))


static func _draw_relic_boat_ticket(img: Image) -> void:
	_draw_box(img, 10, 20, 44, 24, Color(0.90, 0.80, 0.58), Color(0.58, 0.46, 0.30))
	_draw_line(img, 22, 20, 22, 44, 1.6, Color(0.58, 0.46, 0.30))
	_draw_disc(img, 36, 32, 6.0, Color(0.36, 0.56, 0.64, 0.85))
	_draw_line(img, 27, 28, 48, 28, 2.0, Color(0.52, 0.42, 0.30))
	_draw_line(img, 27, 36, 44, 36, 2.0, Color(0.52, 0.42, 0.30))


static func _draw_relic_frozen_key(img: Image) -> void:
	_draw_disc(img, 32, 32, 22.0, Color(0.76, 0.90, 0.98, 0.40))
	_draw_disc(img, 24, 24, 9.0, Color(0.88, 0.68, 0.36))
	_draw_disc(img, 24, 24, 4.2, Color(0.20, 0.22, 0.26, 0.90))
	_draw_line(img, 30, 30, 48, 48, 4.0, Color(0.88, 0.68, 0.36))
	_draw_line(img, 40, 38, 45, 33, 3.0, Color(0.88, 0.68, 0.36))
	_draw_line(img, 46, 44, 51, 39, 3.0, Color(0.88, 0.68, 0.36))


static func _draw_relic_maple_jar(img: Image) -> void:
	_draw_box(img, 18, 24, 28, 30, Color(0.76, 0.42, 0.24), Color(0.40, 0.20, 0.12))
	_draw_box(img, 22, 16, 20, 8, Color(0.92, 0.80, 0.56), Color(0.60, 0.48, 0.30))
	_draw_box(img, 20, 38, 24, 10, Color(0.92, 0.62, 0.26), Color(0.60, 0.34, 0.14))
	_draw_line(img, 26, 30, 38, 30, 2.0, Color(0.96, 0.86, 0.66))


static func _draw_relic_compass(img: Image) -> void:
	_draw_disc(img, 32, 32, 22.0, Color(0.86, 0.68, 0.36))
	_draw_disc(img, 32, 32, 17.0, Color(0.94, 0.92, 0.86))
	_draw_line(img, 32, 18, 32, 46, 2.0, Color(0.56, 0.48, 0.38))
	_draw_line(img, 18, 32, 46, 32, 2.0, Color(0.56, 0.48, 0.38))
	_draw_line(img, 32, 32, 42, 24, 3.6, Color(0.82, 0.30, 0.24))
	_draw_disc(img, 32, 32, 3.2, Color(0.32, 0.26, 0.20))


static func _draw_relic_bamboo_chime(img: Image) -> void:
	_draw_line(img, 32, 10, 32, 22, 2.4, Color(0.72, 0.62, 0.44))
	_draw_box(img, 22, 20, 20, 8, Color(0.52, 0.70, 0.38), Color(0.26, 0.40, 0.20))
	_draw_box(img, 20, 30, 7, 22, Color(0.56, 0.74, 0.42), Color(0.26, 0.40, 0.20))
	_draw_box(img, 29, 32, 7, 26, Color(0.52, 0.70, 0.38), Color(0.26, 0.40, 0.20))
	_draw_box(img, 38, 30, 7, 20, Color(0.56, 0.74, 0.42), Color(0.26, 0.40, 0.20))


static func _draw_relic_neon_tube(img: Image) -> void:
	_draw_box(img, 14, 16, 36, 26, Color(0.28, 0.26, 0.30), Color(0.12, 0.12, 0.14))
	_draw_line(img, 20, 38, 20, 22, 4.0, Color(1.0, 0.56, 0.34))
	_draw_line(img, 20, 22, 44, 22, 4.0, Color(1.0, 0.56, 0.34))
	_draw_line(img, 44, 22, 44, 36, 4.0, Color(1.0, 0.74, 0.44))
	_draw_disc(img, 30, 30, 14.0, Color(1.0, 0.50, 0.30, 0.18))


static func _draw_relic_cassette(img: Image, item_id: String) -> void:
	var shell := Color(0.24, 0.22, 0.22)
	match item_id:
		"relic_tape_lake":
			shell = Color(0.82, 0.62, 0.38)
		"relic_tape_snow":
			shell = Color(0.68, 0.80, 0.90)
		"relic_tape_maple":
			shell = Color(0.84, 0.42, 0.24)
		"relic_tape_coast":
			shell = Color(0.38, 0.60, 0.78)
		"relic_tape_bamboo":
			shell = Color(0.46, 0.70, 0.44)
		"relic_tape_city":
			shell = Color(0.80, 0.50, 0.38)
	_draw_box(img, 10, 18, 44, 30, shell, shell.darkened(0.34))
	_draw_box(img, 15, 21, 34, 12, Color(0.92, 0.88, 0.78), Color(0.52, 0.46, 0.38))
	_draw_box(img, 18, 36, 28, 8, Color(0.16, 0.15, 0.16), Color(0.08, 0.08, 0.09))
	_draw_disc(img, 24, 40, 3.4, shell.lightened(0.25))
	_draw_disc(img, 40, 40, 3.4, shell.lightened(0.25))
	_draw_disc(img, 24, 40, 1.2, Color(0.12, 0.11, 0.11))
	_draw_disc(img, 40, 40, 1.2, Color(0.12, 0.11, 0.11))
	_draw_box(img, 10, 52, 44, 3, shell.darkened(0.24), shell.darkened(0.40))


static func _draw_relic_snow_bell(img: Image) -> void:
	_draw_disc(img, 32, 50, 22.0, Color(0.86, 0.92, 0.98, 0.55))
	_draw_disc(img, 32, 30, 13.0, Color(0.90, 0.68, 0.32))
	_draw_box(img, 28, 10, 8, 10, Color(0.76, 0.56, 0.26), Color(0.46, 0.32, 0.14))
	_draw_disc(img, 32, 45, 4.6, Color(0.42, 0.28, 0.12))
	_draw_line(img, 21, 30, 43, 30, 2.0, Color(0.98, 0.86, 0.52))
	_draw_disc(img, 24, 20, 3.0, Color(1.0, 1.0, 1.0, 0.78))
