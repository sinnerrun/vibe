class_name Pistol
extends Node3D

signal ammo_changed(current: int, max: int)
signal reloading_changed(is_reloading: bool)
signal shot_fired()
signal crit_hit()
signal hit_confirmed(is_crit: bool)   # any damaging hit (body or crit): drives the red hit marker
signal combo_changed(combo: int)
signal overload_changed(armed: bool)
signal weapon_changed(weapon_name: String)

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

# Active weapon (see Weapons.gd)
var weapon_id: String = ""
var kick_mult: float = 1.0
var recoil_pitch_deg: float = 1.2
var recoil_yaw_deg: float = 0.3
var pierce_extra: int = 0
var pierce_falloff: float = 1.0
var flash_scale: float = 1.0
var hip_offset: Vector3 = Vector3(0.18, -0.13, -0.34)

# Viewmodel rig: WeaponRoot (hip offset, sway, bob) > InspectPivot > ActionPivot (recoil, reload) > model
var weapon_root: Node3D
var inspect_pivot: Node3D
var action_pivot: Node3D
var model_root: Node3D
var arms: PlayerArms
var eject_point: Node3D
var shell_pool: ShellPool
var muzzle_point: Node3D
var overload_glow: MeshInstance3D
var inspect_tween: Tween
var draw_tween: Tween
var wall_retract: float = 0.0
# Extra pose driven by Cleaver.gd while the blade swings (gun dips out of the way)
var melee_offset: Vector3 = Vector3.ZERO
var melee_rot: Vector3 = Vector3.ZERO

# Visual offsets & sway
var kickback_offset: Vector3 = Vector3.ZERO
var kickback_rot: Vector3 = Vector3.ZERO
var sway_offset: Vector2 = Vector2.ZERO
var bob_offset: Vector3 = Vector3.ZERO
var reload_pos: Vector3 = Vector3.ZERO
var reload_rot: Vector3 = Vector3.ZERO

# Child node refs created procedurally
var muzzle_flash_light: OmniLight3D
var muzzle_flash_mesh: MeshInstance3D
var _warned_models: Dictionary = {}
var reload_tween: Tween

# Player & Camera refs
var player_ref: Player
var camera_ref: Camera3D

func _ready() -> void:
	add_to_group("pistol")
	# The Viewmodel node carries an offset in Player.tscn (0.2, -0.22, -0.4). The rig owns the
	# placement now (WeaponRoot + hip_offset), so zero this node or the two offsets add up.
	position = Vector3.ZERO
	rotation = Vector3.ZERO
	scale = Vector3.ONE
	build_pivots()
	var id: String = SaveManager.equipped_weapon
	if not Weapons.DATA.has(id) or not SaveManager.has_weapon(id):
		id = "street_compact"
	equip_weapon(id)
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
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	shell_pool = ShellPool.new()
	shell_pool.name = "ShellPool"
	host.add_child(shell_pool)
	ammo_changed.emit(current_ammo, max_ammo)

func build_pivots() -> void:
	weapon_root = Node3D.new()
	weapon_root.name = "WeaponRoot"
	add_child(weapon_root)
	inspect_pivot = Node3D.new()
	inspect_pivot.name = "InspectPivot"
	weapon_root.add_child(inspect_pivot)
	action_pivot = Node3D.new()
	action_pivot.name = "ActionPivot"
	inspect_pivot.add_child(action_pivot)
	model_root = Node3D.new()
	model_root.name = "ModelRoot"
	action_pivot.add_child(model_root)
	arms = PlayerArms.new()
	arms.name = "PlayerArms"
	action_pivot.add_child(arms)

# Swaps the active weapon: stats, model, skin, muzzle FX. Full magazine on equip.
func equip_weapon(id: String) -> void:
	if not Weapons.DATA.has(id) or model_root == null:
		return
	cancel_inspect(false)
	if reload_tween != null and reload_tween.is_valid():
		reload_tween.kill()
	if is_reloading:
		is_reloading = false
		reloading_changed.emit(false)
	reload_pos = Vector3.ZERO
	reload_rot = Vector3.ZERO
	weapon_id = id
	var w: Dictionary = Weapons.DATA[id]
	max_ammo = int(w["max_ammo"])
	reload_time = float(w["reload"])
	fire_cooldown = float(w["cooldown"])
	body_damage = float(w["body"])
	headshot_damage = float(w["head"])
	fire_spread_add = tan(deg_to_rad(float(w["bloom_deg"])))
	move_spread_mult = float(w["move_spread"])
	air_spread_add = float(w["air_spread"])
	max_spread = float(w["max_spread"])
	recoil_pitch_deg = float(w["recoil_pitch"])
	recoil_yaw_deg = float(w["recoil_yaw"])
	kick_mult = float(w["kick_mult"])
	combo_timeout = float(w["combo_timeout"])
	pierce_extra = int(w["pierce"])
	pierce_falloff = float(w["pierce_falloff"])
	flash_scale = float(w["flash_scale"])
	hip_offset = w["hip_offset"] as Vector3

	build_model(id)
	apply_skin(SaveManager.equipped_skin)
	build_muzzle_fx()

	current_ammo = max_ammo
	current_spread = base_spread
	fire_timer = 0.0
	set_overcharged(false)
	if crit_combo > 0:
		crit_combo = 0
		combo_changed.emit(0)
	ammo_changed.emit(current_ammo, max_ammo)
	weapon_changed.emit(Weapons.weapon_name(id))
	play_draw()

func play_draw() -> void:
	if draw_tween != null and draw_tween.is_valid():
		draw_tween.kill()
	reload_pos = Vector3(0.0, -0.18, 0.06)
	draw_tween = create_tween()
	draw_tween.tween_property(self, "reload_pos", Vector3.ZERO, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# ---------- model loading ----------

# Loads the weapon .glb (falls back to a procedural stand-in if the file is missing),
# recentres it, checks scale/orientation and locates the MuzzlePoint.
func build_model(id: String) -> void:
	for c in model_root.get_children():
		model_root.remove_child(c)
		c.queue_free()
	muzzle_point = null
	sight_mat = null
	var w: Dictionary = Weapons.DATA[id]
	var path: String = Weapons.model_path(id)
	var model: Node3D = null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is PackedScene:
			model = (res as PackedScene).instantiate() as Node3D
	if model != null:
		model.name = "Model"
		model_root.add_child(model)
		fit_and_orient(model, float(w["length"]), id)
	else:
		if not _warned_models.has(id):
			_warned_models[id] = true
			push_warning("Weapon model not found: %s (using procedural stand-in)" % path)
		model = build_fallback_model(float(w["length"]))
	muzzle_point = find_muzzle(model)
	if muzzle_point == null:
		muzzle_point = make_front_muzzle(model)
	var bb: AABB = model_aabb(model)
	arms.fit(bb)
	# Ejection port: right side of the slide, a bit behind the middle
	eject_point = Node3D.new()
	eject_point.name = "EjectPoint"
	eject_point.position = Vector3(bb.position.x + bb.size.x * 0.5 + bb.size.x * 0.4, bb.position.y + bb.size.y * 0.88, bb.position.z + bb.size.z * 0.62)
	model_root.add_child(eject_point)

func model_aabb(model: Node3D) -> AABB:
	var inv: Transform3D = model_root.global_transform.affine_inverse()
	var result: AABB = AABB()
	var first: bool = true
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	for n: Node in meshes:
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null or is_effect_node(mi, model):
			continue
		var box: AABB = (inv * mi.global_transform) * mi.get_aabb()
		if first:
			result = box
			first = false
		else:
			result = result.merge(box)
	return result

# Muzzle flash / overload glow live under the MuzzlePoint; they must not count as gun geometry.
func is_effect_node(node: Node, model: Node) -> bool:
	var n: Node = node.get_parent()
	while n != null and n != model:
		if n.name == "MuzzlePoint":
			return true
		n = n.get_parent()
	return false

func find_muzzle(model: Node3D) -> Node3D:
	var exact: Node = model.find_child("MuzzlePoint", true, false)
	if exact is Node3D:
		return exact as Node3D
	for n: Node in model.find_children("*", "Node3D", true, false):
		# fuzzy match: only empty marker nodes (no mesh, no children), never a model root
		if String(n.name).to_lower().contains("muzzle") and n.get_child_count() == 0 and not (n is MeshInstance3D):
			return n as Node3D
	return null

# No MuzzlePoint in the file: put one at the front-top of the model's bounds.
func make_front_muzzle(model: Node3D) -> Node3D:
	var box: AABB = model_aabb(model)
	var mp: Node3D = Node3D.new()
	mp.name = "MuzzlePoint"
	model.add_child(mp)
	var c: Vector3 = box.get_center()
	mp.global_position = model_root.to_global(Vector3(c.x, c.y + box.size.y * 0.25, box.position.z))
	return mp

func fit_and_orient(model: Node3D, target_length: float, id: String) -> void:
	var box: AABB = model_aabb(model)
	if box.size.length() < 0.0001:
		return
	var longest: float = maxf(box.size.x, maxf(box.size.y, box.size.z))
	# Wrong export scale (cm / mm / huge): rescale to the spec length.
	if longest < target_length * 0.65 or longest > target_length * 1.5:
		push_warning("%s: model is %.3f m long, expected ~%.2f m - rescaling" % [id, longest, target_length])
		model.scale *= target_length / longest   # multiply: the file may carry its own root scale
		box = model_aabb(model)
	# The barrel must point -Z: if the muzzle sits behind the centre, spin the model round.
	var mp: Node3D = find_muzzle(model)
	if mp != null:
		var mp_local: Vector3 = model_root.global_transform.affine_inverse() * mp.global_position
		if mp_local.z > box.get_center().z + 0.001:
			# Expected: the shipped .glb pistols all face +Z, so this rotation is normal (no warning).
			model.rotate_y(PI)
			box = model_aabb(model)
	# Recentre so every weapon sits on hip_offset the same way, whatever its origin is.
	model.position -= box.get_center()

# Stand-in used only when the .glb is missing. Slot materials carry the real slot names.
func build_fallback_model(target_length: float) -> Node3D:
	var mats: Array[StandardMaterial3D] = Weapons.skin_materials("standard")
	var model: Node3D = Node3D.new()
	model.name = "Model"
	model.scale = Vector3.ONE * (target_length / 0.21)
	model_root.add_child(model)

	var slide: BoxMesh = BoxMesh.new()
	slide.size = Vector3(0.05, 0.06, 0.2)
	add_part(model, slide, Vector3(0.0, 0.0, 0.0), mats[0])
	var grip: BoxMesh = BoxMesh.new()
	grip.size = Vector3(0.04, 0.12, 0.05)
	add_part(model, grip, Vector3(0.0, -0.07, 0.04), mats[2], Vector3(-15.0, 0.0, 0.0))
	var barrel: CylinderMesh = CylinderMesh.new()
	barrel.top_radius = 0.012
	barrel.bottom_radius = 0.012
	barrel.height = 0.24
	add_part(model, barrel, Vector3(0.0, 0.01, -0.05), mats[1], Vector3(90.0, 0.0, 0.0))

	sight_mat = StandardMaterial3D.new()
	sight_mat.resource_name = "SightDot"
	sight_mat.albedo_color = Color(0.0, 0.9, 1.0)
	sight_mat.emission_enabled = true
	sight_mat.emission = Color(0.0, 0.9, 1.0)
	sight_mat.emission_energy_multiplier = 3.0
	var dot: SphereMesh = SphereMesh.new()
	dot.radius = 0.005
	dot.height = 0.01
	add_part(model, dot, Vector3(0.0, 0.035, -0.09), sight_mat)

	var mp: Node3D = Node3D.new()
	mp.name = "MuzzlePoint"
	mp.position = Vector3(0.0, 0.01, -0.17)
	model.add_child(mp)
	return model

func add_part(parent: Node3D, mesh: PrimitiveMesh, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> void:
	mesh.material = mat
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

# Applies a skin by overriding the 3 material slots (matched by material name, falling
# back to surface index). "standard" removes overrides so the .glb's own materials show.
func apply_skin(skin_id: String) -> void:
	if model_root == null:
		return
	var mats: Array[StandardMaterial3D] = Weapons.skin_materials(skin_id)
	for n: Node in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			if skin_id == "standard":
				mi.set_surface_override_material(i, null)
				continue
			var base: Material = mi.mesh.surface_get_material(i)
			var base_name: String = base.resource_name if base != null else ""
			if base_name == "SightDot":
				continue
			var skin_mat: StandardMaterial3D = mats[Weapons.slot_for_material(base_name, i)]
			# keep the model's own albedo texture (e.g. the grip grain) under the skin colour
			if base is BaseMaterial3D and (base as BaseMaterial3D).albedo_texture != null:
				skin_mat.albedo_texture = (base as BaseMaterial3D).albedo_texture
			mi.set_surface_override_material(i, skin_mat)

func build_muzzle_fx() -> void:
	muzzle_flash_light = OmniLight3D.new()
	muzzle_flash_light.light_color = Color(1.0, 0.85, 0.4)
	muzzle_flash_light.light_energy = 3.0 * flash_scale
	muzzle_flash_light.omni_range = 3.0
	muzzle_flash_light.visible = false
	muzzle_point.add_child(muzzle_flash_light)

	var flash_mat: StandardMaterial3D = StandardMaterial3D.new()
	flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_mat.albedo_color = Color(1.0, 0.9, 0.5)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(1.0, 0.9, 0.5)
	flash_mat.emission_energy_multiplier = 4.0
	flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var flash_quad: QuadMesh = QuadMesh.new()
	flash_quad.size = Vector2(0.08, 0.08) * flash_scale
	flash_quad.material = flash_mat
	muzzle_flash_mesh = MeshInstance3D.new()
	muzzle_flash_mesh.mesh = flash_quad
	muzzle_flash_mesh.position = Vector3(0.0, 0.0, -0.02)
	muzzle_flash_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle_flash_mesh.visible = false
	muzzle_point.add_child(muzzle_flash_mesh)

	# Overload indicator: a small orange glow at the muzzle while a shot is overcharged
	var glow_mat: StandardMaterial3D = StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.45, 0.1)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.45, 0.1)
	glow_mat.emission_energy_multiplier = 6.0
	var glow_mesh: SphereMesh = SphereMesh.new()
	glow_mesh.radius = 0.012
	glow_mesh.height = 0.024
	glow_mesh.material = glow_mat
	overload_glow = MeshInstance3D.new()
	overload_glow.mesh = glow_mesh
	overload_glow.position = Vector3(0.0, 0.025, 0.06)
	overload_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	overload_glow.visible = false
	muzzle_point.add_child(overload_glow)

# ---------- inspect (CS2-style, F) ----------

func is_inspecting() -> bool:
	return inspect_tween != null and inspect_tween.is_valid() and inspect_tween.is_running()

func start_inspect() -> void:
	if is_reloading:
		return
	cancel_inspect(false)
	var lift_pos: Vector3 = Vector3(-0.07, 0.045, -0.04)
	var lift_rot: Vector3 = Vector3(12.0, 42.0, 38.0)       # pitch, yaw, roll (degrees)
	var counter_rot: Vector3 = Vector3(12.0, 25.0, -28.0)
	inspect_tween = create_tween()
	# 1) lift & cant
	inspect_tween.tween_property(inspect_pivot, "position", lift_pos, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	inspect_tween.parallel().tween_property(inspect_pivot, "rotation_degrees", lift_rot, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# 2) slow counter-roll to show the off side
	inspect_tween.tween_property(inspect_pivot, "rotation_degrees", counter_rot, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	inspect_tween.parallel().tween_property(inspect_pivot, "position", lift_pos + Vector3(0.015, -0.01, 0.0), 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# 3) settle back to ready
	inspect_tween.tween_property(inspect_pivot, "position", Vector3.ZERO, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	inspect_tween.parallel().tween_property(inspect_pivot, "rotation_degrees", Vector3.ZERO, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

# Firing, reloading, swapping or pressing F again all end the inspect at once (0.10 s snap).
# It never blocks input: the shot/reload that cancels it starts in the same frame.
func cancel_inspect(snap: bool) -> void:
	if inspect_tween != null and inspect_tween.is_valid():
		inspect_tween.kill()
	if inspect_pivot == null:
		return
	if snap and (inspect_pivot.position.length() > 0.001 or inspect_pivot.rotation_degrees.length() > 0.1):
		inspect_tween = create_tween()
		inspect_tween.tween_property(inspect_pivot, "position", Vector3.ZERO, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		inspect_tween.parallel().tween_property(inspect_pivot, "rotation_degrees", Vector3.ZERO, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		inspect_pivot.position = Vector3.ZERO
		inspect_pivot.rotation = Vector3.ZERO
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

	if Input.is_action_just_pressed("inspect_weapon") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if is_inspecting():
			cancel_inspect(true)
		else:
			start_inspect()

	var lerp_weight: float = 1.0 - exp(-12.0 * delta)
	update_wall_retract(delta)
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

	# WeaponRoot carries the hip pose, sway, bob and wall retract; ActionPivot carries
	# recoil and reload; InspectPivot is driven by its own tween.
	weapon_root.position = hip_offset + Vector3(sway_offset.x, sway_offset.y, 0.0) + bob_offset \
		+ Vector3(0.0, -0.05 * wall_retract, 0.16 * wall_retract) + melee_offset
	weapon_root.rotation = Vector3(-sway_offset.y * 0.5 + 0.5 * wall_retract, sway_offset.x * 0.5, 0.0) + melee_rot
	action_pivot.position = kickback_offset + reload_pos
	action_pivot.rotation = kickback_rot + reload_rot

# Pulls the weapon back toward the body when a wall is close, so the model doesn't poke through.
func update_wall_retract(delta: float) -> void:
	var target: float = 0.0
	if camera_ref != null:
		var from: Vector3 = camera_ref.global_position
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from - camera_ref.global_transform.basis.z * 0.75)
		q.collision_mask = 1
		var hit: Dictionary = camera_ref.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			target = clampf(1.0 - from.distance_to(hit["position"] as Vector3) / 0.75, 0.0, 1.0)
	wall_retract = lerpf(wall_retract, target, 1.0 - exp(-14.0 * delta))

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
	cancel_inspect(true)
	var rate: float = 1.0
	if player_ref != null and player_ref.stats != null:
		rate = player_ref.stats.fire_rate_mult
	fire_timer = fire_cooldown / rate

	var cm: float = 1.0
	if player_ref and player_ref.is_crouching:
		cm = crouch_recoil_mult

	kickback_offset = Vector3(0.01, 0.02, 0.06) * cm * kick_mult
	kickback_rot = Vector3(deg_to_rad(8.0 * cm * kick_mult), deg_to_rad(randf_range(-2.0, 2.0) * cm), 0.0)

	if player_ref:
		player_ref.apply_recoil(deg_to_rad(recoil_pitch_deg) * cm, deg_to_rad(randf_range(-recoil_yaw_deg, recoil_yaw_deg)) * cm)

	trigger_muzzle_flash()
	eject_shell()
	# Ray first, bloom after: the first shot from a settled stance is dead-center.
	var crit: bool = perform_hitscan()
	# Overload: a crit from a shot fired at a FULL magazine overcharges the next shot.
	if was_full and crit and card_rank("overload") > 0:
		set_overcharged(true)
	current_spread = minf(max_spread, current_spread + fire_spread_add * cm)
	update_combo(crit)

# Brass casing out of the right side of the slide: right + up + a little back (camera space).
func eject_shell() -> void:
	if shell_pool == null or eject_point == null or camera_ref == null:
		return
	var cb: Basis = camera_ref.global_transform.basis
	var v: Vector3 = cb.x * randf_range(1.8, 2.8) + Vector3.UP * randf_range(1.6, 2.4) + cb.z * randf_range(0.3, 0.9)
	if player_ref != null:
		v += player_ref.velocity * 0.6
	shell_pool.eject(eject_point.global_position, v)

func update_combo(crit: bool) -> void:
	if not crit:
		if crit_combo > 0:
			crit_combo = 0
			combo_changed.emit(0)
		return
	crit_combo += 1
	combo_timer = combo_timeout
	if player_ref != null and player_ref.stats != null:
		player_ref.stats.register_crit(crit_combo)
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
	if overload_glow != null:
		overload_glow.visible = armed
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
	var pierce: int = pierce_extra
	if overloaded:
		set_overcharged(false)   # the overcharge is spent by this pull
		over_mult = 2.5 + 0.5 * float(maxi(overload_rank, 1) - 1)
		pierce += maxi(overload_rank, 1)
	var tracers: bool = split_rank > 0 or bounces > 0 or overloaded or pierce_extra > 0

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
	if muzzle_point != null:
		vis_from = muzzle_point.global_position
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
		var target: Node = collider as Node
		if target != null and not target.has_method("take_damage") and target.get_parent() != null:
			target = target.get_parent()
		if _casts_this_pull <= 12:
			var surface: String = "enemy"
			if target == null or not target.has_method("take_damage"):
				surface = "dust"
				if collider is Node and (collider as Node).has_meta("surface"):
					surface = String((collider as Node).get_meta("surface"))
			spawn_hit_spark(hit_pos, hit_norm, surface)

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
			hit_confirmed.emit(is_headshot)
			if is_headshot:
				crit = true
				if killed and card_rank("explosive") > 0:
					explode(hit_pos, damage_amount, card_rank("explosive"), target)
			if pierce > 0 and collider is CollisionObject3D:
				pierce -= 1
				dmg_scale *= pierce_falloff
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

# surface: "dust" (concrete / asphalt / plaster / brick), "dirt" (soil), "metal" (iron, cars,
# steel: orange sparks) or "enemy" (the original gold sparks).
func spawn_hit_spark(hit_pos: Vector3, hit_norm: Vector3, surface: String = "enemy") -> void:
	var main_scene: Node = get_tree().current_scene
	if not main_scene:
		return
	if surface == "dust" or surface == "dirt":
		spawn_dust_puff(main_scene, hit_pos, hit_norm, surface == "dirt")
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
	var spark_col: Color = Color(1.0, 0.5, 0.12) if surface == "metal" else Color(1.0, 0.85, 0.3)
	p_mat.albedo_color = spark_col
	p_mat.emission_enabled = true
	p_mat.emission = spark_col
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

# Grey concrete dust (brown for soil): a soft puff that drifts off the surface and fades.
func spawn_dust_puff(host: Node, hit_pos: Vector3, hit_norm: Vector3, dirt: bool) -> void:
	var root: Node3D = Node3D.new()
	host.add_child(root)
	root.global_position = hit_pos
	var up_vec: Vector3 = Vector3.UP
	if absf(hit_norm.dot(Vector3.UP)) > 0.99:
		up_vec = Vector3.RIGHT
	root.look_at(hit_pos + hit_norm, up_vec)
	var puff: CPUParticles3D = CPUParticles3D.new()
	var m: SphereMesh = SphereMesh.new()
	m.radius = 0.06
	m.height = 0.12
	m.radial_segments = 6
	m.rings = 3
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.material = mat
	puff.mesh = m
	puff.amount = 9
	puff.lifetime = 0.55
	puff.one_shot = true
	puff.explosiveness = 0.9
	puff.direction = Vector3(0, 0, -1)
	puff.spread = 55.0
	puff.initial_velocity_min = 0.6
	puff.initial_velocity_max = 1.8
	puff.gravity = Vector3(0.0, 0.5, 0.0)
	puff.damping_min = 2.5
	puff.damping_max = 3.5
	puff.scale_amount_min = 0.7
	puff.scale_amount_max = 1.5
	var grow: Curve = Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 1.7))
	puff.scale_amount_curve = grow
	puff.color = Color(0.36, 0.28, 0.2, 0.6) if dirt else Color(0.62, 0.62, 0.6, 0.55)
	var fade: Gradient = Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	puff.color_ramp = fade
	root.add_child(puff)
	puff.emitting = true
	get_tree().create_timer(0.8).timeout.connect(root.queue_free)

func start_reload() -> void:
	if is_reloading or current_ammo == max_ammo:
		return

	cancel_inspect(true)
	is_reloading = true
	reloading_changed.emit(true)

	if reload_tween and reload_tween.is_valid():
		reload_tween.kill()

	var duration: float = reload_time
	if player_ref != null and player_ref.stats != null:
		duration = reload_time / maxf(0.1, player_ref.stats.reload_mult)
	var down_pos: Vector3 = Vector3(0.0, -0.15, 0.1)
	var down_rot: Vector3 = Vector3(deg_to_rad(-35.0), deg_to_rad(15.0), deg_to_rad(-20.0))

	reload_tween = create_tween()
	reload_tween.tween_property(self, "reload_pos", down_pos, duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reload_tween.parallel().tween_property(self, "reload_rot", down_rot, duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reload_tween.tween_property(self, "reload_pos", Vector3.ZERO, duration * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	reload_tween.parallel().tween_property(self, "reload_rot", Vector3.ZERO, duration * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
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
