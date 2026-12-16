extends AssetPack
# Lighting and environmental elements.

const CAT: String = "Lighting & Environment"
const AMBER: Color = Color("E89B3C")

func get_assets() -> Array[AssetDef]:
	var out: Array[AssetDef] = []
	out.append(def("streetlamp", "Sodium Streetlamp", CAT, _b_lamp, "light").num("energy", "Energy", 3.2, 0.2, 10.0).num("range", "Range", 17.0, 4.0, 40.0).toggle("shadows", "Shadows", false).toggle("flicker", "Flicker", true).toggle("collide", "Pole collision", true))
	out.append(def("point_light", "Point Light", CAT, _b_point, "light").color("color", "Color", AMBER).num("energy", "Energy", 2.5, 0.1, 10.0).num("range", "Range", 10.0, 2.0, 40.0).toggle("shadows", "Shadows", false))
	out.append(def("spot_light", "Spot Light", CAT, _b_spot, "light").color("color", "Color", AMBER).num("energy", "Energy", 4.0, 0.1, 12.0).num("range", "Range", 14.0, 2.0, 40.0).num("angle", "Cone angle", 45.0, 10.0, 90.0, 1.0).toggle("shadows", "Shadows", false))
	return out

func _editor_icon(k: ObjectKit, c: Color) -> void:
	if not k.for_editor:
		return
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.2
	sm.height = 0.4
	sm.radial_segments = 8
	sm.rings = 4
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = k.flat(c, 0.5, 0.0, c, 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	k.add_child(mi)

func _b_lamp(k: ObjectKit, p: Dictionary) -> void:
	var steel: Material = k.mat("steel")
	k.obox(Vector3(0.0, 2.8, 0.0), Vector3(0.16, 5.6, 0.16), steel)
	k.obox(Vector3(0.0, 0.2, 0.0), Vector3(0.36, 0.4, 0.36), k.mat("concrete"))
	k.dbox(Vector3(0.62, 5.55, 0.0), Vector3(1.3, 0.1, 0.1), steel)
	k.dbox(Vector3(1.25, 5.53, 0.0), Vector3(0.62, 0.14, 0.3), steel)
	k.dbox(Vector3(1.25, 5.45, 0.0), Vector3(0.5, 0.05, 0.22), k.flat(AMBER, 0.4, 0.0, AMBER, 6.0))
	var light: FlickerLight = FlickerLight.new()
	light.position = Vector3(1.25, 5.1, 0.0)
	light.light_color = AMBER
	light.base_energy = float(p["energy"])
	light.light_energy = light.base_energy
	light.omni_range = float(p["range"])
	light.shadow_enabled = bool(p["shadows"])
	light.flicker = bool(p["flicker"]) and not k.for_editor
	light.phase = float(k.uid) * 1.7
	k.add_child(light)

func _b_point(k: ObjectKit, p: Dictionary) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = p["color"] as Color
	light.light_energy = float(p["energy"])
	light.omni_range = float(p["range"])
	light.shadow_enabled = bool(p["shadows"])
	light.position = Vector3(0.0, 0.2, 0.0)
	k.add_child(light)
	_editor_icon(k, p["color"] as Color)

func _b_spot(k: ObjectKit, p: Dictionary) -> void:
	var light: SpotLight3D = SpotLight3D.new()
	light.light_color = p["color"] as Color
	light.light_energy = float(p["energy"])
	light.spot_range = float(p["range"])
	light.spot_angle = float(p["angle"])
	light.shadow_enabled = bool(p["shadows"])
	light.rotation_degrees.x = -90.0        # points down; rotate the object to aim it
	light.position = Vector3(0.0, 0.2, 0.0)
	k.add_child(light)
	_editor_icon(k, p["color"] as Color)
