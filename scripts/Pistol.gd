class_name Pistol
extends Node3D

signal ammo_changed(current: int, max: int)
signal reloading_changed(is_reloading: bool)
signal shot_fired()

@export_group("Pistol Settings")
@export var max_ammo: int = 12
@export var reload_time: float = 0.9
@export var fire_range: float = 100.0
@export var body_damage: float = 25.0
@export var headshot_damage: float = 50.0

@export_group("Spread Settings")
@export var base_spread: float = 0.01
@export var move_spread_mult: float = 0.04
@export var air_spread_add: float = 0.05
@export var fire_spread_add: float = 0.03
@export var max_spread: float = 0.12
@export var spread_decay_rate: float = 8.0

var current_ammo: int = 12
var is_reloading: bool = false
var current_spread: float = 0.01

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

	var sight_mat: StandardMaterial3D = StandardMaterial3D.new()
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
		sway_offset.x = clampf(sway_offset.x - motion.relative.x * 0.0005, -0.03, 0.03)
		sway_offset.y = clampf(sway_offset.y + motion.relative.y * 0.0005, -0.03, 0.03)

func _process(delta: float) -> void:
	update_spread(delta)

	# Only fire when the mouse is captured, so the click that captures it doesn't shoot
	if Input.is_action_just_pressed("fire") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if current_ammo > 0 and not is_reloading:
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

	if current_spread > target_spread:
		current_spread = lerpf(current_spread, target_spread, 1.0 - exp(-spread_decay_rate * delta))
	else:
		current_spread = lerpf(current_spread, target_spread, 1.0 - exp(-15.0 * delta))
	current_spread = clampf(current_spread, base_spread, max_spread)

func get_spread() -> float:
	return current_spread

func fire_shot() -> void:
	current_ammo -= 1
	ammo_changed.emit(current_ammo, max_ammo)
	shot_fired.emit()

	current_spread = minf(max_spread, current_spread + fire_spread_add)
	kickback_offset = Vector3(0.01, 0.02, 0.06)
	kickback_rot = Vector3(deg_to_rad(8.0), deg_to_rad(randf_range(-2.0, 2.0)), 0.0)

	if player_ref:
		player_ref.apply_recoil(deg_to_rad(1.2), deg_to_rad(randf_range(-0.3, 0.3)))

	trigger_muzzle_flash()
	perform_hitscan()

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

func perform_hitscan() -> void:
	if not camera_ref:
		return

	var space_state: PhysicsDirectSpaceState3D = camera_ref.get_world_3d().direct_space_state
	var from_pos: Vector3 = camera_ref.global_position

	var cam_forward: Vector3 = -camera_ref.global_transform.basis.z
	var cam_right: Vector3 = camera_ref.global_transform.basis.x
	var cam_up: Vector3 = camera_ref.global_transform.basis.y

	var spread_angle: float = current_spread
	var rand_x: float = randf_range(-spread_angle, spread_angle)
	var rand_y: float = randf_range(-spread_angle, spread_angle)

	var ray_dir: Vector3 = (cam_forward + cam_right * rand_x + cam_up * rand_y).normalized()
	var to_pos: Vector3 = from_pos + ray_dir * fire_range

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from_pos, to_pos)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.collision_mask = (1 << 0) | (1 << 2) | (1 << 3)

	if player_ref:
		query.exclude = [player_ref.get_rid()]

	var hit_result: Dictionary = space_state.intersect_ray(query)
	if not hit_result.is_empty():
		var hit_pos: Vector3 = hit_result["position"] as Vector3
		var hit_norm: Vector3 = hit_result["normal"] as Vector3
		var collider: Object = hit_result["collider"] as Object

		spawn_hit_spark(hit_pos, hit_norm)

		var is_headshot: bool = false
		if collider is StaticBody3D:
			var sb: StaticBody3D = collider as StaticBody3D
			is_headshot = (sb.collision_layer & (1 << 3)) != 0 or sb.name == "Head"

		var damage_amount: float = headshot_damage if is_headshot else body_damage

		if collider != null:
			if collider.has_method("take_damage"):
				collider.call("take_damage", damage_amount, is_headshot)
			elif collider is Node and (collider as Node).get_parent() != null and (collider as Node).get_parent().has_method("take_damage"):
				(collider as Node).get_parent().call("take_damage", damage_amount, is_headshot)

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
