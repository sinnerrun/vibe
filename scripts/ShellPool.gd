class_name ShellPool
extends Node3D
# Pooled brass casings: at most MAX_SHELLS exist, ever. Each is a tiny cylinder with its own
# tiny simulation: ballistic flight, up to two bounces off the world (ray along its motion),
# then it lies flat for REST_TIME and shrinks away. When the pool is full the oldest casing
# is recycled. Audio is a safe stub until the .wav files are added.

const MAX_SHELLS: int = 24
const REST_TIME: float = 3.5
const SHRINK_TIME: float = 0.35
const GRAVITY: float = 9.8
const RADIUS: float = 0.0075
const SFX_PATH: String = "res://assets/audio/weapons/shell_concrete_%02d.wav"

enum State { FREE, FLYING, RESTING }

var _nodes: Array[MeshInstance3D] = []
var _state: Array[int] = []
var _vel: Array[Vector3] = []
var _spin: Array[Vector3] = []
var _bounces: Array[int] = []
var _rest_t: Array[float] = []
var _age: Array[float] = []

func _ready() -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = RADIUS
	mesh.bottom_radius = RADIUS
	mesh.height = 0.026
	mesh.radial_segments = 8
	mesh.rings = 1
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.62, 0.22)
	mat.metallic = 0.85
	mat.roughness = 0.35
	mat.emission_enabled = true
	mat.emission = Color(0.4, 0.26, 0.06)          # faint, so brass still reads in the dark
	mat.emission_energy_multiplier = 0.5
	for i in MAX_SHELLS:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_nodes.append(mi)
		_state.append(State.FREE)
		_vel.append(Vector3.ZERO)
		_spin.append(Vector3.ZERO)
		_bounces.append(0)
		_rest_t.append(0.0)
		_age.append(0.0)

func active_count() -> int:
	var n: int = 0
	for s: int in _state:
		if s != State.FREE:
			n += 1
	return n

# Spawn a casing at `from` flying with `velocity` (world space).
func eject(from: Vector3, velocity: Vector3) -> void:
	var slot: int = -1
	var oldest: float = -1.0
	for i in MAX_SHELLS:
		if _state[i] == State.FREE:
			slot = i
			break
		if _age[i] > oldest:
			oldest = _age[i]
			slot = i
	var node: MeshInstance3D = _nodes[slot]
	node.visible = true
	node.scale = Vector3.ONE
	node.global_position = from
	node.global_basis = Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU))
	_state[slot] = State.FLYING
	_vel[slot] = velocity
	_spin[slot] = Vector3(randf_range(-30.0, 30.0), randf_range(-30.0, 30.0), randf_range(-30.0, 30.0))
	_bounces[slot] = 2
	_rest_t[slot] = 0.0
	_age[slot] = 0.0

func _physics_process(delta: float) -> void:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for i in MAX_SHELLS:
		var st: int = _state[i]
		if st == State.FREE:
			continue
		_age[i] += delta
		var node: MeshInstance3D = _nodes[i]
		if st == State.FLYING:
			step_flying(i, node, space, delta)
		else:
			step_resting(i, node, delta)

func step_flying(i: int, node: MeshInstance3D, space: PhysicsDirectSpaceState3D, delta: float) -> void:
	var v: Vector3 = _vel[i]
	v.y -= GRAVITY * delta
	var from: Vector3 = node.global_position
	var to: Vector3 = from + v * delta
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to + Vector3(0.0, -RADIUS, 0.0), 1)
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		_vel[i] = v
		node.global_position = to
		node.rotate(_spin[i].normalized(), _spin[i].length() * delta)
		return
	var n: Vector3 = hit["normal"] as Vector3
	var p: Vector3 = hit["position"] as Vector3
	node.global_position = p + n * RADIUS
	play_shell_drop_sfx(p)
	_bounces[i] -= 1
	var bounced: Vector3 = v.bounce(n) * 0.36
	bounced.x *= 0.7
	bounced.z *= 0.7
	_spin[i] *= 0.5
	if _bounces[i] < 0 or bounced.length() < 0.9:
		lay_flat(i, node)
	else:
		_vel[i] = bounced

# Rest on its side at a random heading.
func lay_flat(i: int, node: MeshInstance3D) -> void:
	_state[i] = State.RESTING
	_vel[i] = Vector3.ZERO
	_rest_t[i] = REST_TIME
	var yaw: float = randf() * TAU
	node.global_basis = Basis(Vector3.UP, yaw) * Basis(Vector3(0.0, 0.0, 1.0), PI * 0.5)

func step_resting(i: int, node: MeshInstance3D, delta: float) -> void:
	_rest_t[i] -= delta
	if _rest_t[i] <= SHRINK_TIME:
		node.scale = Vector3.ONE * maxf(0.0, _rest_t[i] / SHRINK_TIME)
	if _rest_t[i] <= 0.0:
		_state[i] = State.FREE
		node.visible = false

# Audio hook: plays res://assets/audio/weapons/shell_concrete_01..04.wav once the user adds
# them. Until then it does nothing (no errors, no silence warnings).
func play_shell_drop_sfx(pos: Vector3) -> void:
	var path: String = SFX_PATH % (randi() % 4 + 1)
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return
	var player: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	player.stream = stream
	player.volume_db = -8.0
	player.max_distance = 20.0
	add_child(player)
	player.global_position = pos
	player.finished.connect(player.queue_free)
	player.play()
