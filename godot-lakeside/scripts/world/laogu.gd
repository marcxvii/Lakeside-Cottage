extends RefCounted

## Old Gu, in millimetres. Rings run from sole to crown, facing +Z.
## Bake the tailoring and face into a single vertex-coloured surface.
const CANVAS := Color("955027")
const SEAM := Color("61331e")
const DENIM := Color("303e49")
const BOOT := Color("482e22")
const SKIN := Color("ae6946")
const HAIR := Color("544b42")
const GREY := Color("918778")
const INK := Color("201d1d")
const CAP := Color("384948")
const BRASS := Color("c39452")

var _mesh := SurfaceTool.new()
var _index := 0


func build() -> MeshInstance3D:
	_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1, 1]:
		_leg(side)
	_coat()
	_face()
	_mesh.generate_normals()
	var result := MeshInstance3D.new()
	result.name = "Gu"
	result.mesh = _mesh.commit()
	var cloth := StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.roughness = 0.88
	result.material_override = cloth
	return result


# Each row is [height, centre x, centre z, half-width, half-depth].
func _loft(color: Color, rows: Array, folds := 0.0, sides := 24) -> void:
	var start := _index
	for i in rows.size():
		var r: Array = rows[i]
		for j in sides:
			var a := TAU * j / sides
			var crease := sin(5.0 * a + i * 0.78) * folds
			var v := Vector3(r[1] + (r[3] + crease) * sin(a), r[0] + folds * sin(a * 2.0 + i), r[2] + (r[4] + crease) * cos(a))
			_mesh.set_color(color.darkened(clampf(0.04 - crease * 0.025, 0.0, 0.18)))
			_mesh.add_vertex(v * 0.001)
			_index += 1
			if i > 0:
				var b := start + (i - 1) * sides + j
				var c := start + (i - 1) * sides + (j + 1) % sides
				for k: int in [b, b + sides, c, c, b + sides, c + sides]:
					_mesh.add_index(k)


func _oval(color: Color, x: float, y: float, z: float, w: float, h: float, d: float, tilt := 0.0) -> void:
	var rows := []
	var steps := 4 if maxf(w,h) < 6.0 else 10
	for i in steps + 1:
		var a := (float(i) / steps - 0.5) * 3.13
		rows.append([y + h * sin(a), x + tilt * sin(a), z, w * cos(a), d * cos(a)])
	_loft(color, rows, 0.0, 6 if steps == 4 else 16)


func _leg(s: int) -> void:
	var x := s * 151
	var z := s * 46
	_loft(INK, [[0,x,z+40,1,1],[1,x,z+40,78,150],[32,x,z+40,79,151],[35,x,z+40,72,146]])
	_loft(BOOT, [[30,x,z+40,78,147],[65,x,z+44,80,146],[91,x,z+46,75,130],[104,x,z+24,72,106],[149,x,z,68,81],[197,x,z,71,79]])
	for i in 4:
		_oval(SEAM.lightened(0.16), x, 108+i*13, z+116-i*11, 47, 5, 6)
	_loft(DENIM, [[157,x,z,79,86],[172,x,z,86,92],[198,x,z,77,78],[218,x+s*7,z+3,89,89],
		[255,x,z,78,84],[385,x-s*8,z+10,84,93],[450,x-s*12,z+29,92,99],[472,x-s*14,z+19,84,92],
		[496,x-s*17,z+24,96,103],[538,x-s*21,z+21,94,104],[635,x-s*33,13,103,114],
		[779,s*104,0,115,128],[880,s*98,0,113,131],[973,s*94,0,101,116]], 4.2)
	_loft(DENIM.lightened(0.06), [[160,x,z,81,88],[168,x,z,83,90],[188,x,z,83,89]], 2.0)


func _coat() -> void:
	_loft(CANVAS, [[856,0,0,204,133],[864,0,0,232,154],[888,0,0,234,156],[942,0,2,224,155],
		[986,0,5,232,168],[1050,0,7,228,161],[1090,0,4,222,157],[1128,0,0,229,162],
		[1240,0,-6,241,157],[1335,0,-8,258,150],[1398,0,-8,245,139],[1436,0,-7,203,122],
		[1475,0,0,96,95],[1480,0,0,1,1]], 3.0)
	_loft(SEAM, [[858,0,0,232,155],[875,0,0,235,159]], 2.0)
	_loft(SKIN, [[1395,0,15,87,81],[1570,0,22,72,70]])
	_loft(CAP, [[1310,0,126,1,1],[1410,0,92,84,62],[1478,0,11,107,107],[1499,0,11,93,91],[1499,0,10,70,75]])
	for s: int in [-1,1]:
		# Rolled collar, flapped chest pockets and worn brass snaps.
		_loft(SEAM, [[1305,s*28,150,1,2],[1400,s*92,117,64,26],[1452,s*109,84,48,34],[1490,s*85,40,23,32]])
		_loft(CANVAS.darkened(0.13), [[1174,s*115,131,48,14],[1188,s*115,130,69,23],[1305,s*115,127,68,23]], 1.5)
		_loft(SEAM, [[1258,s*115,152,3,4],[1276,s*115,143,69,18],[1308,s*115,137,71,19],[1311,s*115,133,1,2]])
		_oval(BRASS,s*115,1283,162,8,8,4)
		# Elbows out, work gloves tucked into the lower pockets.
		_loft(CANVAS, [[962,s*174,127,56,63],[1010,s*202,108,72,78],[1075,s*260,55,77,90],
			[1118,s*288,12,83,94],[1140,s*298,0,76,88],[1164,s*300,-14,84,98],
			[1201,s*293,-19,79,94],[1302,s*265,-18,90,105],[1376,s*235,-15,87,103],
			[1416,s*220,-12,67,78],[1442,s*194,-8,20,30]], 3.6)
		_loft(SEAM, [[961,s*168,136,60,68],[1001,s*198,116,72,77]], 1.4)
		_oval(BOOT,s*151,950,144,57,64,52,s*29)
		_loft(CANVAS.darkened(0.09), [[884,s*127,136,78,33],[926,s*127,143,87,54],[973,s*125,148,80,53]])
		_loft(SEAM, [[955,s*126,148,81,54],[976,s*126,149,83,55],[978,s*126,148,77,50]])
	_loft(SEAM, [[864,0,154,18,8],[990,0,170,19,9],[1140,0,163,18,9],[1340,0,144,18,10]])
	for i in 6:
		_oval(BRASS,0,902+i*80,171+10*sin(i*0.87),8,9,5)


func _face() -> void:
	_loft(SKIN, [[1485,0,80,26,46],[1511,0,62,70,81],[1550,0,50,89,103],
		[1598,0,40,102,111],[1632,0,35,102,106],[1659,0,30,102,116],
		[1710,0,18,105,118],[1760,0,13,97,102],[1793,0,17,4,4]])
	_oval(HAIR,0,1650,-33,109,118,94)
	# Grey jaw, lower lip, cheek planes and a drooping moustache.
	_loft(HAIR, [[1468,0,95,6,9],[1481,0,92,53,67],[1512,0,66,87,99],[1556,0,44,97,105],[1596,0,18,100,78]], 1.8)
	_oval(INK,0,1535,163,40,5,6)
	_oval(SKIN.darkened(0.28),0,1528,162,27,6,5)
	for s: int in [-1,1]:
		_oval(SKIN,s*103,1599,16,22,42,25,s*6)
		_oval(SKIN.darkened(0.32),s*111,1602,34,10,24,9)
		_oval(GREY,s*96,1644,36,14,63,39,s*6)
		_oval(SKIN,s*50,1593,118,42,31,23)
		_oval(SEAM,s*43,1623,136,26,12,10)
		_oval(Color("d7bf9f"),s*43,1624,141,20,7,7)
		_oval(INK,s*42,1624,148,8,8,4)
		_oval(Color.WHITE,s*42-2,1627,152,2,2,1)
		_oval(HAIR,s*45,1646+s*2,139,31,8,12,s*11)
		_oval(GREY,s*31,1552,160,27,18,15,-s*16)
		for i in 6:
			_oval(GREY.darkened(0.2),s*(9+i*10),1497+i*4,158-i*3,6,18,4,s*3)
	_loft(SKIN, [[1564,0,161,12,15],[1576,0,164,27,27],[1591,0,166,22,28],[1649,0,133,13,13]])
	for s: int in [-1,1]:
		_oval(SEAM,s*14,1574,184,6,3,4)
		# Thin reading glasses sit below his brows.
		for j in 36:
			var a := TAU * j / 36.0
			_oval(INK,s*(48+33*cos(a)),1615+24*sin(a),162-8*cos(a),4,3,3)
		_oval(INK,s*90,1622,102,4,4,60)
		_oval(INK,s*85,1620,156,8,4,4)
	_oval(INK,0,1623,172,19,3,4)
	# Faded peaked work cap with an ochre seam.
	_loft(CAP, [[1668,0,12,105,128],[1677,0,13,116,135],[1707,0,13,118,136],
		[1734,0,9,131,144],[1768,0,3,117,132],[1798,0,0,78,85],[1809,0,0,1,1]], 1.8)
	_loft(SEAM, [[1699,0,13,120,138],[1706,0,13,120,138]])
	_oval(CAP,0,1676,133,116,10,87)
	_oval(BRASS,0,1809,0,15,6,14)
