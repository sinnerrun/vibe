class_name SpitterProjectile
extends Node3D
# Slow glowing slag round. Swept ray each physics step (no tunnelling, no physics body).
# Hits world (layer 1) and player (layer 2) only: passes through other enemies.
# Uses collision layer 6 (enemy_projectile) semantics: mask = world + player.

const SPEED: float = 16.0
const LIFETIME: float = 6.0
const DAMAGE: float = 14.0
const RADIUS: float = 0.22
const AMBER: Color = Color(1.0, 0.55, 0.1)    # #FF8C1A
const SLAG: Color = Color(0.85, 0.22, 0.12)   # #D9381E

var direction: Vector3 = Vector3.FORWARD
var _age: float = 0.0

func _ready() -> void:
	var core_mat: StandardMaterial3D = StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = AMBER
	core_mat.emission_enabled = true
	core_mat.emission = AMBER
	core_mat.emission_energy_multiplier = 4.0
	var core_mesh: SphereMesh = SphereMesh.new()
	core_mesh.radius = RADIUS
	core_mesh.height = RADIUS * 2.0
	core_mesh.material = core_mat
	var core: MeshInstance3D = MeshInstance3D.new()
	core.mesh = core_mesh
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)

	# Ember trail: stays in world space so it streaks behind the round
	var ember_mat: StandardMaterial3D = StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.vertex_color_use_as_albedo = true
	var ember_mesh: SphereMesh = SphereMesh.new()
	ember_mesh.radius = 0.05
	ember_mesh.height = 0.1
	ember_mesh.material = ember_mat
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, AMBER)
	ramp.set_color(1, Color(0.15, 0.1, 0.08, 0.0))
	var trail: CPUParticles3D = CPUParticles3D.new()
	trail.mesh = ember_mesh
	trail.amount = 18
	trail.lifetime = 0.4
	trail.local_coords = false
	trail.direction = Vector3.ZERO
	trail.spread = 180.0
	trail.initial_velocity_min = 0.2
	trail.initial_velocity_max = 0.7
	trail.gravity = Vector3(0.0, -1.5, 0.0)
	trail.color_ramp = ramp
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)

func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	var from: Vector3 = global_position
	var step: Vector3 = direction * SPEED * delta
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + step + direction * RADIUS)
	query.collision_mask = (1 << 0) | (1 << 1)
	query.collide_with_areas = false
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = from + step
		return
	var collider: Object = hit["collider"] as Object
	if collider != null and collider.has_method("take_damage"):
		collider.call("take_damage", DAMAGE)
	burst(hit["position"] as Vector3)
	queue_free()

# Small slag/spark burst at the impact point.
func burst(pos: Vector3) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = SLAG
	mat.emission_enabled = true
	mat.emission = AMBER
	mat.emission_energy_multiplier = 3.0
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.04
	mesh.height = 0.08
	mesh.material = mat
	var p: CPUParticles3D = CPUParticles3D.new()
	p.mesh = mesh
	p.amount = 16
	p.lifetime = 0.35
	p.one_shot = true
	p.explosiveness = 0.95
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0.0, -9.0, 0.0)
	scene.add_child(p)
	p.global_position = pos
	p.emitting = true
	scene.get_tree().create_timer(0.6).timeout.connect(p.queue_free)
