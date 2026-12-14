class_name Brute
extends EnemyBase
# Heavy enforcer: slow, huge, 400 HP. Too tall for the 1.3 m tunnel, so it uses the heavy
# navmesh (layer 2) and routes around it. Barely flinches from knockback.

const REACH: float = 2.1

func configure() -> void:
	max_hp = 400.0
	move_speed = 2.8
	contact_damage = 25.0
	attack_cooldown = 1.2
	orb_min = 3
	orb_max = 3
	body_color = Color(0.1, 0.105, 0.12)           # dark riot gear
	head_color = Color(0.07, 0.075, 0.085)         # helmet
	body_radius = 0.65
	stand_height = 2.3
	head_zone = 0.55
	head_radius = 0.25
	head_drop = 0.12                               # recessed into a high collar
	can_crouch = false
	knockback_mult = 0.25
	nav_layers = 2
	add_to_group("brute")

func build_silhouette() -> bool:
	var gear: StandardMaterial3D = _body_mat          # dark riot gear
	_body_mat.roughness = 0.8
	var plate: StandardMaterial3D = track_flash(make_mat(Color("3D2A24"), 0.8))     # rusted steel plating
	plate.metallic = 0.55
	var dark: StandardMaterial3D = track_flash(make_mat(Color(0.05, 0.052, 0.06), 0.7))
	var rivet: StandardMaterial3D = track_flash(make_mat(Color(0.16, 0.13, 0.11), 0.5))

	# Legs: thick, with knee guards and armored boots
	for sx: float in [-1.0, 1.0]:
		var hip: Node3D = make_pivot(Vector3(0.26 * sx, 1.0, 0.0))
		part_box(hip, Vector3(0.34, 1.0, 0.4), Vector3(0.0, -0.5, 0.0), gear)
		part_box(hip, Vector3(0.3, 0.2, 0.12), Vector3(0.0, -0.5, -0.24), plate)
		part_box(hip, Vector3(0.4, 0.34, 0.56), Vector3(0.0, -0.83, -0.06), dark)
		part_box(hip, Vector3(0.36, 0.1, 0.3), Vector3(0.0, -0.68, -0.14), plate)
		add_limb(hip, 0.35, sx)

	# Torso: riot gear + rusted chest and back plates, belt guard
	part_box(_visual, Vector3(1.0, 0.95, 0.6), Vector3(0.0, 1.5, 0.0), gear)
	part_box(_visual, Vector3(0.9, 0.72, 0.16), Vector3(0.0, 1.55, -0.38), plate)
	part_box(_visual, Vector3(0.8, 0.2, 0.2), Vector3(0.0, 1.9, -0.34), plate)
	part_box(_visual, Vector3(0.8, 0.62, 0.1), Vector3(0.0, 1.55, 0.35), plate)
	part_box(_visual, Vector3(0.6, 0.25, 0.3), Vector3(0.0, 1.0, -0.2), plate)
	for rx: float in [-0.32, 0.32]:
		for ry: float in [1.35, 1.75]:
			part_box(_visual, Vector3(0.06, 0.06, 0.04), Vector3(rx, ry, -0.47), rivet)

	# Heavy pauldrons and arms
	for sx2: float in [-1.0, 1.0]:
		part_box(_visual, Vector3(0.55, 0.3, 0.8), Vector3(0.74 * sx2, 1.97, 0.0), plate, Vector3(0.0, 0.0, -12.0 * sx2))
		var sh: Node3D = make_pivot(Vector3(0.72 * sx2, 1.85, 0.0))
		part_box(sh, Vector3(0.3, 0.85, 0.3), Vector3(0.0, -0.42, 0.0), gear)
		part_box(sh, Vector3(0.34, 0.3, 0.34), Vector3(0.0, -0.58, 0.0), plate)
		part_box(sh, Vector3(0.34, 0.3, 0.34), Vector3(0.0, -0.95, -0.02), dark)
		add_limb(sh, 0.3, -sx2)

	# High collar around a recessed helmeted head; the Crit-Core sits deep in the collar
	part_box(_visual, Vector3(0.78, 0.3, 0.72), Vector3(0.0, 1.78, 0.0), plate)
	part_sphere(_visual, 0.25, Vector3(0.0, stand_height - 0.25 - 0.12, 0.0), _head_mat)
	part_box(_visual, Vector3(0.44, 0.1, 0.08), Vector3(0.0, 2.02, -0.22), dark)             # helmet brow
	var core: MeshInstance3D = part_sphere(_visual, 0.1, Vector3(0.0, stand_height - 0.25 - 0.1, -0.2), _core_mat)
	core.name = "CritCore"
	return true

func think(_delta: float) -> Vector3:
	return melee_think(REACH, 2.2)

# Slam: the whole body lurches forward and back.
func play_attack_anim() -> void:
	var tw: Tween = create_tween()
	tw.tween_property(_visual, "rotation:x", -0.35, 0.12)
	tw.tween_property(_visual, "rotation:x", 0.0, 0.25)
