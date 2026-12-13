class_name Cleaver
extends Node
# Kinetic Cleaver: the utility slot (Q). Child of Player (added in Player._ready).
# Press -> cooldown starts, inspect snaps shut, blade swings across the view; when the blade
# crosses the centre line the cone is resolved: damage, knockback, Spitter interrupt, soul pull.
# All numbers live in Melee.DATA. Needs the ability unlocked AND equipped as the utility.

signal cooldown_changed(ratio: float)   # 0..1, 1 = ready (same convention as dash)
signal swung

const UTILITY_ID: String = "cleaver"
const SWING_IN: float = 0.07
const SWING_ACROSS: float = 0.13
const SWING_OUT: float = 0.14
const ARC_SEGMENTS: int = 20

# Blade pose keyframes in camera space: position, then rotation in degrees (pitch, yaw, roll).
const POSE_HIDDEN_POS: Vector3 = Vector3(0.42, -0.42, -0.20)
const POSE_HIDDEN_ROT: Vector3 = Vector3(0.0, -60.0, -35.0)
const POSE_START_POS: Vector3 = Vector3(0.28, -0.10, -0.30)
const POSE_START_ROT: Vector3 = Vector3(-8.0, -55.0, -22.0)
const POSE_END_POS: Vector3 = Vector3(-0.14, -0.16, -0.34)
const POSE_END_ROT: Vector3 = Vector3(4.0, 58.0, 14.0)
const POSE_AWAY_POS: Vector3 = Vector3(-0.30, -0.40, -0.22)
const POSE_AWAY_ROT: Vector3 = Vector3(10.0, 75.0, 25.0)

var player: Player
var stats: RunStats
var cooldown_left: float = 0.0
var cooldown_total: float = 1.0

var _roll_sign: float = 1.0
var _last_ratio: float = 1.0
var _blade_root: Node3D
var _blade_tween: Tween
var _gun_tween: Tween
var _fx_tween: Tween
var _holding: bool = false

func _ready() -> void:
	add_to_group("cleaver")
	player = get_parent() as Player
	if player != null:
		stats = player.stats
		build_blade()

func is_unlocked() -> bool:
	return SaveManager.equipped_utility == UTILITY_ID and SaveManager.has_ability(UTILITY_ID)

func can_swing() -> bool:
	if not is_unlocked() or cooldown_left > 0.0 or player == null or stats == null:
		return false
	return not stats.is_dead

func cooldown_ratio() -> float:
	if cooldown_left <= 0.0 or cooldown_total <= 0.0:
		return 1.0
	return 1.0 - cooldown_left / cooldown_total

func _process(delta: float) -> void:
	if cooldown_left > 0.0:
		cooldown_left = maxf(0.0, cooldown_left - delta)
		var ratio: float = cooldown_ratio()
		if absf(ratio - _last_ratio) >= 0.01 or ratio >= 1.0:
			_last_ratio = ratio
			cooldown_changed.emit(ratio)
	# Only swing when the mouse is captured, like firing (the click/keys that close a menu can't swing)
	if Input.is_action_just_pressed("use_utility") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		try_swing()

func get_pistol() -> Pistol:
	return get_tree().get_first_node_in_group("pistol") as Pistol

# Starts a swing. Returns false when locked, on cooldown or dead.
func try_swing() -> bool:
	if not can_swing():
		return false
	cooldown_total = Melee.value(UTILITY_ID, "cooldown") * stats.utility_cooldown_mult
	cooldown_left = cooldown_total
	_last_ratio = 0.0
	cooldown_changed.emit(0.0)

	var pistol: Pistol = get_pistol()
	if pistol != null:
		if pistol.is_inspecting():
			pistol.cancel_inspect(true)     # 0.10 s snap, no input lockout
		pistol.lock_fire(Melee.value(UTILITY_ID, "fire_lock"))
	player.punch_roll(Melee.value(UTILITY_ID, "roll_deg") * _roll_sign)
	_roll_sign = -_roll_sign
	play_swing(pistol)
	swung.emit()
	return true

# ---------- the cleave itself ----------

# Resolves the cone right now. Returns how many enemies were hit. Called mid-swing by the
# blade tween; also callable directly (tests).
func perform_cleave() -> int:
	var chest_h: float = Melee.value(UTILITY_ID, "chest_height")
	var reach: float = Melee.value(UTILITY_ID, "range") * stats.utility_range_mult
	var half_arc: float = Melee.value(UTILITY_ID, "arc_deg") * 0.5
	var origin: Vector3 = player.global_position + Vector3(0.0, chest_h, 0.0)
	var fwd: Vector3 = get_flat_forward()
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var dmg: float = Melee.value(UTILITY_ID, "damage") * stats.damage_mult
	var kb: float = Melee.value(UTILITY_ID, "knockback")

	var targets: Array[Node3D] = []
	for n: Node in get_tree().get_nodes_in_group("enemy"):
		var e: Node3D = n as Node3D
		if e == null or not is_instance_valid(e) or bool(e.get("is_dead")):
			continue
		var radius: float = 0.4
		var rv: Variant = e.get("body_radius")
		if rv != null:
			radius = float(rv)
		var height: float = 1.8
		var hv: Variant = e.get("stand_height")
		if hv != null:
			height = float(hv)
		var feet: float = e.global_position.y

		# Chest-height band must overlap the body (stops hitting things on ledges above/below)
		if origin.y < feet - 0.6 or origin.y > feet + height + 0.4:
			continue
		var flat: Vector3 = e.global_position - player.global_position
		flat.y = 0.0
		var dist: float = flat.length()
		if dist > reach + radius:
			continue
		var ang: float = 0.0
		if dist > 0.05:
			ang = rad_to_deg(fwd.angle_to(flat / dist))
		var pad: float = rad_to_deg(atan2(radius, maxf(dist, 0.05)))
		if ang > half_arc + pad:
			continue
		# Solid concrete blocks the swing (layer 1 = world)
		var aim_y: float = clampf(origin.y, feet + 0.2, feet + height - 0.2)
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			origin, Vector3(e.global_position.x, aim_y, e.global_position.z), 1)
		if not space.intersect_ray(query).is_empty():
			continue
		targets.append(e)

	var hits: int = 0
	for e: Node3D in targets:
		var away: Vector3 = e.global_position - player.global_position
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.0001 else fwd
		var killed: bool = bool(e.call("take_damage", dmg, false))
		hits += 1
		if not killed and e is EnemyBase:
			var eb: EnemyBase = e as EnemyBase
			eb.interrupt_windup()
			eb.apply_knockback(away * kb)
	pull_orbs(fwd)
	return hits

func get_flat_forward() -> Vector3:
	var fwd: Vector3 = -player.camera.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = -player.global_transform.basis.z
		fwd.y = 0.0
	return fwd.normalized()

# Soul Pull: orbs in the forward hemisphere lock onto the player (also orbs the cleave just dropped).
func pull_orbs(fwd: Vector3) -> int:
	var radius: float = Melee.value(UTILITY_ID, "pull_radius") * stats.utility_range_mult
	var speed: float = Melee.value(UTILITY_ID, "pull_speed")
	var pulled: int = 0
	for n: Node in get_tree().get_nodes_in_group("orb"):
		var orb: SoulOrb = n as SoulOrb
		if orb == null:
			continue
		var d: Vector3 = orb.global_position - player.global_position
		if d.length() > radius:
			continue
		var flat: Vector3 = Vector3(d.x, 0.0, d.z)
		if flat.dot(fwd) <= 0.0:
			continue
		orb.pull_to_player(speed)
		pulled += 1
	return pulled

# ---------- visuals ----------

func play_swing(pistol: Pistol) -> void:
	_holding = false
	kill_tween(_blade_tween)
	kill_tween(_gun_tween)
	_blade_root.position = POSE_HIDDEN_POS
	_blade_root.rotation_degrees = POSE_HIDDEN_ROT
	_blade_root.visible = true

	_blade_tween = create_tween()
	_blade_tween.set_parallel(true)
	_blade_tween.tween_property(_blade_root, "position", POSE_START_POS, SWING_IN).set_ease(Tween.EASE_OUT)
	_blade_tween.tween_property(_blade_root, "rotation_degrees", POSE_START_ROT, SWING_IN).set_ease(Tween.EASE_OUT)
	_blade_tween.chain().tween_callback(on_blade_crossing)
	_blade_tween.chain().tween_property(_blade_root, "position", POSE_END_POS, SWING_ACROSS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_blade_tween.parallel().tween_property(_blade_root, "rotation_degrees", POSE_END_ROT, SWING_ACROSS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_blade_tween.chain().tween_property(_blade_root, "position", POSE_AWAY_POS, SWING_OUT).set_ease(Tween.EASE_IN)
	_blade_tween.parallel().tween_property(_blade_root, "rotation_degrees", POSE_AWAY_ROT, SWING_OUT).set_ease(Tween.EASE_IN)
	_blade_tween.chain().tween_callback(_blade_root.hide)

	# The pistol dips out of the way and comes back
	if pistol != null:
		_gun_tween = create_tween()
		_gun_tween.set_parallel(true)
		_gun_tween.tween_property(pistol, "melee_offset", Vector3(0.04, -0.11, 0.06), SWING_IN)
		_gun_tween.tween_property(pistol, "melee_rot", Vector3(-0.45, 0.0, 0.35), SWING_IN)
		_gun_tween.chain().tween_interval(SWING_ACROSS)
		_gun_tween.chain().tween_property(pistol, "melee_offset", Vector3.ZERO, 0.22).set_ease(Tween.EASE_OUT)
		_gun_tween.parallel().tween_property(pistol, "melee_rot", Vector3.ZERO, 0.22).set_ease(Tween.EASE_OUT)

func kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()

# Blade crosses the centre line: resolve the cone, flash the arc, hold the swing for a beat.
func on_blade_crossing() -> void:
	if player == null or stats == null:
		return
	var hits: int = perform_cleave()
	spawn_arc()
	if hits > 0:
		hold(Melee.value(UTILITY_ID, "hit_stop"))

# Hit-stop: pauses only the swing visuals (blade, gun dip, arc) for <= 0.04 s. The game clock
# and Engine.time_scale are never touched.
func hold(seconds: float) -> void:
	if _holding or seconds <= 0.0:
		return
	_holding = true
	for tw: Tween in [_blade_tween, _gun_tween, _fx_tween]:
		if tw != null and tw.is_valid():
			tw.pause()
	get_tree().create_timer(minf(seconds, 0.04)).timeout.connect(end_hold)

func end_hold() -> void:
	_holding = false
	for tw: Tween in [_blade_tween, _gun_tween, _fx_tween]:
		if tw != null and tw.is_valid():
			tw.play()

func spawn_arc() -> void:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return
	var reach: float = Melee.value(UTILITY_ID, "range") * stats.utility_range_mult
	var arc_deg: float = Melee.value(UTILITY_ID, "arc_deg")
	var fwd: Vector3 = get_flat_forward()

	var pivot: Node3D = Node3D.new()
	scene.add_child(pivot)
	pivot.global_position = player.global_position + Vector3(0.0, Melee.value(UTILITY_ID, "chest_height") - 0.1, 0.0)
	pivot.look_at(pivot.global_position + fwd, Vector3.UP)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = build_arc_mesh(reach, arc_deg)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation_degrees = Vector3(0.0, -28.0, 0.0)
	pivot.add_child(mi)

	_fx_tween = pivot.create_tween()
	_fx_tween.set_parallel(true)
	_fx_tween.tween_property(mi, "rotation_degrees:y", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_fx_tween.tween_property(mat, "albedo_color:a", 0.0, 0.20).set_ease(Tween.EASE_IN)
	_fx_tween.chain().tween_callback(pivot.queue_free)

# Flat annular sector in the XZ plane, forward = -Z. Leading (left) edge amber, trailing
# (right) edge fades to steel grey. Vertex colours carry the gradient.
func build_arc_mesh(radius: float, arc_deg: float) -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()
	var inner: float = radius * 0.45
	var amber: Color = Color(0.91, 0.61, 0.24, 0.9)
	var steel: Color = Color(0.72, 0.75, 0.78, 0.0)
	for i in ARC_SEGMENTS + 1:
		var t: float = float(i) / float(ARC_SEGMENTS)
		var a: float = deg_to_rad(lerpf(-arc_deg * 0.5, arc_deg * 0.5, t))
		var dir: Vector3 = Vector3(sin(a), 0.0, -cos(a))
		var c: Color = amber.lerp(steel, t)
		verts.append(dir * inner)
		cols.append(Color(c.r, c.g, c.b, c.a * 0.25))
		verts.append(dir * radius)
		cols.append(c)
	for i in ARC_SEGMENTS:
		var b: int = i * 2
		idx.append_array(PackedInt32Array([b, b + 1, b + 3, b, b + 3, b + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# Procedural cleaver viewmodel: handle at the origin, blade runs along -Z, edge on the -X side
# (so a right-to-left sweep leads with the edge). Hidden except during a swing.
func build_blade() -> void:
	_blade_root = Node3D.new()
	_blade_root.name = "CleaverBlade"
	_blade_root.visible = false
	player.camera.add_child(_blade_root)

	var steel: StandardMaterial3D = make_mat(Color(0.23, 0.24, 0.26), 0.85, 0.5)   # oil-stained steel
	var dark: StandardMaterial3D = make_mat(Color(0.11, 0.118, 0.129), 0.7, 0.4)    # charcoal
	var edge: StandardMaterial3D = make_mat(Color(0.72, 0.74, 0.76), 0.9, 0.25)     # worn bright edge
	var rust: StandardMaterial3D = make_mat(Color(0.29, 0.18, 0.145), 0.2, 0.85)    # rusted iron
	add_box(Vector3(0.03, 0.03, 0.15), Vector3(0.01, 0.0, 0.075), dark)             # handle
	add_box(Vector3(0.04, 0.036, 0.02), Vector3(0.01, 0.0, -0.005), steel)          # bolster
	add_box(Vector3(0.11, 0.008, 0.23), Vector3(-0.02, 0.0, -0.125), steel)         # blade slab
	add_box(Vector3(0.012, 0.016, 0.23), Vector3(0.035, 0.0, -0.125), dark)         # spine
	add_box(Vector3(0.008, 0.006, 0.23), Vector3(-0.075, 0.0, -0.125), edge)        # cutting edge
	add_box(Vector3(0.05, 0.0095, 0.07), Vector3(0.0, 0.0, -0.07), rust)            # rust patch

func make_mat(color: Color, metallic: float, rough: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	return m

func add_box(size: Vector3, pos: Vector3, mat: StandardMaterial3D) -> void:
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blade_root.add_child(mi)
