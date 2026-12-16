extends AssetPack
# Buildings and architectural pieces (post-Soviet residential: plaster blocks, garages, sheds).

const CAT: String = "Buildings & Architecture"

func get_assets() -> Array[AssetDef]:
	var out: Array[AssetDef] = []
	out.append(def("apartment_block", "Apartment Block", CAT, _b_block)
		.vec3("size", "Size", Vector3(18.0, 14.0, 10.0), 3.0, 120.0).choice("material", "Facade", "plaster", ObjectKit.MATERIALS)
		.toggle("windows", "Windows", true).num("lit_ratio", "Lit windows", 0.2, 0.0, 1.0, 0.05).toggle("balconies", "Balconies (-Z face)", true)
		.whole("seed", "Variation seed", 1, 0, 9999).collision())
	out.append(def("brick_building", "Brick Building", CAT, _b_brick).vec3("size", "Size", Vector3(8.0, 3.2, 6.0), 2.0, 60.0).toggle("door", "Dark doorway", true).collision())
	out.append(def("garage", "Garage (lockup)", CAT, _b_garage).num("width", "Width", 3.3, 2.5, 6.0).color("tint", "Paint tint", Color(1, 1, 1)).collision())
	out.append(def("garage_row", "Garage Row", CAT, _b_garage_row).whole("count", "Garages", 6, 1, 16).num("width", "Width each", 3.3, 2.5, 6.0).collision())
	out.append(def("shed_cage", "Wire-Cage Shed", CAT, _b_shed).num("width", "Width", 6.5, 3.0, 20.0).num("depth", "Depth", 4.5, 3.0, 20.0).num("height", "Roof height", 2.2, 1.8, 4.0).toggle("collide", "Collision", true))
	out.append(def("arch_wall", "Archway Wall", CAT, _b_arch).num("width", "Width", 9.0, 4.0, 30.0).num("height", "Height", 7.0, 4.0, 20.0).num("depth", "Thickness", 4.0, 0.5, 12.0).num("open_w", "Opening width", 3.2, 1.5, 8.0).num("open_h", "Opening height", 3.3, 2.0, 6.0).choice("material", "Material", "plaster", ObjectKit.MATERIALS).collision())
	return out

func _b_block(k: ObjectKit, p: Dictionary) -> void:
	var s: Vector3 = (p["size"] as Vector3) * k.sc
	var m: Material = k.mat(String(p["material"]))
	k.obox(Vector3(0.0, s.y * 0.5, 0.0), s, m)
	k.dbox(Vector3(0.0, s.y - 0.15, 0.0), Vector3(s.x + 0.5, 0.35, s.z + 0.5), k.mat("concrete"))     # cornice
	if not bool(p["windows"]):
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(p["seed"])
	var lit_ratio: float = float(p["lit_ratio"])
	var dark_x: Array[Transform3D] = []
	var lit_x: Array[Transform3D] = []
	var dark_z: Array[Transform3D] = []
	var lit_z: Array[Transform3D] = []
	var y: float = 1.9
	while y < s.y - 1.6:
		var x: float = -s.x * 0.5 + 2.0
		while x < s.x * 0.5 - 1.2:
			for sz: float in [-1.0, 1.0]:
				var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3(x, y, sz * (s.z * 0.5 + 0.02)))
				if rng.randf() < lit_ratio:
					lit_x.append(xf)
				else:
					dark_x.append(xf)
			x += 3.4
		var z: float = -s.z * 0.5 + 2.0
		while z < s.z * 0.5 - 1.2:
			for sx: float in [-1.0, 1.0]:
				var xf2: Transform3D = Transform3D(Basis.IDENTITY, Vector3(sx * (s.x * 0.5 + 0.02), y, z))
				if rng.randf() < lit_ratio:
					lit_z.append(xf2)
				else:
					dark_z.append(xf2)
			z += 3.4
		y += 3.2
	var lit_mat: StandardMaterial3D = k.flat(Color(0.9, 0.6, 0.28), 0.5, 0.0, Color(1.0, 0.62, 0.25), 2.2)
	k.add_multibox(Vector3(1.1, 1.4, 0.1), dark_x, k.mat("glass"))
	k.add_multibox(Vector3(1.1, 1.4, 0.1), lit_x, lit_mat)
	k.add_multibox(Vector3(0.1, 1.4, 1.1), dark_z, k.mat("glass"))
	k.add_multibox(Vector3(0.1, 1.4, 1.1), lit_z, lit_mat)
	if bool(p["balconies"]):
		var brick: Material = k.mat("brick")
		var by: float = 4.7
		var tier: int = 0
		while by < s.y - 2.5:
			var bx: float = -s.x * 0.5 + 3.0 + float(tier % 2) * 3.0
			while bx < s.x * 0.5 - 2.0:
				k.dbox(Vector3(bx, by, -s.z * 0.5 - 0.65), Vector3(2.6, 0.16, 1.3), k.mat("concrete"))
				k.dbox(Vector3(bx, by + 0.58, -s.z * 0.5 - 1.25), Vector3(2.6, 1.0, 0.14), brick)
				k.dbox(Vector3(bx - 1.25, by + 0.58, -s.z * 0.5 - 0.65), Vector3(0.14, 1.0, 1.3), brick)
				k.dbox(Vector3(bx + 1.25, by + 0.58, -s.z * 0.5 - 0.65), Vector3(0.14, 1.0, 1.3), brick)
				bx += 6.0
			by += 3.2
			tier += 1

func _b_brick(k: ObjectKit, p: Dictionary) -> void:
	var s: Vector3 = (p["size"] as Vector3) * k.sc
	k.obox(Vector3(0.0, s.y * 0.5, 0.0), s, k.mat("brick"))
	k.dbox(Vector3(0.0, s.y + 0.06, 0.0), Vector3(s.x + 0.5, 0.12, s.z + 0.5), k.mat("iron"))
	if bool(p["door"]):
		k.dbox(Vector3(0.0, 1.05, -s.z * 0.5 - 0.02), Vector3(1.2, 2.1, 0.08), k.mat("glass"))

func _garage(k: ObjectKit, cx: float, w: float, tint: Color) -> void:
	var iron: StandardMaterial3D = k.pbr("rusty_corrugated_iron", 1.5, 1.0, tint)
	k.obox(Vector3(cx, 1.3, 0.0), Vector3(w, 2.6, 6.0), iron)
	k.dbox(Vector3(cx, 2.64, 0.3), Vector3(w + 0.1, 0.12, 6.6), k.mat("rust"))
	k.dbox(Vector3(cx, 1.1, -3.04), Vector3(w - 0.6, 2.2, 0.08), k.flat(Color(0.2, 0.15, 0.11).lerp(Color(0.12, 0.16, 0.15), absf(sin(cx)) * 0.5), 0.7, 0.4))
	k.dbox(Vector3(cx + w * 0.27, 1.0, -3.1), Vector3(0.3, 0.06, 0.06), k.mat("steel"))

func _b_garage(k: ObjectKit, p: Dictionary) -> void:
	_garage(k, 0.0, float(p["width"]) * k.sc.x, p["tint"] as Color)

func _b_garage_row(k: ObjectKit, p: Dictionary) -> void:
	var n: int = int(p["count"])
	var w: float = float(p["width"]) * k.sc.x
	var tints: Array[Color] = [Color(1, 1, 1), Color(0.78, 0.86, 0.82), Color(0.95, 0.78, 0.7), Color(0.85, 0.88, 0.95), Color(1.0, 0.92, 0.85), Color(0.74, 0.8, 0.76), Color(0.92, 0.8, 0.74)]
	for i in n:
		_garage(k, w * (float(i) - float(n - 1) * 0.5), w, tints[i % tints.size()])

func _b_shed(k: ObjectKit, p: Dictionary) -> void:
	var w: float = float(p["width"]) * k.sc.x
	var d: float = float(p["depth"]) * k.sc.z
	var h: float = float(p["height"]) * k.sc.y
	var wall_h: float = h * 0.5
	k.obox(Vector3(0.0, wall_h * 0.5, 0.0), Vector3(w, wall_h, d), k.mat("brick"))
	k.obox(Vector3(0.0, h - 0.05, 0.0), Vector3(w, 0.1, d), k.mat("iron"))
	var bars: Array[Transform3D] = []
	var x: float = -w * 0.5
	while x <= w * 0.5 + 0.01:
		bars.append(Transform3D(Basis.IDENTITY, Vector3(x, (wall_h + h - 0.1) * 0.5, -d * 0.5 + 0.02)))
		bars.append(Transform3D(Basis.IDENTITY, Vector3(x, (wall_h + h - 0.1) * 0.5, d * 0.5 - 0.02)))
		x += 0.32
	var z: float = -d * 0.5 + 0.32
	while z < d * 0.5 - 0.01:
		bars.append(Transform3D(Basis.IDENTITY, Vector3(-w * 0.5 + 0.02, (wall_h + h - 0.1) * 0.5, z)))
		bars.append(Transform3D(Basis.IDENTITY, Vector3(w * 0.5 - 0.02, (wall_h + h - 0.1) * 0.5, z)))
		z += 0.32
	if k.collide:
		k.add_bars(Vector3(0.05, h - 0.1 - wall_h, 0.05), bars, k.mat("rust"))
	else:
		k.add_multibox(Vector3(0.05, h - 0.1 - wall_h, 0.05), bars, k.mat("rust"), true)

func _b_arch(k: ObjectKit, p: Dictionary) -> void:
	var w: float = float(p["width"]) * k.sc.x
	var h: float = float(p["height"]) * k.sc.y
	var d: float = float(p["depth"]) * k.sc.z
	var ow: float = minf(float(p["open_w"]), w - 1.0)
	var oh: float = minf(float(p["open_h"]), h - 0.6)
	var m: Material = k.mat(String(p["material"]))
	var side: float = (w - ow) * 0.5
	k.obox(Vector3(-(ow * 0.5 + side * 0.5), h * 0.5, 0.0), Vector3(side, h, d), m)
	k.obox(Vector3(ow * 0.5 + side * 0.5, h * 0.5, 0.0), Vector3(side, h, d), m)
	k.obox(Vector3(0.0, oh + (h - oh) * 0.5, 0.0), Vector3(ow, h - oh, d), m)
