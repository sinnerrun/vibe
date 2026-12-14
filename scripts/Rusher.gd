class_name Rusher
extends EnemyBase
# Street runner in an oxblood hooded tracksuit. One headshot (50) kills it at base HP.
# Hunched, long-armed, cargo pants; the Crit-Core glows in the hood opening.

const REACH: float = 1.5

func configure() -> void:
	max_hp = 40.0
	move_speed = 4.5
	contact_damage = 10.0
	attack_cooldown = 0.8
	orb_min = 1
	orb_max = 3
	body_color = Color("7A1C24")               # dark crimson / oxblood hoodie
	head_color = Color("651820")

func think(_delta: float) -> Vector3:
	return melee_think(REACH, 1.8)

func build_silhouette() -> bool:
	var hood: StandardMaterial3D = _body_mat
	_body_mat.roughness = 0.85
	var pants: StandardMaterial3D = track_flash(make_mat(Color(0.09, 0.095, 0.105), 0.9))
	var stripe: StandardMaterial3D = track_flash(make_mat(Color(0.48, 0.48, 0.5), 0.8))
	var boot: StandardMaterial3D = track_flash(make_mat(Color(0.045, 0.045, 0.05), 0.7))
	var glove: StandardMaterial3D = track_flash(make_mat(Color(0.07, 0.06, 0.06), 0.7))
	var void_mat: StandardMaterial3D = make_mat(Color(0.015, 0.012, 0.015), 1.0)

	# Legs: cargo pants with side pockets + a faint stripe, chunky boots
	for sx: float in [-1.0, 1.0]:
		var hip: Node3D = make_pivot(Vector3(0.13 * sx, 0.88, 0.0))
		part_box(hip, Vector3(0.17, 0.86, 0.2), Vector3(0.0, -0.43, 0.0), pants)
		part_box(hip, Vector3(0.05, 0.2, 0.16), Vector3(0.105 * sx, -0.32, 0.0), pants)      # cargo pocket
		part_box(hip, Vector3(0.02, 0.62, 0.05), Vector3(0.09 * sx, -0.42, 0.06), stripe)
		part_box(hip, Vector3(0.19, 0.16, 0.3), Vector3(0.0, -0.8, -0.05), boot)
		add_limb(hip, 0.7, sx)

	# Hunched torso (leans toward -Z, the way it runs) with the hood and head on top
	var torso: Node3D = make_pivot(Vector3(0.0, 0.86, 0.0), Vector3(-16.0, 0.0, 0.0))
	part_box(torso, Vector3(0.5, 0.62, 0.3), Vector3(0.0, 0.34, 0.0), hood)
	part_box(torso, Vector3(0.3, 0.18, 0.2), Vector3(0.0, 0.58, 0.13), hood)                 # hump / hood back
	part_box(torso, Vector3(0.42, 0.05, 0.03), Vector3(0.0, 0.1, -0.16), stripe)             # zip pocket line
	part_sphere(torso, 0.19, Vector3(0.0, 0.7, -0.06), _head_mat, Vector3(1.0, 1.05, 1.15))   # hood
	part_box(torso, Vector3(0.2, 0.17, 0.05), Vector3(0.0, 0.7, -0.19), void_mat)            # dark face opening
	var core: MeshInstance3D = part_sphere(torso, 0.085, Vector3(0.0, 0.7, -0.215), _core_mat)  # Crit-Core in the hood
	core.name = "CritCore"

	# Long arms hanging forward, dark gloves
	for sx2: float in [-1.0, 1.0]:
		var sh: Node3D = make_pivot(Vector3(0.3 * sx2, 0.58, -0.03), Vector3(-35.0, 0.0, 0.0), torso)
		part_box(sh, Vector3(0.13, 0.5, 0.14), Vector3(0.0, -0.25, 0.0), hood)
		part_box(sh, Vector3(0.12, 0.12, 0.13), Vector3(0.0, -0.55, 0.0), glove)
		add_limb(sh, 0.5, -sx2)
	return true
