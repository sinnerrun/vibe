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
	body_color = Color(0.294, 0.306, 0.322)        # weathered concrete grey #4B4E52
	head_color = Color(0.11, 0.118, 0.129)         # oil-stained charcoal #1C1E21
	body_radius = 0.65
	stand_height = 2.3
	head_zone = 0.55
	head_radius = 0.25
	head_drop = 0.12                               # recessed into a high collar
	can_crouch = false
	knockback_mult = 0.25
	nav_layers = 2
	add_to_group("brute")

func build_extra_visuals() -> void:
	var plate: StandardMaterial3D = make_mat(Color(0.11, 0.118, 0.129), 0.6)
	var rust: StandardMaterial3D = make_mat(Color(0.29, 0.18, 0.145), 0.85)
	# Heavy shoulder blocks and a high collar around the head
	add_box(Vector3(0.5, 0.55, 0.95), Vector3(-0.68, stand_height - 0.55, 0.0), plate)
	add_box(Vector3(0.5, 0.55, 0.95), Vector3(0.68, stand_height - 0.55, 0.0), plate)
	add_box(Vector3(0.75, 0.3, 0.75), Vector3(0.0, stand_height - 0.5, 0.0), plate)
	# Chest slab (rusted iron) on the front, -Z faces the player
	add_box(Vector3(0.9, 0.8, 0.2), Vector3(0.0, 1.3, -0.55), rust)

func think(_delta: float) -> Vector3:
	return melee_think(REACH, 2.2)

# Slam: the whole body lurches forward and back.
func play_attack_anim() -> void:
	var tw: Tween = create_tween()
	tw.tween_property(_visual, "rotation:x", -0.35, 0.12)
	tw.tween_property(_visual, "rotation:x", 0.0, 0.25)
