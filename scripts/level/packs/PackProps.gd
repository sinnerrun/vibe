extends AssetPack
# Props and decorations: vehicles, barriers, trees, street furniture.

const CAT: String = "Props & Decorations"
const CAR_COLORS: Array = ["silver", "charcoal", "slate", "maroon"]

func get_assets() -> Array[AssetDef]:
	var out: Array[AssetDef] = []
	out.append(def("sedan", "Parked Sedan", CAT, _b_sedan, "prop").choice("paint", "Paint", "charcoal", CAR_COLORS))
	out.append(def("van", "Cargo Van", CAT, _b_van, "prop"))
	out.append(def("jersey_barrier", "Jersey Barrier", CAT, _b_jersey, "prop").num("length", "Length", 1.9, 1.0, 6.0).collision())
	out.append(def("barricade", "Striped Barricade", CAT, _b_barricade, "prop").num("length", "Length", 2.3, 1.0, 6.0).toggle("collide", "Collision", true))
	out.append(def("pipe_stack", "Rusted Pipe Stack", CAT, _b_pipes, "prop").num("length", "Length", 4.5, 1.0, 10.0).whole("layers", "Layers", 3, 1, 4).collision())
	out.append(def("dumpster", "Dumpster", CAT, _b_dumpster, "prop").collision())
	out.append(def("bench", "Bench", CAT, _b_bench, "prop").collision())
	out.append(def("crate", "Crate", CAT, _b_crate, "prop").vec3("size", "Size", Vector3(1.0, 1.0, 1.0), 0.2, 6.0).collision())
	out.append(def("barrel", "Barrel", CAT, _b_barrel, "prop").collision())
	out.append(def("pine_tree", "Pine Tree", CAT, _b_pine, "prop").num("height", "Height", 10.0, 5.0, 18.0).whole("seed", "Seed", 1, 0, 999).toggle("collide", "Trunk collision", true))
	out.append(def("leafy_tree", "Leafy Tree", CAT, _b_leafy, "prop").num("height", "Height", 6.5, 4.0, 12.0).whole("seed", "Seed", 1, 0, 999).toggle("collide", "Trunk collision", true))
	out.append(def("bush", "Bush", CAT, _b_bush, "prop").num("radius", "Radius", 1.0, 0.4, 3.0))
	out.append(def("puddle", "Puddle", CAT, _b_puddle, "prop").num("radius", "Radius", 1.2, 0.3, 5.0))
	out.append(def("utility_pole", "Utility Pole", CAT, _b_pole, "prop").num("height", "Height", 8.6, 5.0, 14.0).toggle("collide", "Collision", true))
	return out

func _b_sedan(k: ObjectKit, p: Dictionary) -> void:
	var colors: Dictionary = {"silver": Color(0.55, 0.57, 0.6), "charcoal": Color(0.15, 0.16, 0.17), "slate": Color(0.2, 0.23, 0.28), "maroon": Color(0.25, 0.08, 0.09)}
	k.add_car(Vector3.ZERO, 0.0, colors.get(String(p["paint"]), Color(0.2, 0.2, 0.2)) as Color)

func _b_van(k: ObjectKit, _p: Dictionary) -> void:
	k.add_van(Vector3.ZERO, 0.0)

func _b_jersey(k: ObjectKit, p: Dictionary) -> void:
	var l: float = float(p["length"]) * k.sc.x
	var m: Material = k.pbr("brushed_concrete_04", 2.5, 1.0, Color(0.82, 0.82, 0.8))
	k.obox(Vector3(0.0, 0.6, 0.0), Vector3(l, 1.2, 0.5), m)
	k.dbox(Vector3(0.0, 0.15, 0.0), Vector3(l, 0.3, 0.9), m)

func _b_barricade(k: ObjectKit, p: Dictionary) -> void:
	var l: float = float(p["length"]) * k.sc.x
	var stripe: StandardMaterial3D = k.stripe_material(l * 4.5)
	for by: float in [0.8, 1.2, 1.6]:
		k.dbox(Vector3(0.0, by, 0.0), Vector3(l, 0.22, 0.05), stripe)
	for lx: float in [-l * 0.45, l * 0.45]:
		k.dbox(Vector3(lx, 1.0, 0.0), Vector3(0.06, 2.0, 0.06), k.mat("steel"))
	if k.collide:
		k.add_collider(Vector3(0.0, 1.0, 0.0), Vector3(l, 2.0, 0.3), Vector3.ZERO, k.nav_on)

func _b_pipes(k: ObjectKit, p: Dictionary) -> void:
	var l: float = float(p["length"]) * k.sc.x
	var layers: int = int(p["layers"])
	var pipe: CylinderMesh = CylinderMesh.new()
	pipe.top_radius = 0.28
	pipe.bottom_radius = 0.28
	pipe.height = l
	pipe.radial_segments = 10
	var m: Material = k.pbr("rusty_corrugated_iron", 1.5, 1.0, Color(0.9, 0.8, 0.75))
	for layer in layers:
		for i in layers - layer:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = pipe
			mi.material_override = m
			mi.position = Vector3((float(i) - float(layers - 1 - layer) * 0.5) * 0.58, 0.28 + float(layer) * 0.5, 0.0)
			mi.rotation_degrees.x = 90.0
			k.add_child(mi)
	if k.collide:
		var hh: float = 0.56 + float(layers - 1) * 0.5
		k.add_collider(Vector3(0.0, hh * 0.5, 0.0), Vector3(0.58 * float(layers), hh, l), Vector3.ZERO, k.nav_on)

func _b_dumpster(k: ObjectKit, _p: Dictionary) -> void:
	k.obox(Vector3(0.0, 0.6, 0.0), Vector3(1.8, 1.2, 1.0), k.flat(Color(0.17, 0.22, 0.2), 0.7, 0.3))
	k.dbox(Vector3(0.0, 1.24, 0.0), Vector3(1.86, 0.08, 1.06), k.mat("steel"))

func _b_bench(k: ObjectKit, _p: Dictionary) -> void:
	var wood: Material = k.mat("wood")
	k.dbox(Vector3(0.0, 0.5, 0.0), Vector3(1.6, 0.06, 0.45), wood)
	k.dbox(Vector3(0.0, 0.8, 0.2), Vector3(1.6, 0.35, 0.05), wood)
	k.obox(Vector3(0.0, 0.25, 0.0), Vector3(1.6, 0.5, 0.45), k.mat("steel"), Vector3.ZERO, false)

func _b_crate(k: ObjectKit, p: Dictionary) -> void:
	var s: Vector3 = (p["size"] as Vector3) * k.sc
	k.obox(Vector3(0.0, s.y * 0.5, 0.0), s, k.mat("wood"))
	k.dbox(Vector3(0.0, s.y * 0.5, 0.0), s * 1.02, k.mat("rust"))

func _b_barrel(k: ObjectKit, _p: Dictionary) -> void:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 0.3
	cm.height = 0.9
	cm.radial_segments = 10
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = k.flat(Color(0.25, 0.1, 0.08), 0.6, 0.5)
	mi.position = Vector3(0.0, 0.45, 0.0)
	k.add_child(mi)
	if k.collide:
		k.add_collider(Vector3(0.0, 0.45, 0.0), Vector3(0.6, 0.9, 0.6), Vector3.ZERO, k.nav_on)

func _b_pine(k: ObjectKit, p: Dictionary) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(p["seed"])
	var h: float = float(p["height"]) * k.sc.y
	k.add_pine(Vector3.ZERO, h, k.flat(Color("16261B"), 0.95), k.mat("rust") if false else k.flat(Color(0.16, 0.12, 0.09), 0.95), rng.randf() * TAU, k.collide)

func _b_leafy(k: ObjectKit, p: Dictionary) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(p["seed"])
	var h: float = float(p["height"]) * k.sc.y
	k.add_leafy(Vector3.ZERO, h, k.flat(Color("1D2B1A"), 0.95), k.flat(Color(0.16, 0.12, 0.09), 0.95), rng, k.collide)

func _b_bush(k: ObjectKit, p: Dictionary) -> void:
	k.add_bush(Vector3.ZERO, float(p["radius"]) * k.sc.x, k.flat(Color(0.1, 0.16, 0.1), 0.95))

func _b_puddle(k: ObjectKit, p: Dictionary) -> void:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.01
	cm.radial_segments = 18
	cm.rings = 1
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = k.flat(Color(0.11, 0.125, 0.16), 0.05, 0.0)
	mi.scale = Vector3(float(p["radius"]) * k.sc.x, 1.0, float(p["radius"]) * k.sc.z * 0.7)
	mi.position = Vector3(0.0, 0.006, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	k.add_child(mi)

func _b_pole(k: ObjectKit, p: Dictionary) -> void:
	var h: float = float(p["height"]) * k.sc.y
	var wood: Material = k.flat(Color(0.19, 0.14, 0.1), 0.9)
	k.obox(Vector3(0.0, h * 0.5, 0.0), Vector3(0.26, h, 0.26), wood)
	k.dbox(Vector3(0.0, h - 0.6, 0.0), Vector3(2.0, 0.12, 0.12), wood)
	for ix: float in [-0.8, 0.0, 0.8]:
		k.dbox(Vector3(ix, h - 0.45, 0.0), Vector3(0.08, 0.18, 0.08), k.flat(Color(0.35, 0.37, 0.36), 0.6))
