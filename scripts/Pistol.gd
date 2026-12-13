class_name Pistol
extends Node3D

signal ammo_changed(current: int, max: int)
signal reloading_changed(is_reloading: bool)
signal shot_fired()
signal crit_hit()
signal combo_changed(combo: int)
signal overload_changed(armed: bool)

@export_group("Pistol Settings")
@export var max_ammo: int = 12
@export var reload_time: float = 0.9
@export var fire_range: float = 100.0
@export var body_damage: float = 25.0
@export var headshot_damage: float = 50.0

@export_group("Spread Settings")
@export var base_spread: float = 0.0
@export var move_spread_mult: float = 0.006
@export var air_spread_add: float = 0.025
@export var fire_spread_add: float = 0.015
@export var max_spread: float = 0.06
@export var spread_decay_rate: float = 8.0
@export var crouch_spread_mult: float = 0.5
@export var crouch_recoil_mult: float = 0.5

@export_group("Fire & Crit Combo")
@export var fire_cooldown: float = 0.16
@export var combo_timeout: float = 4.0

var current_ammo: int = 12
var is_reloading: bool = false
var current_spread: float = 0.0
var fire_timer: float = 0.0
var crit_combo: int = 0
var overcharged: bool = false
var sight_mat: StandardMaterial3D
var _casts_this_pull: int = 0
var _tracer_mat: StandardMaterial3D
var _tracer_mat_hot: StandardMaterial3D

# Card limits. Hard cap on ray casts per trigger pull so Split x Ricochet x Pierce can't explode.
const MAX_SEGMENTS_PER_RAY: int = 8
const MAX_CASTS_PER_PULL: int = 40
const SPLIT_ANGLE_DEG: float = 4.0
const SIDE_PELLET_SCALE: float = 0.6
const BOUNCE_DAMAGE_SCALE: float = 0.8
var combo_timer: float = 0.0

# Chained crit shots (one per trigger pull) refund ammo at these combo counts.
# 15+ refunds 5 every 5 crits. A pull with no crit (body hit or miss) resets the chain.
const COMBO_REFUNDS: Dictionary = {3: 1, 5: 3, 10: 4}

# Visual offsets & sway
var rest_position: Vector3 = Vector3(0.2, -0.22, -0.4)
var rest_rotation: Vector3 = Vector3.ZERO
var kickback_offset: Vector3 = Vector3.ZERO
var kickback_rot: Vector3 = Vector3.ZERO
var sway_offset: Vector2 = Vector2.ZERO
var bob_offset: Vector3 = Vector3.ZERO
var reload_pos: Vector3 = Vector3.ZERO
var reload_rot: Vector3 = Vector3.ZERO

# Child node refs created procedurally
var muzzle_flash_light: OmniLight3D
var muzzle_flash_mesh: MeshInstance3D
var reload_tween: Tween

# Player & Camera refs
var player_ref: Player
var camera_ref: Camera3D

func _ready() -> void:
	current_ammo = max_ammo
	current_spread = base_spread
	position = rest_position
	rotation = rest_rotation
	add_to_group("pistol")

	build_procedural_gun()

	# Defer finding references until scene tree is fully built
	call_deferred("bind_references")

func bind_references() -> void:
	camera_ref = get_parent() as Camera3D
	var parent_node: Node = get_parent()
	while parent_node != null and not (parent_node is Player):
		parent_node = parent_node.get_parent()
	if parent_node is Player:
		player_ref = parent_node as Player
	if player_ref != null:
		player_ref.dash_started.connect(_on_dash_started)
	ammo_changed.emit(current_ammo, max_ammo)

func build_procedural_gun() -> void:
	# Materials
	var slide_mat: StandardMaterial3D = StandardMaterial3D.new()
	slide_mat.albedo_color = Color(0.15, 0.15, 0.18)
	slide_mat.metallic = 0.9
	slide_mat.roughness = 0.35

	var grip_mat: StandardMaterial3D = StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.1, 0.1, 0.12)
	grip_mat.roughness = 0.8

	var barrel_mat: StandardMaterial3D = StandardMaterial3D.new()
	barrel_mat.albedo_color = Color(0.7, 0.7, 0.75)
	barrel_mat.metallic = 0.95
	barrel_mat.roughness = 0.2

	sight_mat = StandardMaterial3D.new()
	sight_mat.albedo_color = Color(0.0, 0.9, 1.0)
	sight_mat.emission_enabled = true
	sight_mat.emission = Color(0.0, 0.9, 1.0)
	sight_mat.emission_energy_multiplier = 3.0

	# Slide
	var slide_mesh: BoxMesh = BoxMesh.new()
	slide_mesh.size = Vector3(0.05, 0.06, 0.2)
	slide_mesh.material = slide_mat
	var slide_node: MeshInstance3D = MeshInstance3D.new()
	slide_node.mesh = slide_mesh
	slide_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(slide_node)

	# Grip
	var grip_mesh: BoxMesh = BoxMesh.new()
	grip_mesh.size = Vector3(0.04, 0.12, 0.05)
	grip_mesh.material = grip_mat
	var grip_node: MeshInstance3D = MeshInstance3D.new()
	grip_node.mesh = grip_mesh
	grip_node.position = Vector3(0, -0.07, 0.04)
	grip_node.rotation_degrees = Vector3(-15, 0, 0)
	grip_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grip_node)

	# Barrel (longer so it sticks out past the slide)
	var barrel_mesh: CylinderMesh = CylinderMesh.new()
	barrel_mesh.top_radius = 0.012
	barrel_mesh.bottom_radius = 0.012
	barrel_mesh.height = 0.24
	barrel_mesh.material = barrel_mat
	var barrel_node: MeshInstance3D = MeshInstance3D.new()
	barrel_node.mesh = barrel_mesh
	barrel_node.position = Vector3(0, 0.01, -0.05)
	barrel_node.rotation_degrees = Vector3(90, 0, 0)
	barrel_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(barrel_node)

	# Sight Dot
	var sight_mesh: SphereMesh = SphereMesh.new()
	sight_mesh.radius = 0.005
	sight_mesh.height = 0.01
	sight_mesh.material = sight_mat
	var sight_node: MeshInstance3D = MeshInstance3D.new()
	sight_node.mesh = sight_mesh
	sight_node.position = Vector3(0, 0.035, -0.09)
	sight_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sight_node)

	# Muzzle Flash Light
	muzzle_flash_light = OmniLight3D.new()
	muzzle_flash_light.light_color = Color(1.0, 0.85, 0.4)
	muzzle_flash_light.light_energy = 3.0
	muzzle_flash_light.omni_range = 3.0
	muzzle_flash_light.visible = false
	muzzle_flash_light.position = Vector3(0, 0.01, -0.2)
	add_child(muzzle_flash_light)

	# Muzzle Flash Quad Mesh
	var flash_mat: StandardMaterial3D = StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.albedo_color = Color(1.0, 0.9, 0.5)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(1.0, 0.9, 0.5)
	flash_mat.emission_energy_multiplier = 4.0
	flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED

	var flash_quad: QuadMesh = QuadMesh.new()
	flash_quad.size = Vector2(0.08, 0.08)
	flash_quad.material = flash_mat

	muzzle_flash_mesh = MeshInstance3D.new()
	muzzle_flash_mesh.mesh = flash_quad
	muzzle_flash_mesh.position = Vector3(0.0, 0.01, -0.2)
	muzzle_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle_flash_mesh.visible = false
	add_child(muzzle_flash_mesh)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		sway_offset.x = clampf(sway_offset.x - motion.screen_relative.x * 0.0005, -0.03, 0.03)
		sway_offset.y = clampf(sway_offset.y + motion.screen_relative.y * 0.0005, -0.03, 0.03)

func _process(delta: float) -> void:
	update_spread(delta)

	fire_timer = maxf(0.0, fire_timer - delta)
	if crit_combo > 0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			crit_combo = 0
			combo_changed.emit(0)

	# Only fire when the mouse is captured, so the click that captures it doesn't shoot
	if Input.is_action_just_pressed("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if current_ammo > 0 and not is_reloading:
			if fire_timer <= 0.0:
				fire_shot()
		elif current_ammo == 0 and not is_reloading:
			start_reload()

	if Input.is_action_just_pressed("reload") and current_ammo < max_ammo and not is_reloading:
		start_reload()

	var lerp_weight: float = 1.0 - exp(-12.0 * delta)
	sway_offset = sway_offset.lerp(Vector2.ZERO, lerp_weight)
	kickback_offset = kickback_offset.lerp(Vector3.ZERO, lerp_weight)
	kickback_rot = kickback_rot.lerp(Vector3.ZERO, lerp_weight)

	if player_ref and player_ref.is_on_floor():
		var p_vel: Vector3 = player_ref.velocity
		var horiz_spd: float = Vector2(p_vel.x, p_vel.z).length()
		if horiz_spd > 0.5:
			var time: float = Time.get_ticks_msec() * 0.008
			bob_offset.x = sin(time) * 0.008
			bob_offset.y = cos(time * 2.0) * 0.006
		else:
			bob_offset = bob_offset.lerp(Vector3.ZERO, lerp_weight)
	else:
		bob_offset = bob_offset.lerp(Vector3.ZERO, lerp_weight)

	# reload_pos / reload_rot are driven by the reload tween and added on top
	position = rest_position + Vector3(sway_offset.x, sway_offset.y, 0.0) + kickback_offset + bob_offset + reload_pos
	rotation = rest_rotation + kickback_rot + Vector3(-sway_offset.y * 0.5, sway_offset.x * 0.5, 0.0) + reload_rot

func update_spread(delta: float) -> void:
	var target_spread: float = base_spread
	if player_ref:
		var speed: float = Vector2(player_ref.velocity.x, player_ref.velocity.z).length()
		target_spread += speed * move_spread_mult
		if not player_ref.is_on_floor():
			target_spread += air_spread_add

	if player_ref and player_ref.is_crouching:
		target_spread *= crouch_spread_mult

	if current_spread > target_spread:
		current_spread = lerpf(current_spread, target_spread, 1.0 - exp(-spread_decay_rate * delta))
	else:
		current_spread = lerpf(current_spread, target_spread, 1.0 - exp(-15.0 * delta))
	current_spread = clampf(current_spread, base_spread, max_spread)
	if current_spread < 0.0008 and target_spread <= 0.0008:
		current_spread = base_spread

func get_spread() -> float:
	return current_spread

func fire_shot() -> void:
	var was_full: bool = current_ammo == max_ammo
	current_ammo -= 1
	ammo_changed.emit(current_ammo, max_ammo)
	shot_fired.emit()
	var rate: float = 1.0
	if player_ref != null and player_ref.stats != null:
		rate = player_ref.stats.fire_rate_mult
	fire_timer = fire_cooldown / rate

	var cm: float = 1.0
	if player_ref and player_ref.is_crouching:
		cm = crouch_recoil_mult

	kickback_offset = Vector3(0.01, 0.02, 0.06) * cm
	kickback_rot = Vector3(deg_to_rad(8.0 * cm), deg_to_rad(randf_range(-2.0, 2.0) * cm), 0.0)

	if player_ref:
		player_ref.apply_recoil(deg_to_rad(1.2) * cm, deg_to_rad(randf_range(-0.3, 0.3)) * cm)

	trigger_muzzle_flash()
	# Ray first, bloom after: the first shot from a settled stance is dead-center.
	var crit: bool = perform_hitscan()
	# Overload: a crit from a shot fired at a FULL magazine overcharges the next shot.
	if was_full and crit and card_rank("overload") > 0:
		set_overcharged(true)
	current_spread = minf(max_spread, current_spread + fire_spread_add * cm)
	update_combo(crit)

func update_combo(crit: bool) -> void:
	if not crit:
		if crit_combo > 0:
			crit_combo = 0
			combo_changed.emit(0)
		return
	crit_combo += 1
	combo_timer = combo_timeout
	var refund: int = refund_for_combo(crit_combo)
	if refund > 0:
		current_ammo = mini(max_ammo, current_ammo + refund)
		ammo_changed.emit(current_ammo, max_ammo)
	crit_hit.emit()
	combo_changed.emit(crit_combo)

func refund_for_combo(combo: int) -> int:
	if combo >= 15 and combo % 5 == 0:
		return 5
	return int(COMBO_REFUNDS.get(combo, 0))

# Next combo count that pays out, as (combo_needed, bullets). Used by the HUD hint.
func get_next_milestone(combo: int) -> Vector2i:
	for n in range(combo + 1, combo + 6):
		var r: int = refund_for_combo(n)
		if r > 0:
			return Vector2i(n, r)
	return Vector2i(0, 0)

func trigger_muzzle_flash() -> void:
	if muzzle_flash_light == null or muzzle_flash_mesh == null:
		return
	muzzle_flash_light.visible = true
	muzzle_flash_mesh.visible = true
	var tw: Tween = create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(func() -> void:
		muzzle_flash_light.visible = false
		muzzle_flash_mesh.visible = false
	)

func card_rank(id: String) -> int:
	if player_ref != null and player_ref.stats != null:
		return player_ref.stats.get_upgrade_rank(id)
	return 0

func set_overcharged(armed: bool) -> void:
	if overcharged == armed:
		return
	overcharged = armed
	overload_changed.emit(armed)
	if sight_mat != null:
		var c: Color = Color(1.0, 0.45, 0.1) if armed else Color(0.0, 0.9, 1.0)
		sight_mat.albedo_color = c
		sight_mat.emission = c
		sight_mat.emission_energy_multiplier = 7.0 if armed else 3.0

# One trigger pull: the base ray plus Split Shot pellets (3/5/7 rays). Returns true if ANY
# ray landed a crit, which counts as a single combo step.
func perform_hitscan() -> bool:
	if not camera_ref:
		return false
	var cam_xform: Transform3D = camera_ref.global_transform
	var from_pos: Vector3 = cam_xform.origin
	var cam_up: Vector3 = cam_xform.basis.y
	var base_dir: Vector3 = (-cam_xform.basis.z \
		+ cam_xform.basis.x * randf_range(-current_spread, current_spread) \
		+ cam_up * randf_range(-current_spread, current_spread)).normalized()

	var split_rank: int = card_rank("split_shot")
	var bounces: int = card_rank("ricochet")
	var overload_rank: int = card_rank("overload")
	var overloaded: bool = overcharged
	var over_mult: float = 1.0
	var pierce: int = 0
	if overloaded:
		set_overcharged(false)   # the overcharge is spent by this pull
		over_mult = 2.5 + 0.5 * float(maxi(overload_rank, 1) - 1)
		pierce = maxi(overload_rank, 1)
	var tracers: bool = split_rank > 0 or bounces > 0 or overloaded

	var base_exclude: Array[RID] = []
	if player_ref:
		base_exclude.append(player_ref.get_rid())
	_casts_this_pull = 0
	var any_crit: bool = false
	for i in 1 + 2 * split_rank:
		var dir: Vector3 = base_dir
		var dmg_scale: float = 1.0
		if i > 0:
			# pellets fan out: -4, +4, -8, +8, -12, +12 degrees around the camera's up axis
			var fan_step: int = (i + 1) >> 1
			var side: float = -1.0 if (i & 1) == 1 else 1.0
			dir = base_dir.rotated(cam_up, deg_to_rad(SPLIT_ANGLE_DEG * float(fan_step)) * side)
			dmg_scale = SIDE_PELLET_SCALE
		if trace_ray(from_pos, dir, dmg_scale, bounces, pierce, over_mult, base_exclude.duplicate(), tracers, overloaded):
			any_crit = true
	return any_crit

# Follows one ray: damages the first enemy it meets (then stops, or pierces on when
# overcharged), bounces off world geometry (80% damage each time). Every collider it has
# already hit is excluded from later segments, and segments + casts are hard-capped.
func trace_ray(origin: Vector3, direction: Vector3, dmg_scale: float, bounces: int, pierce: int, over_mult: float, exclude: Array[RID], tracers: bool, hot: bool) -> bool:
	var space: PhysicsDirectSpaceState3D = camera_ref.get_world_3d().direct_space_state
	var crit: bool = false
	var dir: Vector3 = direction
	var pos0: Vector3 = origin
	var vis_from: Vector3 = origin
	if muzzle_flash_mesh != null:
		vis_from = muzzle_flash_mesh.global_position
	for seg in MAX_SEGMENTS_PER_RAY:
		if _casts_this_pull >= MAX_CASTS_PER_PULL:
			break
		_casts_this_pull += 1
		var end_pos: Vector3 = pos0 + dir * fire_range
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(pos0, end_pos)
		query.collide_with_bodies = true
		query.collide_with_areas = false
		query.collision_mask = (1 << 0) | (1 << 2) | (1 << 3)
		query.exclude = exclude
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			if tracers:
				draw_tracer(vis_from, end_pos, hot)
			break
		var hit_pos: Vector3 = hit["position"] as Vector3
		var hit_norm: Vector3 = hit["normal"] as Vector3
		var collider: Object = hit["collider"] as Object
		if tracers:
			draw_tracer(vis_from, hit_pos, hot)
		vis_from = hit_pos
		if _casts_this_pull <= 12:
			spawn_hit_spark(hit_pos, hit_norm)

		var target: Node = collider as Node
		if target != null and not target.has_method("take_damage") and target.get_parent() != null:
			target = target.get_parent()

		if target != null and target.has_method("take_damage"):
			# Crit = enemy_head layer (4) OR the enemy reports the point is in its head zone.
			var is_headshot: bool = false
			if collider is CollisionObject3D:
				is_headshot = ((collider as CollisionObject3D).collision_layer & (1 << 3)) != 0
			if not is_headshot and target.has_method("is_head_hit"):
				is_headshot = bool(target.call("is_head_hit", hit_pos))
			var damage_amount: float = (headshot_damage if is_headshot else body_damage) * dmg_scale * over_mult
			if player_ref != null and player_ref.stats != null:
				damage_amount *= player_ref.stats.damage_mult
				if is_headshot and not player_ref.is_on_floor():
					damage_amount *= 1.0 + player_ref.stats.airborne_crit_bonus
			var killed: bool = bool(target.call("take_damage", damage_amount, is_headshot))
			if is_headshot:
				crit = true
				if killed and card_rank("explosive") > 0:
					explode(hit_pos, damage_amount, card_rank("explosive"), target)
			if pierce > 0 and collider is CollisionObject3D:
				pierce -= 1
				exclude.append((collider as CollisionObject3D).get_rid())
				pos0 = hit_pos + dir * 0.05
				continue
			break

		# World geometry: ricochet if we still have bounces
		if bounces > 0:
			bounces -= 1
			dmg_scale *= BOUNCE_DAMAGE_SCALE
			dir = dir.bounce(hit_norm)
			pos0 = hit_pos + hit_norm * 0.02
			continue
		break
	return crit

# Explosive Headshots: AoE around a crit kill. Radius 4.0/4.75/5.5 m, 50/65/80% of the
# killing shot's damage. Distance-based over the enemy group, so an enemy's body and head
# can never both be hit; blast kills don't chain.
func explode(center: Vector3, shot_damage: float, rank: int, killed_enemy: Node) -> void:
	var radius: float = 4.0 + 0.75 * float(rank - 1)
	var fraction: float = 0.5 + 0.15 * float(rank - 1)
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		if n == killed_enemy or not (n is EnemyBase):
			continue
		var e: EnemyBase = n as EnemyBase
		if e.is_dead:
			continue
		var mid: Vector3 = e.global_position + Vector3(0.0, e.cur_height * 0.5, 0.0)
		if mid.distance_to(center) <= radius:
			var away: Vector3 = e.global_position - center
			away.y = 0.0
			if away.length() > 0.01:
				e.apply_knockback(away.normalized() * 9.0)
			e.take_damage(shot_damage * fraction, false)
	explosion_visual(center, radius)

func explosion_visual(center: Vector3, radius: float) -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.55, 0.1, 0.55)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * 0.3
	scene.add_child(mi)
	mi.global_position = center
	var tw: Tween = mi.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * radius, 0.2).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.2)
	tw.chain().tween_callback(mi.queue_free)

# Short-lived tracer line (amber; hot orange when overcharged). Frees itself in 0.1 s.
func draw_tracer(from: Vector3, to: Vector3, hot: bool) -> void:
	var length: float = from.distance_to(to)
	var scene: Node = get_tree().current_scene
	if length < 0.05 or scene == null:
		return
	if _tracer_mat == null:
		_tracer_mat = StandardMaterial3D.new()
		_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_mat.albedo_color = Color(1.0, 0.9, 0.55)
		_tracer_mat_hot = StandardMaterial3D.new()
		_tracer_mat_hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_tracer_mat_hot.albedo_color = Color(1.0, 0.4, 0.1)
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.02, 0.02, 1.0) if not hot else Vector3(0.04, 0.04, 1.0)
	bm.material = _tracer_mat_hot if hot else _tracer_mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene.add_child(mi)
	var dir: Vector3 = (to - from) / length
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	mi.look_at_from_position((from + to) * 0.5, to, up)
	mi.scale = Vector3(1.0, 1.0, length)
	var tw: Tween = mi.create_tween()
	tw.tween_interval(0.06)
	tw.tween_callback(mi.queue_free)

func spawn_hit_spark(hit_pos: Vector3, hit_norm: Vector3) -> void:
	var main_scene: Node = get_tree().current_scene
	if not main_scene:
		return

	var spark_root: Node3D = Node3D.new()
	main_scene.add_child(spark_root)
	spark_root.global_position = hit_pos

	# Pick an up vector that isn't parallel to the normal, or look_at fails
	var up_vec: Vector3 = Vector3.UP
	if absf(hit_norm.dot(Vector3.UP)) > 0.99:
		up_vec = Vector3.RIGHT
	spark_root.look_at(hit_pos + hit_norm, up_vec)

	var particles: CPUParticles3D = CPUParticles3D.new()
	var p_mesh: SphereMesh = SphereMesh.new()
	p_mesh.radius = 0.02
	p_mesh.height = 0.04

	var p_mat: StandardMaterial3D = StandardMaterial3D.new()
	p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	p_mat.albedo_color = Color(1.0, 0.85, 0.3)
	p_mat.emission_enabled = true
	p_mat.emission = Color(1.0, 0.85, 0.3)
	p_mat.emission_energy_multiplier = 4.0
	p_mesh.material = p_mat

	particles.mesh = p_mesh
	particles.amount = 14
	particles.lifetime = 0.25
	particles.one_shot = true
	particles.explosiveness = 0.95
	# look_at points -Z toward the surface normal, so sparks go along -Z (away from the wall)
	particles.direction = Vector3(0, 0, -1)
	particles.spread = 45.0
	particles.initial_velocity_min = 4.0
	particles.initial_velocity_max = 8.0
	spark_root.add_child(particles)
	particles.emitting = true

	var timer: SceneTreeTimer = get_tree().create_timer(0.3)
	timer.timeout.connect(spark_root.queue_free)

func start_reload() -> void:
	if is_reloading or current_ammo == max_ammo:
		return

	is_reloading = true
	reloading_changed.emit(true)

	if reload_tween and reload_tween.is_valid():
		reload_tween.kill()

	var down_pos: Vector3 = Vector3(0.0, -0.15, 0.1)
	var down_rot: Vector3 = Vector3(deg_to_rad(-35.0), deg_to_rad(15.0), deg_to_rad(-20.0))

	reload_tween = create_tween()
	reload_tween.tween_property(self, "reload_pos", down_pos, reload_time * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reload_tween.parallel().tween_property(self, "reload_rot", down_rot, reload_time * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reload_tween.tween_property(self, "reload_pos", Vector3.ZERO, reload_time * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	reload_tween.parallel().tween_property(self, "reload_rot", Vector3.ZERO, reload_time * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	reload_tween.tween_callback(finish_reload)

func finish_reload() -> void:
	current_ammo = max_ammo
	is_reloading = false
	reloading_changed.emit(false)
	ammo_changed.emit(current_ammo, max_ammo)

func _on_dash_started() -> void:
	if player_ref != null and player_ref.stats != null and player_ref.stats.dash_reload:
		refill_ammo()

func refill_ammo() -> void:
	if is_reloading:
		return
	current_ammo = max_ammo
	ammo_changed.emit(current_ammo, max_ammo)

# Briefly blocks firing (used after closing the level-up menu so the click can't shoot).
func lock_fire(seconds: float) -> void:
	fire_timer = maxf(fire_timer, seconds)
