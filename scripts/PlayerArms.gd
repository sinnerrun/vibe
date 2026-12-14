class_name PlayerArms
extends Node3D
# First-person forearms: dark-sleeved street-fighter arms and fingerless dark-leather gloves.
# Lives under the Pistol's ActionPivot (next to ModelRoot), so the hands follow hip sway,
# recoil, the reload dip, the Q melee dip and the F inspect turn with the weapon. The forearms
# run down and out of frame (never toward the camera) so nothing crosses the near plane.

const SLEEVE: Color = Color(0.17, 0.19, 0.24)      # dark jacket sleeve (cool grey-black)
const CUFF: Color = Color(0.36, 0.36, 0.39)
const GLOVE: Color = Color(0.36, 0.23, 0.15)       # worn dark-brown leather
const SKIN: Color = Color(0.74, 0.56, 0.45)

static func make_mat(color: Color, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	# Viewmodel fill: a faint self-glow so hands stay readable in the dark courtyard
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.3
	return m

static func add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

# A gloved fist around a vertical grip: back of the hand on the +side, four finger bands
# wrapping the front (-Z), bare fingertips, a short thumb. `side` = +1 right hand, -1 left
# (mirrored by flipping X offsets, never a negative scale, so culling stays correct).
static func build_fist(parent: Node3D, pos: Vector3, side: float) -> Node3D:
	var hand: Node3D = Node3D.new()
	hand.position = pos
	hand.scale = Vector3.ONE * 0.72
	parent.add_child(hand)
	var glove: StandardMaterial3D = make_mat(GLOVE, 0.55)
	var skin: StandardMaterial3D = make_mat(SKIN, 0.7)
	add_box(hand, Vector3(0.05, 0.08, 0.085), Vector3(0.0, 0.0, 0.0), glove)                 # back of hand
	add_box(hand, Vector3(0.054, 0.012, 0.03), Vector3(0.0, 0.0, -0.01), make_mat(Color(0.05, 0.04, 0.035), 0.6))   # knuckle pad
	for i in 4:
		var y: float = 0.027 - float(i) * 0.018
		add_box(hand, Vector3(0.056, 0.016, 0.034), Vector3(-0.004 * side, y, -0.056), glove)
		add_box(hand, Vector3(0.017, 0.014, 0.018), Vector3(-0.032 * side, y, -0.062), skin)   # fingerless: bare tips
	add_box(hand, Vector3(0.016, 0.018, 0.04), Vector3(-0.037 * side, 0.034, -0.02), glove)     # thumb
	add_box(hand, Vector3(0.014, 0.014, 0.016), Vector3(-0.037 * side, 0.034, -0.046), skin)
	return hand

# Sleeved forearm from `start` along `dir`, with a lighter cuff band at the wrist.
static func build_forearm(parent: Node3D, start: Vector3, dir: Vector3, length: float) -> void:
	var d: Vector3 = dir.normalized()
	var up: Vector3 = Vector3.UP if absf(d.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var bas: Basis = Basis.looking_at(d, up)
	var sleeve: MeshInstance3D = add_box(parent, Vector3(0.055, 0.055, length), start + d * (length * 0.5 + 0.02), make_mat(SLEEVE, 0.85))
	sleeve.basis = bas
	var cuff: MeshInstance3D = add_box(parent, Vector3(0.063, 0.063, 0.04), start + d * 0.03, make_mat(CUFF, 0.8))
	cuff.basis = bas

# Re-fit both arms to the current weapon's bounds (ModelRoot space; muzzle toward -Z).
func fit(bb: AABB) -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	var cx: float = bb.position.x + bb.size.x * 0.5
	var grip_z: float = bb.position.z + bb.size.z - 0.05
	var grip_y: float = bb.position.y + bb.size.y * 0.3
	# right hand: palm on the right of the grip, forearm running down and back out of frame
	var rp: Vector3 = Vector3(cx + 0.036, grip_y + 0.02, grip_z)
	build_fist(self, rp, 1.0)
	build_forearm(self, rp + Vector3(0.02, -0.04, 0.045), Vector3(0.3, -0.9, 0.35), 0.3)
	# left (support) hand: lower on the grip, mirrored, fingers under the trigger guard
	var lp: Vector3 = Vector3(cx - 0.04, grip_y - 0.045, grip_z - 0.012)
	build_fist(self, lp, -1.0)
	build_forearm(self, lp + Vector3(-0.015, -0.045, 0.045), Vector3(-0.15, -0.95, 0.28), 0.3)
