class_name Melee
extends RefCounted
# Melee / utility-slot weapon data. Pure data, like Weapons.gd: Cleaver.gd does the work.
# Future melee weapons (knife, katana, axe, bat, chainsaw) get an entry here; a weapon that
# needs a different attack shape can add its own keys and a new controller.

const DATA: Dictionary = {
	"cleaver": {
		"name": "Switchblade",
		"cooldown": 1.40,        # seconds, x RunStats.utility_cooldown_mult
		"range": 3.8,            # metres, x RunStats.utility_range_mult
		"arc_deg": 110.0,        # full horizontal cone (+-55 from camera forward)
		"chest_height": 1.0,     # swing plane above the player's feet
		"damage": 65.0,          # x RunStats.damage_mult
		"knockback": 14.0,       # m/s radial impulse (EnemyBase applies knockback_mult)
		"pull_radius": 7.5,      # soul pull radius, x utility_range_mult
		"pull_speed": 24.0,      # orb magnet speed (the orb's own ramp continues from here)
		"hit_stop": 0.04,        # visual hold only; never touches Engine.time_scale
		"roll_deg": 3.0,         # camera roll punch (alternates left/right)
		"fire_lock": 0.20,       # seconds the gun can't fire while the blade swings
	},
}

static func value(id: String, key: String) -> float:
	return float((DATA[id] as Dictionary)[key])

static func weapon_name(id: String) -> String:
	return String((DATA[id] as Dictionary)["name"])

# Procedural viewmodel for a melee weapon, built in camera space. The root's origin is the
# grip: handle runs along +Z, the blade along -Z. Returns the root; a child named "BladePivot"
# folds open/shut (rotation.y 0 = open) so the swing can snap the blade out.
static func build_viewmodel(id: String) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "MeleeViewmodel_" + id
	var grip: StandardMaterial3D = PlayerArms.make_mat(Color(0.075, 0.07, 0.065), 0.6)
	var brass: StandardMaterial3D = PlayerArms.make_mat(Color(0.72, 0.55, 0.2), 0.35)
	brass.metallic = 0.9
	var steel: StandardMaterial3D = PlayerArms.make_mat(Color(0.64, 0.66, 0.68), 0.28)
	steel.metallic = 0.9
	var clip: StandardMaterial3D = PlayerArms.make_mat(Color(0.5, 0.52, 0.54), 0.3)
	clip.metallic = 0.85

	# Slender dark grip, brass bolster + pins, pocket clip
	PlayerArms.add_box(root, Vector3(0.026, 0.022, 0.13), Vector3(0.0, 0.0, 0.065), grip)
	PlayerArms.add_box(root, Vector3(0.032, 0.026, 0.014), Vector3(0.0, 0.0, -0.002), brass)
	PlayerArms.add_box(root, Vector3(0.03, 0.026, 0.012), Vector3(0.0, 0.0, 0.132), brass)
	var pin: CylinderMesh = CylinderMesh.new()
	pin.top_radius = 0.0045
	pin.bottom_radius = 0.0045
	pin.height = 0.03
	pin.radial_segments = 6
	for pz: float in [0.022, 0.065, 0.11]:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = pin
		mi.material_override = brass
		mi.position = Vector3(0.0, 0.0, pz)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	PlayerArms.add_box(root, Vector3(0.008, 0.003, 0.07), Vector3(0.006, 0.0125, 0.075), clip)

	# Narrow tapered stiletto blade on a fold pivot at the bolster
	var pivot: Node3D = Node3D.new()
	pivot.name = "BladePivot"
	pivot.position = Vector3(0.0, 0.0, -0.006)
	root.add_child(pivot)
	var blade: PrismMesh = PrismMesh.new()
	blade.size = Vector3(0.034, 0.21, 0.005)     # base width, length, thickness
	var bm: MeshInstance3D = MeshInstance3D.new()
	bm.mesh = blade
	bm.material_override = steel
	bm.rotation_degrees = Vector3(-90.0, 0.0, 0.0)   # apex toward -Z, thin axis = Y
	bm.position = Vector3(0.0, 0.0, -0.105)
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(bm)
	PlayerArms.add_box(pivot, Vector3(0.034, 0.008, 0.02), Vector3(0.0, 0.0, -0.01), clip)   # ricasso

	# Gloved fist on the grip, forearm trailing down and out of frame
	var fist: Node3D = PlayerArms.build_fist(root, Vector3(0.0, 0.0, 0.07), 1.0)
	fist.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	PlayerArms.build_forearm(root, Vector3(0.02, -0.03, 0.12), Vector3(0.55, -0.8, 0.25), 0.25)
	return root
