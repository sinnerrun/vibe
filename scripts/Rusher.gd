class_name Rusher
extends EnemyBase
# Crimson melee charger. One headshot (50) kills it at base HP.

const REACH: float = 1.5

func configure() -> void:
	max_hp = 40.0
	move_speed = 4.5
	contact_damage = 10.0
	attack_cooldown = 0.8
	orb_min = 1
	orb_max = 3
	body_color = Color(0.85, 0.08, 0.12)

func think(_delta: float) -> Vector3:
	return melee_think(REACH, 1.8)
