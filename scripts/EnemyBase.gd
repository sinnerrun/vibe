class_name EnemyBase
extends CharacterBody3D
# Shared enemy logic: procedural body + glowing crit-core head, damage/flash/death,
# gravity, separation, stuck-avoidance. Subclasses override configure() and think().

signal died(enemy: EnemyBase)

const GOLD: Color = Color(1.0, 0.8, 0.2)

var max_hp: float = 40.0
var move_speed: float = 7.0
var contact_damage: float = 10.0
var attack_cooldown: float = 0.8
var essence_reward: float = 2.0
var body_color: Color = Color(0.85, 0.08, 0.12)
var body_radius: float = 0.4
var body_height: float = 1.7
var accel: float = 30.0
var hp_mult: float = 1.0   # set by the spawner BEFORE add_child

var current_hp: float = 40.0
var is_dead: bool = false
var player: Player
var knockback: Vector3 = Vector3.ZERO

var _attack_timer: float = 0.0
var _body_mat: StandardMaterial3D
var _head_mat: StandardMaterial3D
var _body_col: CollisionShape3D
var _head_col: CollisionShape3D
var _flash_tween: Tween
var _sep_vec: Vector3 = Vector3.ZERO
var _stuck_check_timer: float = 0.5
var _last_check_pos: Vector3 = Vector3.ZERO
var _avoid_timer: float = 0.0
var _avoid_side: float = 1.0

# Override in subclasses to set stats / colors / size.
func configure() -> void:
	pass

# Override: return the desired horizontal velocity for this tick.
func think(_delta: float) -> Vector3:
	return Vector3.ZERO

func _ready() -> void:
	configure()
	max_hp *= hp_mult
	current_hp = max_hp
	collision_layer = 1 << 2   # layer 3: enemy
	collision_mask = 1         # world only (enemies never block the player)
	add_to_group("enemy")
	build_body()
	player = get_tree().get_first_node_in_group("player") as Player
	_last_check_pos = global_position

func build_body() -> void:
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = body_color
	_body_mat.roughness = 0.5
	_head_mat = StandardMaterial3D.new()
	_head_mat.albedo_color = GOLD
	_head_mat.emission_enabled = true
	_head_mat.emission = GOLD
	_head_mat.emission_energy_multiplier = 1.8

	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = body_radius
	cap.height = body_height
	_body_col = CollisionShape3D.new()
	_body_col.shape = cap
	_body_col.position = Vector3(0.0, body_height * 0.5, 0.0)
	add_child(_body_col)

	var cap_mesh: CapsuleMesh = CapsuleMesh.new()
	cap_mesh.radius = body_radius
	cap_mesh.height = body_height
	var body_mi: MeshInstance3D = MeshInstance3D.new()
	body_mi.mesh = cap_mesh
	body_mi.material_override = _body_mat
	body_mi.position = _body_col.position
	add_child(body_mi)

	# Crit core: separate body on layer 4 so the Pistol can tell headshots by layer.
	var head: AnimatableBody3D = AnimatableBody3D.new()
	head.name = "Head"
	head.collision_layer = 1 << 3
	head.collision_mask = 0
	head.position = Vector3(0.0, body_height + 0.1, 0.0)
	add_child(head)
	var sph: SphereShape3D = SphereShape3D.new()
	sph.radius = 0.3
	_head_col = CollisionShape3D.new()
	_head_col.shape = sph
	head.add_child(_head_col)
	var sph_mesh: SphereMesh = SphereMesh.new()
	sph_mesh.radius = 0.25
	sph_mesh.height = 0.5
	var head_mi: MeshInstance3D = MeshInstance3D.new()
	head_mi.mesh = sph_mesh
	head_mi.material_override = _head_mat
	head.add_child(head_mi)

func _physics_process(delta: float) -> void:
	if is_dead or player == null:
		return
	_attack_timer = maxf(0.0, _attack_timer - delta)

	var desired: Vector3 = think(delta)
	desired = apply_avoidance(desired, delta)
	desired += get_separation()

	# Face the player
	var to_player: Vector3 = player.global_position - global_position
	to_player.y = 0.0
	if to_player.length_squared() > 0.01:
		var target_yaw: float = atan2(-to_player.x, -to_player.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-10.0 * delta))

	var w: float = 1.0 - exp(-accel * delta)
	velocity.x = lerpf(velocity.x, desired.x + knockback.x, w)
	velocity.z = lerpf(velocity.z, desired.z + knockback.z, w)
	if not is_on_floor():
		velocity.y -= 19.6 * delta
	knockback = knockback.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * delta))
	move_and_slide()

	if global_position.y < -20.0:
		queue_free()

# If we barely moved in 0.5s while trying to, sidestep for a moment (gets around cover).
func apply_avoidance(desired: Vector3, delta: float) -> Vector3:
	_stuck_check_timer -= delta
	if _stuck_check_timer <= 0.0:
		_stuck_check_timer = 0.5
		var moved: float = (global_position - _last_check_pos).length()
		_last_check_pos = global_position
		if desired.length() > 1.0 and moved < desired.length() * 0.5 * 0.25:
			_avoid_timer = 0.7
			_avoid_side = 1.0 if randf() < 0.5 else -1.0
	if _avoid_timer > 0.0:
		_avoid_timer -= delta
		return desired.rotated(Vector3.UP, _avoid_side * 1.2)
	return desired

# Soft push away from nearby enemies, recomputed every 3rd physics frame per enemy.
func get_separation() -> Vector3:
	if (Engine.get_physics_frames() + get_instance_id()) % 3 == 0:
		_sep_vec = Vector3.ZERO
		for other: Node in get_tree().get_nodes_in_group("enemy"):
			if other == self or not (other is Node3D):
				continue
			var diff: Vector3 = global_position - (other as Node3D).global_position
			diff.y = 0.0
			var d: float = diff.length()
			if d > 0.001 and d < 1.1:
				_sep_vec += diff / d * (1.1 - d) * 4.0
	return _sep_vec

func apply_knockback(impulse: Vector3) -> void:
	knockback += Vector3(impulse.x, 0.0, impulse.z)

# Returns true if this hit killed the enemy.
func take_damage(amount: float, is_headshot: bool) -> bool:
	if is_dead:
		return false
	current_hp = maxf(0.0, current_hp - amount)
	play_hit_flash(is_headshot)
	if current_hp <= 0.0:
		die()
		return true
	return false

func play_hit_flash(is_headshot: bool) -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_method(set_flash, 1.0, 0.0, 0.14 if not is_headshot else 0.2)

func set_flash(v: float) -> void:
	_body_mat.emission_enabled = v > 0.01
	_body_mat.emission = Color.WHITE
	_body_mat.emission_energy_multiplier = v * 2.5
	_head_mat.emission = GOLD.lerp(Color.WHITE, v)
	_head_mat.emission_energy_multiplier = 1.8 + v * 2.0

func die() -> void:
	is_dead = true
	_body_col.set_deferred("disabled", true)
	_head_col.set_deferred("disabled", true)
	# TEMP until SoulOrbs (milestone 3): reward the run directly.
	get_tree().call_group("run_stats", "register_kill", essence_reward)
	died.emit(self)
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.15)
	tw.tween_callback(queue_free)
