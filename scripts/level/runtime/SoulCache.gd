class_name SoulCache
extends Area3D
# Walk into it to burst into soul orbs (SoulOrb.spawn). One use.

var orbs: int = 12
var _used: bool = false
var _t: float = 0.0
var _visual: MeshInstance3D

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: SphereShape3D = SphereShape3D.new()
	shape.radius = 0.9
	cs.shape = shape
	cs.position = Vector3(0.0, 0.7, 0.0)
	add_child(cs)
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.6
	sm.radial_segments = 8
	sm.rings = 4
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.95, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.9, 1.0)
	mat.emission_energy_multiplier = 2.0
	_visual = MeshInstance3D.new()
	_visual.mesh = sm
	_visual.material_override = mat
	_visual.position = Vector3(0.0, 0.7, 0.0)
	add_child(_visual)

func _process(delta: float) -> void:
	_t += delta
	if _visual != null:
		_visual.position.y = 0.7 + sin(_t * 2.4) * 0.1

func _on_body(body: Node3D) -> void:
	if _used or not body.is_in_group("player"):
		return
	_used = true
	SoulOrb.spawn(get_parent(), global_position + Vector3(0.0, 0.7, 0.0), orbs, 1.0)
	queue_free()
