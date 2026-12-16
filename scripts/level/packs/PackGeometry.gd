extends AssetPack
# Environment geometry: ground, walls, blocks, ramps, stairs, pavements, fences.

const CAT: String = "Environment Geometry"

func get_assets() -> Array[AssetDef]:
	var out: Array[AssetDef] = []
	out.append(def("ground_slab", "Ground Slab", CAT, _b_ground).vec3("size", "Size", Vector3(20.0, 0.4, 20.0)).choice("material", "Material", "asphalt", ObjectKit.MATERIALS).collision())
	out.append(def("wall", "Wall", CAT, _b_wall).vec3("size", "Size", Vector3(4.0, 3.0, 0.3)).choice("material", "Material", "concrete", ObjectKit.MATERIALS).collision())
	out.append(def("block", "Block", CAT, _b_wall).vec3("size", "Size", Vector3(2.0, 2.0, 2.0)).choice("material", "Material", "concrete", ObjectKit.MATERIALS).collision())
	out.append(def("pillar", "Pillar", CAT, _b_wall).vec3("size", "Size", Vector3(0.6, 3.5, 0.6)).choice("material", "Material", "concrete", ObjectKit.MATERIALS).collision())
	out.append(def("ramp", "Ramp", CAT, _b_ramp).num("width", "Width", 2.4, 0.5, 20.0).num("length", "Length", 5.4, 1.0, 30.0).num("rise", "Rise", 2.2, 0.2, 10.0).choice("material", "Material", "concrete", ObjectKit.MATERIALS).collision())
	out.append(def("stairs", "Stairs", CAT, _b_stairs).num("width", "Width", 2.0, 0.6, 20.0).whole("steps", "Steps", 8, 2, 30).num("step_height", "Step height", 0.18, 0.05, 0.4, 0.01).num("step_run", "Step depth", 0.32, 0.15, 1.0, 0.01).choice("material", "Material", "concrete", ObjectKit.MATERIALS).collision())
	out.append(def("pavement", "Raised Pavement", CAT, _b_pavement).vec3("size", "Size", Vector3(8.0, 0.14, 8.0), 1.0, 200.0).choice("material", "Material", "concrete", ObjectKit.MATERIALS))
	out.append(def("fence", "Iron Fence", CAT, _b_fence).num("length", "Length", 6.0, 1.0, 60.0).num("height", "Height", 2.2, 0.6, 6.0).toggle("collide", "Collision", true))
	out.append(def("slab_fence", "Concrete Slab Fence", CAT, _b_slab_fence).whole("panels", "Panels", 4, 1, 20).num("height", "Height", 3.0, 1.0, 6.0))
	return out

func _b_ground(k: ObjectKit, p: Dictionary) -> void:
	var s: Vector3 = (p["size"] as Vector3) * k.sc
	k.obox(Vector3(0.0, -s.y * 0.5, 0.0), s, k.mat(String(p["material"])))

func _b_wall(k: ObjectKit, p: Dictionary) -> void:
	var s: Vector3 = (p["size"] as Vector3) * k.sc
	k.obox(Vector3(0.0, s.y * 0.5, 0.0), s, k.mat(String(p["material"])))

func _b_ramp(k: ObjectKit, p: Dictionary) -> void:
	var w: float = float(p["width"]) * k.sc.x
	var length: float = float(p["length"]) * k.sc.z
	var rise: float = float(p["rise"]) * k.sc.y
	var tri: Array[Vector3] = [Vector3(-w * 0.5, 0.0, length * 0.5), Vector3(-w * 0.5, 0.0, -length * 0.5), Vector3(-w * 0.5, rise, -length * 0.5)]
	k.add_prism(tri, Vector3(w, 0.0, 0.0), k.mat(String(p["material"])), k.collide, k.collide and k.nav_on)

func _b_stairs(k: ObjectKit, p: Dictionary) -> void:
	var w: float = float(p["width"]) * k.sc.x
	var n: int = int(p["steps"])
	var h: float = float(p["step_height"]) * k.sc.y
	var run: float = float(p["step_run"]) * k.sc.z
	var m: Material = k.mat(String(p["material"]))
	for i in n:
		var top: float = h * float(i + 1)
		k.obox(Vector3(0.0, top * 0.5, run * (float(n) * 0.5 - float(i) - 0.5)), Vector3(w, top, run), m)

func _b_pavement(k: ObjectKit, p: Dictionary) -> void:
	var s: Vector3 = (p["size"] as Vector3) * k.sc
	var hx: float = s.x * 0.5
	var hz: float = s.z * 0.5
	var m: Material = k.mat(String(p["material"]))
	var pts: PackedVector2Array = PackedVector2Array([Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)])
	k.add_poly_slab(pts, s.y, 0.6, m)
	for i in 4:
		k.add_chamfer(pts[i], pts[(i + 1) % 4], Vector2.ZERO, s.y, 0.34, m)

func _b_fence(k: ObjectKit, p: Dictionary) -> void:
	var length: float = float(p["length"]) * k.sc.x
	var h: float = float(p["height"]) * k.sc.y
	k.add_fence(Vector3(-length * 0.5, 0.0, 0.0), Vector3(length * 0.5, 0.0, 0.0), h, 0.2, k.mat("rust"), k.mat("rust"), k.collide, h + 0.2)

func _b_slab_fence(k: ObjectKit, p: Dictionary) -> void:
	var n: int = int(p["panels"])
	var h: float = float(p["height"]) * k.sc.y
	var pw: float = 2.333 * k.sc.x
	var m: Material = k.mat("concrete")
	var x0: float = -pw * float(n) * 0.5
	for i in n:
		var cx: float = x0 + pw * (float(i) + 0.5)
		k.obox(Vector3(cx, h * 0.5, 0.0), Vector3(pw, h, 0.28), m)
		for ry: float in [0.23, 0.5, 0.77]:
			k.dbox(Vector3(cx, h * ry, -0.16), Vector3(pw * 0.92, 0.08, 0.05), m)
		k.dbox(Vector3(cx + pw * 0.5, h * 0.53, 0.0), Vector3(0.18, h * 1.07, 0.4), m)
