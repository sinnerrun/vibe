class_name EnemySpawner
extends Node
# Escalating horde director. Every tier_seconds the spawn rate and enemy HP step up.
# Spawns on a ring just inside the arena walls, at least min_spawn_distance from the player.

@export var tier_seconds: float = 30.0
@export var max_alive: int = 40
@export var min_spawn_distance: float = 14.0
@export var ring_half_size: float = 31.0
@export var first_spawn_delay: float = 1.5

var elapsed: float = 0.0
var spawn_timer: float = 0.0
var player: Player

func _ready() -> void:
	spawn_timer = first_spawn_delay

func current_tier() -> int:
	return floori(elapsed / tier_seconds)

func current_interval() -> float:
	return maxf(0.4, 2.0 * pow(0.9, float(current_tier())))

func current_hp_mult() -> float:
	return 1.0 + 0.15 * float(current_tier())

func _process(delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Player
		return
	elapsed += delta
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = current_interval()
		if get_tree().get_nodes_in_group("enemy").size() < max_alive:
			spawn_enemy()

func spawn_enemy() -> void:
	var enemy: EnemyBase = Rusher.new()   # milestone 6 adds weighted Brute/Spitter picks
	enemy.hp_mult = current_hp_mult()
	enemy.position = pick_spawn_point(player.global_position)
	get_parent().add_child(enemy)

func random_ring_point() -> Vector3:
	var t: float = randf_range(-ring_half_size, ring_half_size)
	match randi() % 4:
		0:
			return Vector3(t, 0.1, -ring_half_size)
		1:
			return Vector3(t, 0.1, ring_half_size)
		2:
			return Vector3(-ring_half_size, 0.1, t)
		_:
			return Vector3(ring_half_size, 0.1, t)

func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# First ring point far enough from the player; if none of 12 tries qualifies, use the farthest.
func pick_spawn_point(player_pos: Vector3) -> Vector3:
	var best: Vector3 = random_ring_point()
	var best_d: float = flat_distance(best, player_pos)
	for i in 12:
		var p: Vector3 = random_ring_point()
		var d: float = flat_distance(p, player_pos)
		if d >= min_spawn_distance:
			return p
		if d > best_d:
			best = p
			best_d = d
	return best
