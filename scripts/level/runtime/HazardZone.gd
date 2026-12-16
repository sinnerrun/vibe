class_name HazardZone
extends Area3D
# Damages the player every second while they stand inside (RunStats.take_damage).

var dps: float = 10.0
var size: Vector3 = Vector3(4.0, 2.0, 4.0)
var _inside: bool = false
var _player: Node3D
var _tick: float = 0.5       # damage lands in 0.5 s ticks (RunStats has 0.4 s invulnerability frames)

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_enter)
	body_exited.connect(_on_exit)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = Vector3(0.0, size.y * 0.5, 0.0)
	add_child(cs)

func _on_enter(body: Node3D) -> void:
	if body.is_in_group("player"):
		_inside = true
		_player = body

func _on_exit(body: Node3D) -> void:
	if body == _player:
		_inside = false

func _physics_process(delta: float) -> void:
	if not _inside:
		_tick = 0.5
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	var stats: RunStats = get_tree().get_first_node_in_group("run_stats") as RunStats
	if stats != null and not stats.is_dead:
		stats.take_damage(dps * 0.5)
