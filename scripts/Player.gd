class_name Player
extends CharacterBody3D

signal crouch_changed(is_crouching: bool)
signal dash_cooldown_changed(ratio: float)
signal dash_started

@export_group("Movement")
@export var walk_speed: float = 6.0
@export var crouch_speed: float = 3.0
@export var jump_velocity: float = 4.5
@export var ground_accel: float = 35.0
@export var ground_friction: float = 30.0
@export var air_accel: float = 8.0
@export var air_friction: float = 2.0
const BASE_SENSITIVITY: float = 0.002   # x the Options slider
@export var mouse_sensitivity: float = 0.002

@export_group("Dash")
@export var dash_speed: float = 22.0
@export var dash_duration: float = 0.18
@export var dash_cooldown: float = 1.2
@export var dash_carryover: float = 0.4
@export var dash_fov: float = 85.0
@export var base_fov: float = 75.0

@export_group("Crouch")
@export var standing_height: float = 1.8
@export var crouched_height: float = 1.0
@export var standing_head_y: float = 1.6
@export var crouched_head_y: float = 0.85
@export var standing_shape_y: float = 0.9
@export var crouched_shape_y: float = 0.5
@export var crouch_lerp_speed: float = 14.0

@export_group("Camera Feel")
@export var roll_max_deg: float = 2.5
@export var roll_lerp_speed: float = 10.0
@export var bob_frequency: float = 12.0
@export var bob_amplitude: float = 0.04

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var ceiling_check: RayCast3D = $CeilingCheck

var gravity: float = 9.8

# Mouse pitch & weapon recoil pitch kept separate
var mouse_pitch: float = 0.0
var recoil_pitch: float = 0.0

# State
var is_crouching: bool = false
var dash_timer: float = 0.0
var dash_cooldown_timer: float = 0.0
var dash_dir: Vector3 = Vector3.ZERO
var dash_ready: bool = true
var dash_cooldown_ratio: float = 1.0
var dash_cooldown_eff: float = 1.2
var air_dash_used: bool = false
var air_jump_available: bool = false
var stats: RunStats
var bob_timer: float = 0.0
var spawn_position: Vector3 = Vector3.ZERO
var capsule_shape: CapsuleShape3D

func _ready() -> void:
	apply_settings()
	SaveManager.settings_changed.connect(apply_settings)
	add_to_group("player")
	# Camera is moved every rendered frame, so exclude it from physics interpolation
	# (avoids the 'Interpolated Camera3D triggered from outside physics process' warning).
	head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	stats = RunStats.new()
	stats.name = "RunStats"
	add_child(stats)
	var cleaver: Cleaver = Cleaver.new()
	cleaver.name = "Cleaver"
	add_child(cleaver)
	gravity = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8) as float
	spawn_position = global_position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Duplicate shape so runtime edits don't mutate shared resources
	capsule_shape = (collision_shape.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	collision_shape.shape = capsule_shape

	# Ceiling check setup
	ceiling_check.position = Vector3(0, crouched_height, 0)
	ceiling_check.target_position = Vector3(0, standing_height - crouched_height + 0.05, 0)
	ceiling_check.collision_mask = 1
	ceiling_check.hit_from_inside = true

func _unhandled_input(event: InputEvent) -> void:
	# TEMP debug keys (debug builds only): K = take 20 dmg, L = +10 XP, G = +200 banked essence, 1/2/3 = swap weapon
	if OS.is_debug_build() and event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_K:
				take_damage(20.0)
			elif key.keycode == KEY_1:
				get_tree().call_group("pistol", "equip_weapon", "street_compact")
			elif key.keycode == KEY_2:
				get_tree().call_group("pistol", "equip_weapon", "deagle50")
			elif key.keycode == KEY_3:
				get_tree().call_group("pistol", "equip_weapon", "tactical_suppressed")
			elif key.keycode == KEY_G:
				SaveManager.add_essence(200)
			elif key.keycode == KEY_L:
				stats.add_xp(10.0)

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		rotate_y(-motion.screen_relative.x * mouse_sensitivity)
		mouse_pitch -= motion.screen_relative.y * mouse_sensitivity
		mouse_pitch = clampf(mouse_pitch, deg_to_rad(-89.0), deg_to_rad(89.0))

func _physics_process(delta: float) -> void:
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	update_crouch(delta)
	update_dash(delta, input_vec)

	if dash_timer <= 0.0:
		if not is_on_floor():
			velocity.y -= gravity * delta

		# Jumping while crouched is allowed
		if is_on_floor():
			air_jump_available = SaveManager.has_ability("double_jump")
			air_dash_used = false
		if Input.is_action_just_pressed("jump"):
			if is_on_floor():
				velocity.y = jump_velocity
			elif air_jump_available:
				air_jump_available = false   # Double Jump: one extra jump per airtime
				velocity.y = jump_velocity

		var target_speed: float = (crouch_speed if is_crouching else walk_speed) * stats.move_speed_mult

		var yaw_basis: Basis = global_transform.basis
		var fwd: Vector3 = -yaw_basis.z
		var right: Vector3 = yaw_basis.x
		fwd.y = 0.0
		right.y = 0.0
		fwd = fwd.normalized()
		right = right.normalized()

		var move_dir: Vector3 = Vector3.ZERO
		if input_vec.length_squared() > 0.01:
			move_dir = (right * input_vec.x - fwd * input_vec.y).normalized()

		var target_vel: Vector3 = move_dir * target_speed
		var accel: float = ground_accel if is_on_floor() else air_accel
		var fric: float = ground_friction if is_on_floor() else air_friction

		if move_dir.length_squared() > 0.01:
			velocity.x = lerp(velocity.x, target_vel.x, 1.0 - exp(-accel * delta))
			velocity.z = lerp(velocity.z, target_vel.z, 1.0 - exp(-accel * delta))
		else:
			velocity.x = lerp(velocity.x, 0.0, 1.0 - exp(-fric * delta))
			velocity.z = lerp(velocity.z, 0.0, 1.0 - exp(-fric * delta))

	floor_snap_length = 0.2
	max_slides = 6
	floor_max_angle = deg_to_rad(45.0)
	move_and_slide()

	if global_position.y < -20.0:
		global_position = spawn_position
		velocity = Vector3.ZERO

func _process(delta: float) -> void:
	var input_vec: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	update_camera(delta, input_vec)

func update_crouch(delta: float) -> void:
	var wants_crouch: bool = Input.is_action_pressed("crouch")

	if not wants_crouch and is_crouching:
		ceiling_check.global_position = global_position + Vector3(0, crouched_height, 0)
		ceiling_check.force_raycast_update()
		if ceiling_check.is_colliding():
			wants_crouch = true

	if wants_crouch != is_crouching:
		is_crouching = wants_crouch
		crouch_changed.emit(is_crouching)

	var target_h: float = crouched_height if is_crouching else standing_height
	var target_sy: float = crouched_shape_y if is_crouching else standing_shape_y
	var target_hy: float = crouched_head_y if is_crouching else standing_head_y

	var lerp_weight: float = 1.0 - exp(-crouch_lerp_speed * delta)
	capsule_shape.height = lerp(capsule_shape.height, target_h, lerp_weight)
	collision_shape.position.y = lerp(collision_shape.position.y, target_sy, lerp_weight)
	head.position.y = lerp(head.position.y, target_hy, lerp_weight)

# Dash needs the Ground Dash unlock. Airborne dashes also need Air Dash (one per airtime).
func can_dash() -> bool:
	if not SaveManager.has_ability("dash"):
		return false
	if is_on_floor():
		return true
	return SaveManager.has_ability("air_dash") and not air_dash_used

func update_dash(delta: float, input_vec: Vector2) -> void:
	if dash_cooldown_timer > 0.0:
		dash_cooldown_timer = maxf(0.0, dash_cooldown_timer - delta)
		dash_cooldown_ratio = 1.0 - (dash_cooldown_timer / dash_cooldown_eff)
		dash_ready = (dash_cooldown_timer <= 0.0)
		dash_cooldown_changed.emit(dash_cooldown_ratio)

	if dash_timer > 0.0:
		dash_timer -= delta
		velocity.x = dash_dir.x * dash_speed
		velocity.z = dash_dir.z * dash_speed
		velocity.y = 0.0
		if dash_timer <= 0.0:
			velocity.x = dash_dir.x * dash_speed * dash_carryover
			velocity.z = dash_dir.z * dash_speed * dash_carryover

	elif dash_ready and Input.is_action_just_pressed("dash") and can_dash():
		if not is_on_floor():
			air_dash_used = true
		dash_timer = dash_duration
		dash_cooldown_eff = dash_cooldown * stats.dash_cooldown_mult
		dash_cooldown_timer = dash_cooldown_eff
		dash_started.emit()
		dash_ready = false
		dash_cooldown_ratio = 0.0
		dash_cooldown_changed.emit(dash_cooldown_ratio)

		var yaw_basis: Basis = global_transform.basis
		var fwd: Vector3 = -yaw_basis.z
		var right: Vector3 = yaw_basis.x
		fwd.y = 0.0
		right.y = 0.0
		fwd = fwd.normalized()
		right = right.normalized()

		if input_vec.length_squared() > 0.01:
			dash_dir = (right * input_vec.x - fwd * input_vec.y).normalized()
		else:
			dash_dir = fwd

func update_camera(delta: float, input_vec: Vector2) -> void:
	var target_fov: float = dash_fov if dash_timer > 0.0 else base_fov
	camera.fov = lerp(camera.fov, target_fov, 1.0 - exp(-12.0 * delta))

	recoil_pitch = lerp(recoil_pitch, 0.0, 1.0 - exp(-15.0 * delta))
	head.rotation.x = mouse_pitch + recoil_pitch

	var target_roll: float = -input_vec.x * deg_to_rad(roll_max_deg)
	head.rotation.z = lerp(head.rotation.z, target_roll, 1.0 - exp(-roll_lerp_speed * delta))

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.5:
		var freq_mult: float = 0.7 if is_crouching else 1.0
		var amp_mult: float = 0.5 if is_crouching else 1.0
		bob_timer += delta * bob_frequency * freq_mult
		var bob_y: float = sin(bob_timer) * bob_amplitude * amp_mult
		var bob_x: float = cos(bob_timer * 0.5) * bob_amplitude * 0.5 * amp_mult
		camera.position.y = lerp(camera.position.y, bob_y, 1.0 - exp(-15.0 * delta))
		camera.position.x = lerp(camera.position.x, bob_x, 1.0 - exp(-15.0 * delta))
	else:
		bob_timer = 0.0
		camera.position.y = lerp(camera.position.y, 0.0, 1.0 - exp(-15.0 * delta))
		camera.position.x = lerp(camera.position.x, 0.0, 1.0 - exp(-15.0 * delta))


# Options -> gameplay: sensitivity multiplier and FOV (dash widens the FOV by 10 on top).
func apply_settings() -> void:
	mouse_sensitivity = BASE_SENSITIVITY * float(SaveManager.get_setting("mouse_sens"))
	base_fov = float(SaveManager.get_setting("fov"))
	dash_fov = base_fov + 10.0

# Instant camera roll kick (degrees); update_camera eases it back out. Used by the cleaver swing.
func punch_roll(deg: float) -> void:
	head.rotation.z += deg_to_rad(deg)

# Chest-height point of the CURRENT capsule (shrinks while crouched). Enemies aim here, so
# ducking no longer slides shots over your head.
func get_center_mass() -> Vector3:
	return global_position + Vector3(0.0, capsule_shape.height * 0.6, 0.0)

# Called by enemies and projectiles. RunStats handles i-frames, armor and death.
func take_damage(amount: float) -> void:
	stats.take_damage(amount)

func apply_recoil(pitch_amount_rad: float, yaw_amount_rad: float) -> void:
	recoil_pitch += pitch_amount_rad
	rotate_y(yaw_amount_rad)
