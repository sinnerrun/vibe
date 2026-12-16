class_name EnemyBase
extends CharacterBody3D
# Shared enemy logic. One full-height collider (layer 3); a hit in the top HEAD_ZONE of it
# counts as a headshot (is_head_hit). Handles navmesh pathing, crouch-crawling under low
# ceilings, separation, damage/flash/death and orb drops. Subclasses override configure()/think().

signal died(enemy: EnemyBase)

const GOLD: Color = Color(1.0, 0.8, 0.2)

var max_hp: float = 40.0
var move_speed: float = 4.5
var contact_damage: float = 10.0
var attack_cooldown: float = 0.8
var orb_min: int = 1
var orb_max: int = 3
var body_color: Color = Color(0.85, 0.08, 0.12)
var body_radius: float = 0.38
var stand_height: float = 1.75
var crouch_height: float = 1.0
var accel: float = 30.0
var head_zone: float = 0.5          # top N metres of the standing collider count as head
var head_radius: float = 0.27
var head_drop: float = 0.0          # sinks the head into the shoulders (Brute)
var head_color: Color = Color(0.0, 0.0, 0.0, 0.0)   # alpha 0 = auto (lighter body colour)
var core_color: Color = GOLD
var can_crouch: bool = true         # false = too tall for the 1.3 m tunnel
var knockback_mult: float = 1.0
var nav_layers: int = 1             # 1 = crawl navmesh (height 1.0), 2 = heavy navmesh (height 2.5)
var hp_mult: float = 1.0   # set by the spawner BEFORE add_child

var current_hp: float = 40.0
var is_dead: bool = false
var player: Player
var knockback: Vector3 = Vector3.ZERO
var nav_dir: Vector3 = Vector3.ZERO
var cur_height: float = 1.75

var _attack_timer: float = 0.0
var _visual: Node3D
var _body_mat: StandardMaterial3D
var _head_mat: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _body_col: CollisionShape3D
var _capsule: CapsuleShape3D
var _flash_tween: Tween
# Level editor knobs (all neutral by default, so horde enemies behave exactly as before)
var speed_mult: float = 1.0
var damage_mult: float = 1.0
var wake_radius: float = 0.0      # > 0: stands still until the player comes this close
var _awake: bool = false
var _flash_mats: Array[StandardMaterial3D] = []   # extra materials that flash white on a hit
var _limbs: Array = []                            # [pivot, base_rot_x, amp, sign] for the walk cycle
var _gait: float = 0.0
var _sep_vec: Vector3 = Vector3.ZERO
var _stuck_check_timer: float = 0.5
var _last_check_pos: Vector3 = Vector3.ZERO
var _avoid_timer: float = 0.0
var _avoid_side: float = 1.0
var _path: PackedVector3Array = PackedVector3Array()
var _path_i: int = 0
var _repath_timer: float = 0.0
var _direct: bool = false
var _ceiling_low: bool = false

# Override in subclasses to set stats / colors / size.
func configure() -> void:
	pass

# Override: return the desired horizontal velocity for this tick.
func think(_delta: float) -> Vector3:
	return Vector3.ZERO

func _ready() -> void:
	configure()
	max_hp *= hp_mult
	move_speed *= speed_mult
	contact_damage *= damage_mult
	current_hp = max_hp
	cur_height = stand_height
	collision_layer = 1 << 2   # layer 3: enemy
	collision_mask = 1         # world only (enemies never block the player)
	add_to_group("enemy")
	build_body()
	player = get_tree().get_first_node_in_group("player") as Player
	_last_check_pos = global_position
	_repath_timer = randf() * 0.3

func build_body() -> void:
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = body_color
	_body_mat.roughness = 0.5
	_head_mat = StandardMaterial3D.new()
	_head_mat.albedo_color = head_color if head_color.a > 0.0 else body_color.lightened(0.3)
	_head_mat.roughness = 0.45
	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = core_color
	_core_mat.emission_enabled = true
	_core_mat.emission = core_color
	_core_mat.emission_energy_multiplier = 2.5

	_capsule = CapsuleShape3D.new()
	_capsule.radius = body_radius
	_capsule.height = stand_height
	_body_col = CollisionShape3D.new()
	_body_col.shape = _capsule
	_body_col.position = Vector3(0.0, stand_height * 0.5, 0.0)
	add_child(_body_col)

	# Visual root squashes vertically when crouch-crawling.
	_visual = Node3D.new()
	add_child(_visual)

	_flash_mats.append(_body_mat)
	if not build_silhouette():
		var torso_h: float = stand_height - 0.3
		var torso_mesh: CapsuleMesh = CapsuleMesh.new()
		torso_mesh.radius = body_radius
		torso_mesh.height = torso_h
		var torso: MeshInstance3D = MeshInstance3D.new()
		torso.mesh = torso_mesh
		torso.material_override = _body_mat
		torso.position = Vector3(0.0, torso_h * 0.5, 0.0)
		_visual.add_child(torso)

		var head_r: float = head_radius
		var head_y: float = stand_height - head_r - head_drop
		var head_mesh: SphereMesh = SphereMesh.new()
		head_mesh.radius = head_r
		head_mesh.height = head_r * 2.0
		var head: MeshInstance3D = MeshInstance3D.new()
		head.mesh = head_mesh
		head.material_override = _head_mat
		head.position = Vector3(0.0, head_y, 0.0)
		_visual.add_child(head)

		# Glowing crit core on the face (faces -Z, which is turned toward the player)
		var core_mesh: SphereMesh = SphereMesh.new()
		core_mesh.radius = 0.11
		core_mesh.height = 0.22
		var core: MeshInstance3D = MeshInstance3D.new()
		core.mesh = core_mesh
		core.material_override = _core_mat
		core.position = Vector3(0.0, head_y + 0.02, -head_r * 0.85)
		_visual.add_child(core)
	build_extra_visuals()

# Override and return true to build the whole body yourself (torso, head, Crit-Core) from
# multi-part low-poly pieces. Keep the head inside the top `head_zone` metres and the Crit-Core
# on _core_mat (-Z faces the player). The collider and is_head_hit never change.
func build_silhouette() -> bool:
	return false

# Register a material so it flashes white with the body on a hit.
func track_flash(m: StandardMaterial3D) -> StandardMaterial3D:
	_flash_mats.append(m)
	return m

func make_pivot(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, parent: Node3D = null) -> Node3D:
	var n: Node3D = Node3D.new()
	n.position = pos
	n.rotation_degrees = rot_deg
	(parent if parent != null else _visual).add_child(n)
	return n

func part_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func part_cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, sides: int = 8) -> MeshInstance3D:
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = sides
	cm.rings = 1
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func part_sphere(parent: Node3D, radius: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi

# Walk cycle: this pivot swings about X by `amp` radians, scaled by how fast the body moves.
func add_limb(pivot: Node3D, amp: float, sgn: float) -> void:
	_limbs.append([pivot, pivot.rotation.x, amp, sgn])

func _process(delta: float) -> void:
	if is_dead or _limbs.is_empty():
		return
	var speed: float = Vector2(velocity.x, velocity.z).length()
	var k: float = clampf(speed / maxf(move_speed, 0.1), 0.0, 1.0)
	_gait += speed * delta * 2.4
	for l: Array in _limbs:
		var pv: Node3D = l[0] as Node3D
		pv.rotation.x = float(l[1]) + sin(_gait) * float(l[2]) * float(l[3]) * k

# Override to add silhouette pieces (plates, coat...) under _visual.
func build_extra_visuals() -> void:
	pass

func make_mat(color: Color, rough: float = 0.75) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m

func add_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	_visual.add_child(mi)
	return mi

# Headshot test used by the Pistol: is this world-space hit point in the head zone?
func is_head_hit(world_pos: Vector3) -> bool:
	var scale_y: float = cur_height / stand_height
	return (world_pos.y - global_position.y) >= cur_height - head_zone * scale_y

func _physics_process(delta: float) -> void:
	if player == null and not is_dead:
		# Enemies placed by a level are built before the player exists: find it lazily
		player = get_tree().get_first_node_in_group("player") as Player
	if is_dead or player == null:
		return
	if wake_radius > 0.0 and not _awake:
		var dx: float = player.global_position.x - global_position.x
		var dz: float = player.global_position.z - global_position.z
		if dx * dx + dz * dz > wake_radius * wake_radius:
			return
		_awake = true
	_attack_timer = maxf(0.0, _attack_timer - delta)

	update_crouch(delta)
	update_nav(delta)
	var desired: Vector3 = think(delta)
	desired = apply_avoidance(desired, delta)
	desired += get_separation()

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

func ray_hits_world(from: Vector3, to: Vector3) -> bool:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 1
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func has_los_to_player() -> bool:
	var up: Vector3 = Vector3(0.0, 0.8, 0.0)
	return not ray_hits_world(global_position + up, player.global_position + up)

# Crawl under low ceilings (the 1.3 m tunnel): look straight up here and ~0.9 m ahead.
func update_crouch(delta: float) -> void:
	if not can_crouch:
		return
	if (Engine.get_physics_frames() + get_instance_id()) % 2 == 0:
		var ahead: Vector3 = global_position
		var h: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
		if h.length() > 0.5:
			ahead += h.normalized() * 0.9
		_ceiling_low = ceiling_low_at(global_position) or ceiling_low_at(ahead)
	var target: float = crouch_height if _ceiling_low else stand_height
	cur_height = lerpf(cur_height, target, 1.0 - exp(-12.0 * delta))
	_capsule.height = cur_height
	_body_col.position.y = cur_height * 0.5
	_visual.scale.y = cur_height / stand_height

func ceiling_low_at(p: Vector3) -> bool:
	return ray_hits_world(p + Vector3(0.0, 0.1, 0.0), p + Vector3(0.0, stand_height + 0.1, 0.0))

# Follow the navmesh path to the player; go straight when close with a clear line.
func update_nav(delta: float) -> void:
	var to_p: Vector3 = player.global_position - global_position
	to_p.y = 0.0
	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = 0.3 + randf() * 0.2
		_direct = to_p.length() < 4.0 and has_los_to_player()
		_path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, player.global_position, true, nav_layers)
		_path_i = 1 if _path.size() > 1 else 0
	if _direct or _path.size() < 2:
		nav_dir = to_p.normalized() if to_p.length() > 0.01 else Vector3.ZERO
		return
	while _path_i < _path.size() - 1:
		var wp: Vector3 = _path[_path_i] - global_position
		wp.y = 0.0
		if wp.length() < 0.7:
			_path_i += 1
		else:
			break
	var d: Vector3 = _path[_path_i] - global_position
	d.y = 0.0
	nav_dir = d.normalized() if d.length() > 0.01 else Vector3.ZERO

# Fallback: if we barely moved in 0.5 s while trying to, sidestep for a moment.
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
			var min_d: float = body_radius + 0.15
			if other is EnemyBase:
				min_d += (other as EnemyBase).body_radius
			else:
				min_d += 0.4
			if d > 0.001 and d < min_d:
				_sep_vec += diff / d * (min_d - d) * 4.0
	return _sep_vec

func apply_knockback(impulse: Vector3) -> void:
	knockback += Vector3(impulse.x, 0.0, impulse.z) * knockback_mult

# Shared melee behaviour: chase along the path, hit when in reach with a clear line.
func melee_think(reach: float, max_dy: float) -> Vector3:
	var to_player: Vector3 = player.global_position - global_position
	var dy: float = absf(to_player.y)
	to_player.y = 0.0
	if to_player.length() <= reach and dy < max_dy:
		if _attack_timer <= 0.0 and has_los_to_player():
			_attack_timer = attack_cooldown
			play_attack_anim()
			player.take_damage(contact_damage)
		return nav_dir * move_speed * 0.15
	return nav_dir * move_speed

func play_attack_anim() -> void:
	pass

# Returns true if this hit killed the enemy.
# Melee hook: cancels an attack telegraph. Only the Spitter has one.
func interrupt_windup() -> void:
	pass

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
	_flash_tween.tween_method(set_flash, 1.0, 0.0, 0.2 if is_headshot else 0.14)

func set_flash(v: float) -> void:
	_body_mat.emission_enabled = v > 0.01
	_body_mat.emission = Color.WHITE
	_body_mat.emission_energy_multiplier = v * 2.5
	for fm: StandardMaterial3D in _flash_mats:
		if fm != _body_mat:
			fm.emission_enabled = v > 0.01
			fm.emission = Color.WHITE
			fm.emission_energy_multiplier = v * 2.5
	_core_mat.emission = core_color.lerp(Color.WHITE, v)
	_core_mat.emission_energy_multiplier = 2.5 + v * 2.0

func die() -> void:
	is_dead = true
	_body_col.set_deferred("disabled", true)
	get_tree().call_group("run_stats", "on_enemy_killed", global_position)
	SoulOrb.spawn(get_parent(), global_position, randi_range(orb_min, orb_max), 1.0)
	died.emit(self)
	var tw: Tween = create_tween()
	tw.tween_property(self, "scale", Vector3(0.01, 0.01, 0.01), 0.15)
	tw.tween_callback(queue_free)
