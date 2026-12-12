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
	var to_player: Vector3 = player.global_position - global_position
	var dy: float = absf(to_player.y)
	to_player.y = 0.0
	if to_player.length() <= REACH and dy < 1.8:
		# Bites need a clear line: no more chewing through tunnel walls.
		if _attack_timer <= 0.0 and has_los_to_player():
			_attack_timer = attack_cooldown
			player.take_damage(contact_damage)
		return nav_dir * move_speed * 0.15
	return nav_dir * move_speed
