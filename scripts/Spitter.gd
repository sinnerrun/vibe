class_name Spitter
extends EnemyBase
# Hunched ranged marksman. Holds 12-18 m with a clear line, winds up for 1.2 s (aim tracks
# the player until 1.0 s, then LOCKS = dodge window), fires a slow slag round, cools down
# 2.2 s. A headshot during windup cancels the shot (1.5 s cooldown).

enum State { REPOSITION, WINDUP }

const MIN_RANGE: float = 10.0     # closer than this: backpedal
const MAX_RANGE: float = 18.0     # farther than this (or no line): approach
const MAX_FIRE_RANGE: float = 19.0
const LOCK_TIME: float = 1.0
const FIRE_TIME: float = 1.2
const POST_SHOT_COOLDOWN: float = 2.2
const INTERRUPT_COOLDOWN: float = 1.5
const AMBER: Color = Color(1.0, 0.55, 0.1)    # #FF8C1A telegraph
const SLAG: Color = Color(0.85, 0.22, 0.12)   # #D9381E locked

var _state: State = State.REPOSITION
var _windup_t: float = 0.0
var _locked: bool = false
var _aim_point: Vector3 = Vector3.ZERO
var _cooldown: float = 1.0
var _los: bool = false
var _los_timer: float = 0.0
var _strafe_dir: float = 1.0
var _strafe_timer: float = 1.5
var _corner_timer: float = 0.6
var _corner_pos: Vector3 = Vector3.ZERO
var _cornered: bool = false
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _flare: MeshInstance3D

func configure() -> void:
	max_hp = 60.0
	move_speed = 3.6
	attack_cooldown = 0.0
	orb_min = 2
	orb_max = 2
	body_color = Color(0.29, 0.18, 0.145)          # rusted iron #4A2E25
	head_color = Color(0.36, 0.25, 0.2)
	core_color = AMBER
	body_radius = 0.33
	stand_height = 1.8
	head_zone = 0.5
	add_to_group("spitter")

func build_extra_visuals() -> void:
	# Long charcoal coat hanging off the shoulders + a raised collar
	var coat: StandardMaterial3D = make_mat(Color(0.11, 0.118, 0.129), 0.8)
	add_box(Vector3(0.8, 0.95, 0.6), Vector3(0.0, 0.62, 0.0), coat)
	add_box(Vector3(0.62, 0.22, 0.5), Vector3(0.0, stand_height - 0.42, 0.0), coat)

func _ready() -> void:
	super._ready()
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.albedo_color = AMBER
	_beam_mat.emission_enabled = true
	_beam_mat.emission = AMBER
	_beam_mat.emission_energy_multiplier = 3.0
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.03, 0.03, 1.0)
	bm.material = _beam_mat
	_beam = MeshInstance3D.new()
	_beam.mesh = bm
	_beam.top_level = true
	_beam.visible = false
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)

	var fm: StandardMaterial3D = StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = AMBER
	fm.emission_enabled = true
	fm.emission = AMBER
	fm.emission_energy_multiplier = 4.0
	var sm: SphereMesh = SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.material = fm
	_flare = MeshInstance3D.new()
	_flare.mesh = sm
	_flare.top_level = true
	_flare.visible = false
	_flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flare)
	_corner_pos = global_position
	_strafe_dir = 1.0 if randf() < 0.5 else -1.0

func get_muzzle() -> Vector3:
	return global_position + Vector3(0.0, cur_height - 0.25, 0.0) + (-global_transform.basis.z) * 0.3

func think(delta: float) -> Vector3:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _state == State.WINDUP:
		update_windup(delta)
		return Vector3.ZERO

	var to_p: Vector3 = player.global_position - global_position
	to_p.y = 0.0
	var dist: float = to_p.length()
	var dir: Vector3 = to_p / dist if dist > 0.01 else Vector3.ZERO

	_los_timer -= delta
	if _los_timer <= 0.0:
		_los_timer = 0.2
		_los = has_los_to_player()
	update_cornered(delta, dist < MIN_RANGE)

	if _cooldown <= 0.0 and _los and dist <= MAX_FIRE_RANGE and (dist >= MIN_RANGE or _cornered):
		start_windup()
		return Vector3.ZERO

	if dist < MIN_RANGE:
		return -dir * move_speed                      # backpedal
	if dist > MAX_RANGE or not _los:
		return nav_dir * move_speed                   # close in / find a sightline
	_strafe_timer -= delta                            # in the band: slow strafe
	if _strafe_timer <= 0.0:
		_strafe_timer = randf_range(1.5, 2.5)
		_strafe_dir = -_strafe_dir
	return Vector3(-dir.z, 0.0, dir.x) * _strafe_dir * move_speed * 0.4

# Retreating into a wall for 0.6 s counts as cornered: then it may shoot at close range.
func update_cornered(delta: float, retreating: bool) -> void:
	_corner_timer -= delta
	if _corner_timer <= 0.0:
		_corner_timer = 0.6
		_cornered = retreating and global_position.distance_to(_corner_pos) < 0.25
		_corner_pos = global_position

func start_windup() -> void:
	_state = State.WINDUP
	_windup_t = 0.0
	_locked = false
	_aim_point = player.get_center_mass()
	_beam_mat.albedo_color = AMBER
	_beam_mat.emission = AMBER
	_beam.visible = true
	_flare.visible = true

func update_windup(delta: float) -> void:
	_windup_t += delta
	if _windup_t < LOCK_TIME:
		_aim_point = player.get_center_mass()   # tracking
	elif not _locked:
		_locked = true                                                  # aim frozen: dodge now
		_beam_mat.albedo_color = SLAG
		_beam_mat.emission = SLAG
	var muzzle: Vector3 = get_muzzle()
	update_beam(muzzle, _aim_point)
	var k: float = clampf(_windup_t / FIRE_TIME, 0.0, 1.0)
	_flare.global_position = muzzle
	_flare.scale = Vector3.ONE * lerpf(0.08, 0.45, k)
	_core_mat.emission_energy_multiplier = 2.5 + 6.0 * k
	if _windup_t >= FIRE_TIME:
		fire()
		end_windup(POST_SHOT_COOLDOWN)

func update_beam(from: Vector3, to: Vector3) -> void:
	var diff: Vector3 = to - from
	var length: float = diff.length()
	if length < 0.1:
		return
	var up: Vector3 = Vector3.UP if absf(diff.normalized().y) < 0.99 else Vector3.RIGHT
	_beam.look_at_from_position((from + to) * 0.5, to, up)
	_beam.scale = Vector3(1.0, 1.0, length)

func fire() -> void:
	var muzzle: Vector3 = get_muzzle()
	var proj: SpitterProjectile = SpitterProjectile.new()
	proj.direction = (_aim_point - muzzle).normalized()
	proj.position = muzzle
	get_parent().add_child(proj)

func end_windup(cooldown: float) -> void:
	_state = State.REPOSITION
	_cooldown = cooldown
	_beam.visible = false
	_flare.visible = false
	_core_mat.emission_energy_multiplier = 2.5

# Cleaver: any hit that leaves it alive during the windup cancels the shot (1.5 s recovery).
func interrupt_windup() -> void:
	if _state == State.WINDUP:
		end_windup(INTERRUPT_COOLDOWN)

# A headshot that doesn't kill interrupts the windup.
func take_damage(amount: float, is_headshot: bool) -> bool:
	var killed: bool = super.take_damage(amount, is_headshot)
	if not killed and is_headshot and _state == State.WINDUP:
		end_windup(INTERRUPT_COOLDOWN)
	return killed

func die() -> void:
	_beam.visible = false
	_flare.visible = false
	super.die()
