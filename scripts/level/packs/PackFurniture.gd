extends AssetPack
# Furniture and interior objects (all collidable, all boxy low-poly).

const CAT: String = "Furniture & Interior"

func get_assets() -> Array[AssetDef]:
	var out: Array[AssetDef] = []
	out.append(def("table", "Table", CAT, _b_table, "prop").collision())
	out.append(def("chair", "Chair", CAT, _b_chair, "prop").collision())
	out.append(def("shelf", "Shelf Unit", CAT, _b_shelf, "prop").collision())
	out.append(def("locker", "Steel Locker", CAT, _b_locker, "prop").collision())
	out.append(def("sofa", "Sofa", CAT, _b_sofa, "prop").collision())
	out.append(def("bed", "Bed", CAT, _b_bed, "prop").collision())
	out.append(def("interior_wall", "Interior Wall", CAT, _b_iwall, "geometry").vec3("size", "Size", Vector3(4.0, 2.8, 0.15)).choice("material", "Material", "plaster", ObjectKit.MATERIALS).collision())
	return out

func _b_table(k: ObjectKit, _p: Dictionary) -> void:
	var wood: Material = k.mat("wood")
	k.obox(Vector3(0.0, 0.75, 0.0), Vector3(1.4, 0.06, 0.8), wood)
	for lx: float in [-0.62, 0.62]:
		for lz: float in [-0.32, 0.32]:
			k.dbox(Vector3(lx, 0.36, lz), Vector3(0.06, 0.72, 0.06), wood)
	if k.collide:
		k.add_collider(Vector3(0.0, 0.375, 0.0), Vector3(1.4, 0.75, 0.8), Vector3.ZERO, false)

func _b_chair(k: ObjectKit, _p: Dictionary) -> void:
	var wood: Material = k.mat("wood")
	k.dbox(Vector3(0.0, 0.45, 0.0), Vector3(0.42, 0.05, 0.42), wood)
	k.dbox(Vector3(0.0, 0.75, 0.2), Vector3(0.42, 0.55, 0.05), wood)
	for lx: float in [-0.18, 0.18]:
		for lz: float in [-0.18, 0.18]:
			k.dbox(Vector3(lx, 0.22, lz), Vector3(0.05, 0.44, 0.05), wood)
	if k.collide:
		k.add_collider(Vector3(0.0, 0.5, 0.0), Vector3(0.45, 1.0, 0.45), Vector3.ZERO, false)

func _b_shelf(k: ObjectKit, _p: Dictionary) -> void:
	k.obox(Vector3(0.0, 1.0, 0.0), Vector3(1.0, 2.0, 0.4), k.mat("wood"))
	for sy: float in [0.4, 0.8, 1.2, 1.6]:
		k.dbox(Vector3(0.0, sy, -0.21), Vector3(0.94, 0.04, 0.02), k.mat("steel"))

func _b_locker(k: ObjectKit, _p: Dictionary) -> void:
	k.obox(Vector3(0.0, 0.95, 0.0), Vector3(0.5, 1.9, 0.5), k.flat(Color(0.22, 0.26, 0.28), 0.5, 0.6))
	k.dbox(Vector3(0.0, 1.0, -0.26), Vector3(0.04, 1.4, 0.02), k.mat("steel"))

func _b_sofa(k: ObjectKit, _p: Dictionary) -> void:
	var f: Material = k.mat("fabric")
	k.obox(Vector3(0.0, 0.25, 0.0), Vector3(2.0, 0.5, 0.9), f)
	k.dbox(Vector3(0.0, 0.7, 0.38), Vector3(2.0, 0.5, 0.2), f)
	for ax: float in [-0.95, 0.95]:
		k.dbox(Vector3(ax, 0.55, 0.0), Vector3(0.2, 0.3, 0.9), f)

func _b_bed(k: ObjectKit, _p: Dictionary) -> void:
	k.obox(Vector3(0.0, 0.3, 0.0), Vector3(1.0, 0.6, 2.0), k.mat("steel"))
	k.dbox(Vector3(0.0, 0.62, 0.0), Vector3(0.96, 0.12, 1.9), k.mat("fabric"))
	k.dbox(Vector3(0.0, 0.8, 0.8), Vector3(0.7, 0.12, 0.35), k.flat(Color(0.5, 0.5, 0.5), 0.9))

func _b_iwall(k: ObjectKit, p: Dictionary) -> void:
	var s: Vector3 = (p["size"] as Vector3) * k.sc
	k.obox(Vector3(0.0, s.y * 0.5, 0.0), s, k.mat(String(p["material"])))
