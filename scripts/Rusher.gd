class_name Rusher
extends EnemyBase
# Crimson fast melee charger. One headshot (50) kills it at base HP.

const REACH: float = 1.5

func configure() -> void:
	max_hp = 40.0
	move_speed = 4.5
	contact_damage = 10.0
	attack_cooldown = 0.8
	essence_reward = 2.0
	body_color = Color(0.85, 0.08, 0.12)
	body_radius = 0.38
	body_height = 1.7

func think(_delta: float) -> Vector3:
	var to_player: Vector3 = player.global_position - global_position
	var dy: float = absf(to_player.y)
	to_player.y = 0.0
	var dist: float = to_player.length()
	if dist < 0.01:
		return Vector3.ZERO
	var dir: Vector3 = to_player / dist
	if dist <= REACH and dy < 1.8:
		if _attack_timer <= 0.0:
			_attack_timer = attack_cooldown
			player.take_damage(contact_damage)
		return dir * move_speed * 0.15
	return dir * move_speed
