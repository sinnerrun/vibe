class_name EncounterSpawner
extends Node3D
# Authored encounter: spawns `count` enemies in batches around this node, either at level start
# or once the player comes within `trigger_radius`. Reuses EnemySpawner.create_enemy, so
# enemies are exactly the ones the horde director makes.

var kind: String = "rusher"            # rusher / spitter / brute / mixed
var count: int = 6
var batch: int = 2
var interval: float = 2.0
var scatter: float = 3.0
var trigger_radius: float = 0.0        # 0 = starts immediately
var wake_radius: float = 0.0

var _spawned: int = 0
var _timer: float = 0.0
var _active: bool = false

func _ready() -> void:
	_active = trigger_radius <= 0.0

func _physics_process(delta: float) -> void:
	if _spawned >= count:
		return
	if not _active:
		var player: Node3D = get_tree().get_first_node_in_group("player") as Node3D
		if player == null:
			return
		var d: Vector3 = player.global_position - global_position
		d.y = 0.0
		if d.length() <= trigger_radius:
			_active = true
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = interval
	for i in batch:
		if _spawned >= count:
			break
		spawn_one()

func spawn_one() -> void:
	var k: String = kind
	if k == "mixed":
		k = ["rusher", "rusher", "spitter", "brute"][randi() % 4]
	var e: EnemyBase = EnemySpawner.create_enemy(k)
	e.wake_radius = wake_radius
	var off: Vector3 = Vector3(randf_range(-scatter, scatter), 0.0, randf_range(-scatter, scatter))
	get_parent().add_child(e)
	e.global_position = global_position + off + Vector3(0.0, 0.1, 0.0)
	_spawned += 1
