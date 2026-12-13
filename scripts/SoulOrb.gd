class_name SoulOrb
extends Node3D
# Cyan orb dropped by enemies: hops out, rests, then magnets to the player inside
# RunStats.pickup_radius. Collecting grants XP and run essence.

const MAX_ORBS: int = 60

var value: float = 1.0
var ground_y: float = 0.0

var _vel: Vector3 = Vector3.ZERO
var _landed: bool = false
var _magnetized: bool = false
var _magnet_speed: float = 6.0
var _age: float = 0.0
var _player: Player
var _stats: RunStats

# Spawns `count` orbs scattering from `pos` (feet position). Past MAX_ORBS the value is
# collected instantly instead, so a big horde can't flood the scene tree.
static func spawn(parent: Node, pos: Vector3, count: int, orb_value: float) -> void:
	var tree: SceneTree = parent.get_tree()
	var existing: int = tree.get_nodes_in_group("orb").size()
	for i in count:
		if existing + i >= MAX_ORBS:
			tree.call_group("run_stats", "collect_orb", orb_value)
			continue
		var orb: SoulOrb = SoulOrb.new()
		orb.value = orb_value
		orb.ground_y = pos.y + 0.3
		orb.position = pos + Vector3(0.0, 0.9, 0.0)
		orb._vel = Vector3(randf_range(-2.5, 2.5), randf_range(3.5, 5.5), randf_range(-2.5, 2.5))
		parent.add_child(orb)

# Cleaver Soul Pull: lock onto the player now. The normal magnet ramp continues from `speed`.
func pull_to_player(speed: float) -> void:
	_magnetized = true
	_magnet_speed = maxf(_magnet_speed, speed)

func _ready() -> void:
	add_to_group("orb")
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.2, 0.95, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.1, 0.9, 1.0)
	mat.emission_energy_multiplier = 3.0
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Player
		_stats = get_tree().get_first_node_in_group("run_stats") as RunStats
		if _player == null or _stats == null:
			return
	if _stats.is_dead:
		return
	_age += delta

	var chest: Vector3 = _player.global_position + Vector3(0.0, 1.1, 0.0)
	var to_p: Vector3 = chest - global_position
	var dist: float = to_p.length()

	if not _magnetized and _age > 0.35 and dist < _stats.pickup_radius:
		_magnetized = true

	if _magnetized:
		_magnet_speed = minf(40.0, _magnet_speed + 70.0 * delta)
		if dist < 0.6:
			_stats.collect_orb(value)
			queue_free()
			return
		global_position += to_p / maxf(dist, 0.001) * minf(_magnet_speed * delta, dist)
		return

	if not _landed:
		_vel.y -= 14.0 * delta
		position += _vel * delta
		if position.y <= ground_y and _vel.y < 0.0:
			position.y = ground_y
			_landed = true
	else:
		position.y = ground_y + sin(_age * 3.0) * 0.05
