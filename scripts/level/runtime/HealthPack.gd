class_name HealthPack
extends Area3D
# Walk into it to heal (RunStats.heal). One use. Built by the "health_pack" asset.

var amount: float = 35.0
var _used: bool = false
var _t: float = 0.0
var _visual: Node3D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2          # player layer
	body_entered.connect(_on_body)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = 0.8
	cs.shape = shape
	cs.position = Vector3(0.0, 0.7, 0.0)
	add_child(cs)
	_visual = Node3D.new()
	add_child(_visual)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.8, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.9, 0.3)
	mat.emission_energy_multiplier = 1.2
	for size: Vector3 in [Vector3(0.5, 0.16, 0.16), Vector3(0.16, 0.5, 0.16)]:
		var bm: BoxMesh = BoxMesh.new()
		bm.size = size
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = mat
		mi.position = Vector3(0.0, 0.7, 0.0)
		_visual.add_child(mi)

func _process(delta: float) -> void:
	_t += delta
	if _visual != null:
		_visual.rotation.y = _t * 1.6
		_visual.position.y = sin(_t * 2.0) * 0.08

func _on_body(body: Node3D) -> void:
	if _used or not body.is_in_group("player"):
		return
	var stats: RunStats = body.get_node_or_null("RunStats") as RunStats
	if stats == null:
		stats = get_tree().get_first_node_in_group("run_stats") as RunStats
	if stats == null or stats.current_hp >= stats.max_hp:
		return
	_used = true
	stats.heal(amount)
	queue_free()
