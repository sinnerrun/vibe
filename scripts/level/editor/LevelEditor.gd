class_name LevelEditor
extends Node3D
# The in-game level editor. Owns the level data (LevelData), a live WYSIWYG copy of it built
# with the same LevelMap/asset builders the game uses, the camera, gizmo, selection, undo and
# the UI. Everything gameplay-related is reused (enemies, spawners, pickups); this scene never
# runs gameplay: enemies are frozen models and runtime nodes are not created in editor mode.

const PICK_LAYER: int = 1 << 19           # physics layer 20: editor-only pick volumes
const GRID_SIZES: Array[float] = [0.25, 0.5, 1.0, 2.0, 4.0]
const ROT_SNAPS: Array[float] = [5.0, 15.0, 45.0, 90.0]
const GRID_SHADER: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float cell = 1.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 c = wpos.xz / cell;
	vec2 g = abs(fract(c - 0.5) - 0.5) / fwidth(c);
	float minor = 1.0 - min(min(g.x, g.y), 1.0);
	vec2 c2 = wpos.xz / (cell * 10.0);
	vec2 g2 = abs(fract(c2 - 0.5) - 0.5) / fwidth(c2);
	float major = 1.0 - min(min(g2.x, g2.y), 1.0);
	float d = length(wpos.xz - CAMERA_POSITION_WORLD.xz);
	float fade = clamp(1.0 - d / 90.0, 0.0, 1.0);
	float ax = 1.0 - min(abs(wpos.x) / (fwidth(wpos.x) * 1.5), 1.0);
	float az = 1.0 - min(abs(wpos.z) / (fwidth(wpos.z) * 1.5), 1.0);
	vec3 col = vec3(0.62, 0.66, 0.74);
	float a = minor * 0.16 + major * 0.28;
	col = mix(col, vec3(0.3, 0.5, 1.0), az);
	col = mix(col, vec3(0.95, 0.3, 0.3), ax);
	a = max(a, max(ax, az) * 0.7);
	ALBEDO = col;
	ALPHA = a * fade;
}
"""

var level: LevelData
var level_path: String = ""
var dirty: bool = false
var map: LevelMap
var cam: EditorCamera
var gizmo: EditorGizmo
var grid: MeshInstance3D
var grid_mat: ShaderMaterial
var outline: MeshInstance3D
var outline_mesh: ImmediateMesh
var env_nodes: Array[Node] = []
var aabbs: Dictionary = {}                # uid -> local AABB (pick volume + selection outline)

var selection: Array[int] = []
var hover_uid: int = 0
var tool: String = "select"
var snap_grid_on: bool = true
var grid_size: float = 1.0
var rot_snap: float = 15.0
var snap_surface: bool = false
var local_space: bool = true
var bright_view: bool = true
var axis_lock: String = ""
var placing: String = ""
var placing_yaw: float = 0.0
var ghost: Node3D
var drag: Dictionary = {}
var _last_edit_key: String = ""
var _last_edit_time: float = 0.0

# UI
var ui_layer: CanvasLayer
var ui_root: Control
var browser: AssetBrowser
var hierarchy: HierarchyPanel
var inspector: InspectorPanel
var title_label: Label
var status_label: Label
var info_label: Label
var tool_buttons: Dictionary = {}
var snap_check: CheckButton
var surface_check: CheckButton
var space_button: Button
var bright_check: CheckButton
var undo_button: Button
var redo_button: Button
var dlg_open: ConfirmationDialog
var dlg_open_list: ItemList
var dlg_saveas: ConfirmationDialog
var dlg_saveas_edit: LineEdit
var dlg_overwrite: ConfirmationDialog
var dlg_unsaved: ConfirmationDialog
var dlg_report: AcceptDialog
var dlg_report_text: RichTextLabel
var dlg_message: AcceptDialog
var _pending: Callable
var _pending_path: String = ""

# ================= lifecycle =================

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	SaveManager.apply_window()
	var restored: bool = false
	if LevelSession.editor_level != null:       # coming back from a playtest: keep unsaved work
		level = LevelSession.editor_level
		level_path = LevelSession.editor_path
		dirty = LevelSession.editor_dirty
		restored = true
	else:
		level = LevelData.new_template()
		LevelSession.editor_undo = []
		LevelSession.editor_redo = []
	LevelSession.clear_play()
	cam = EditorCamera.new()
	add_child(cam)
	build_world()
	build_ui()
	if restored:
		cam.restore(LevelSession.editor_cam)
	else:
		cam.pivot = Vector3(0.0, 1.0, 6.0)
		cam.distance = 28.0
		cam.apply()
	refresh_all()
	say("Level editor ready. Pick an asset on the left, or click objects to edit them.")

func build_world() -> void:
	rebuild_environment()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(500.0, 500.0)
	grid = MeshInstance3D.new()
	grid.mesh = plane
	grid_mat = ShaderMaterial.new()
	var sh: Shader = Shader.new()
	sh.code = GRID_SHADER
	grid_mat.shader = sh
	grid_mat.set_shader_parameter("cell", grid_size)
	grid.material_override = grid_mat
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grid)
	gizmo = EditorGizmo.new()
	add_child(gizmo)
	gizmo.visible = false
	outline_mesh = ImmediateMesh.new()
	outline = MeshInstance3D.new()
	outline.mesh = outline_mesh
	var om: StandardMaterial3D = StandardMaterial3D.new()
	om.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	om.vertex_color_use_as_albedo = true
	om.no_depth_test = true
	outline.material_override = om
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(outline)
	rebuild_all()

func rebuild_environment() -> void:
	for n: Node in env_nodes:
		n.queue_free()
	env_nodes.clear()
	var before: int = get_child_count()
	Main.add_environment(self, String(level.get_setting("environment")))
	for i in range(before, get_child_count()):
		env_nodes.append(get_child(i))
	if bright_view:     # editing in the dark is no fun: flat, bright light unless previewing
		for n: Node in env_nodes:
			if n is WorldEnvironment:
				var env: Environment = (n as WorldEnvironment).environment
				env.ambient_light_color = Color(0.62, 0.65, 0.72)
				env.ambient_light_energy = 1.1
				env.fog_enabled = false
			elif n is DirectionalLight3D:
				(n as DirectionalLight3D).light_energy = 0.9

# ================= building / rebuilding the editable world =================

func rebuild_all() -> void:
	if map != null:
		map.free()
	aabbs.clear()
	map = LevelMap.new()
	map.level = level
	map.for_editor = true
	add_child(map)
	map.build()
	for k: Variant in map.kits.values():
		add_pick(k as ObjectKit)
	selection = selection.filter(func(u: int) -> bool: return map.kits.has(u))

func kit_of(uid: int) -> ObjectKit:
	return map.kits.get(uid) as ObjectKit

# Rebuild one object (props or scale changed); child objects are moved to the new node.
func rebuild_object(uid: int) -> void:
	var old: ObjectKit = kit_of(uid)
	var o: LevelObject = level.find(uid)
	if old == null or o == null:
		return
	var nk: ObjectKit = LevelMap.make_kit(o, true)
	var parent: Node = old.get_parent()
	var idx: int = old.get_index()
	for c: Node in old.get_children():
		if c is ObjectKit:
			old.remove_child(c)
			nk.add_child(c)
	parent.add_child(nk)
	parent.move_child(nk, idx)
	old.free()
	map.kits[uid] = nk
	add_pick(nk)

func relative_xf(n: Node3D, root: Node3D) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func kit_aabb(k: ObjectKit) -> AABB:
	var result: AABB = AABB()
	var first: bool = true
	var stack: Array[Node] = [k]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			if c is ObjectKit or c.name == "_Pick":
				continue
			stack.append(c)
		var bb: AABB = AABB()
		var have: bool = false
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			bb = (n as MeshInstance3D).mesh.get_aabb()
			have = true
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			bb = (n as MultiMeshInstance3D).multimesh.get_aabb()
			have = true
		elif n is CollisionShape3D and (n as CollisionShape3D).shape is BoxShape3D:
			var sz: Vector3 = ((n as CollisionShape3D).shape as BoxShape3D).size
			bb = AABB(-sz * 0.5, sz)
			have = true
		if have and n is Node3D:
			bb = relative_xf(n as Node3D, k) * bb
			result = bb if first else result.merge(bb)
			first = false
	if first:
		result = AABB(Vector3(-0.4, 0.0, -0.4), Vector3(0.8, 0.8, 0.8))
	return result.grow(0.02)

func add_pick(k: ObjectKit) -> void:
	var bb: AABB = kit_aabb(k)
	aabbs[k.uid] = bb
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "_Pick"
	body.collision_layer = PICK_LAYER
	body.collision_mask = 0
	body.set_meta("uid", k.uid)
	var cs: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(maxf(bb.size.x, 0.1), maxf(bb.size.y, 0.1), maxf(bb.size.z, 0.1))
	cs.shape = shape
	cs.position = bb.get_center()
	body.add_child(cs)
	k.add_child(body)

# ================= data helpers =================

func objs_of(uids: Array) -> Array[LevelObject]:
	var out: Array[LevelObject] = []
	for u: Variant in uids:
		var o: LevelObject = level.find(int(u))
		if o != null:
			out.append(o)
	return out

# Selected objects whose ancestors are not also selected (the ones to transform).
func top_level_of(uids: Array) -> Array[int]:
	var out: Array[int] = []
	for u: Variant in uids:
		var has_selected_ancestor: bool = false
		for a: Variant in uids:
			if int(a) != int(u) and level.is_descendant(int(u), int(a)):
				has_selected_ancestor = true
		if not has_selected_ancestor:
			out.append(int(u))
	return out

func world_aabb_of(uid: int) -> AABB:
	var k: ObjectKit = kit_of(uid)
	if k == null or not aabbs.has(uid):
		return AABB(Vector3.ZERO, Vector3.ONE)
	return k.global_transform * (aabbs[uid] as AABB)

func selection_pivot() -> Vector3:
	var tops: Array[int] = top_level_of(selection)
	if tops.is_empty():
		return Vector3.ZERO
	var p: Vector3 = Vector3.ZERO
	for u: int in tops:
		p += kit_of(u).global_position
	return p / float(tops.size())

# ================= undo / redo =================

func push_undo(key: String = "") -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if key != "" and key == _last_edit_key and now - _last_edit_time < 1.2:
		_last_edit_time = now
		mark_dirty()
		return
	_last_edit_key = key
	_last_edit_time = now
	LevelSession.editor_undo.append(level.snapshot())
	if LevelSession.editor_undo.size() > 100:
		LevelSession.editor_undo.pop_front()
	LevelSession.editor_redo.clear()
	mark_dirty()

func mark_dirty() -> void:
	dirty = true
	update_title()

func act_undo() -> void:
	if LevelSession.editor_undo.is_empty():
		return
	cancel_drag()
	LevelSession.editor_redo.append(level.snapshot())
	level = LevelSession.editor_undo.pop_back()
	_last_edit_key = ""
	after_data_swap()
	say("Undo")

func act_redo() -> void:
	if LevelSession.editor_redo.is_empty():
		return
	cancel_drag()
	LevelSession.editor_undo.append(level.snapshot())
	level = LevelSession.editor_redo.pop_back()
	_last_edit_key = ""
	after_data_swap()
	say("Redo")

func after_data_swap() -> void:
	mark_dirty()
	rebuild_environment()
	rebuild_all()
	refresh_all()

# ================= selection =================

func select_uids(uids: Array, additive: bool = false) -> void:
	var out: Array[int] = []
	if additive:
		out.append_array(selection)
	for u: Variant in uids:
		if not out.has(int(u)) and map.kits.has(int(u)):
			out.append(int(u))
	selection = out
	refresh_all()

func toggle_select(uid: int) -> void:
	if selection.has(uid):
		selection.erase(uid)
	else:
		selection.append(uid)
	refresh_all()

func refresh_all() -> void:
	hierarchy.refresh(level, selection)
	refresh_inspector()
	update_title()
	undo_button.disabled = LevelSession.editor_undo.is_empty()
	redo_button.disabled = LevelSession.editor_redo.is_empty()

func refresh_inspector() -> void:
	if selection.size() == 1 and level.find(selection[0]) != null:
		inspector.show_object(level.find(selection[0]))
	elif selection.size() > 1:
		inspector.show_multi(selection.size())
	else:
		inspector.show_level(level)

# ================= mouse rays =================

func mouse_pos() -> Vector2:
	return get_viewport().get_mouse_position()

func ray_from(pos: Vector2) -> Dictionary:
	return {"o": cam.camera.project_ray_origin(pos), "d": cam.camera.project_ray_normal(pos)}

func pointer_over_ui() -> bool:
	var c: Control = get_viewport().gui_get_hovered_control()
	return c != null and c.mouse_filter != Control.MOUSE_FILTER_IGNORE

func pick_object(pos: Vector2) -> int:
	var r: Dictionary = ray_from(pos)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	for i in 8:
		var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(r["o"] as Vector3, (r["o"] as Vector3) + (r["d"] as Vector3) * 2000.0, PICK_LAYER)
		q.exclude = exclude
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			return 0
		var body: Node = hit["collider"] as Node
		var uid: int = int(body.get_meta("uid", 0))
		var o: LevelObject = level.find(uid)
		if o != null and not o.locked:
			return uid
		exclude.append((hit["collider"] as CollisionObject3D).get_rid())
	return 0

# Where the mouse points on the world: nearest solid surface or the y=0 plane.
func ray_ground(pos: Vector2, exclude: Array[RID] = []) -> Dictionary:
	var r: Dictionary = ray_from(pos)
	var o: Vector3 = r["o"] as Vector3
	var d: Vector3 = r["d"] as Vector3
	var best: Dictionary = {"ok": false}
	var best_t: float = INF
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(o, o + d * 2000.0, 1)
	q.exclude = exclude
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		best_t = o.distance_to(hit["position"] as Vector3)
		best = {"ok": true, "point": hit["position"], "normal": hit["normal"], "surface": true}
	var p: Variant = Plane(Vector3.UP, 0.0).intersects_ray(o, d)
	if p != null and o.distance_to(p as Vector3) < best_t:
		best = {"ok": true, "point": p, "normal": Vector3.UP, "surface": false}
	return best

func snap_value(v: float) -> float:
	return snappedf(v, grid_size) if snap_grid_on else v

func exclude_rids(uids: Array) -> Array[RID]:
	var out: Array[RID] = []
	for u: Variant in uids:
		var k: ObjectKit = kit_of(int(u))
		if k == null:
			continue
		var stack: Array[Node] = [k]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for c: Node in n.get_children():
				stack.append(c)
			if n is CollisionObject3D:
				out.append((n as CollisionObject3D).get_rid())
	return out

# ================= placement =================

func start_placing(asset_id: String) -> void:
	stop_placing(false)
	placing = asset_id
	placing_yaw = 0.0
	var o: LevelObject = LevelObject.new()
	o.uid = -1
	o.asset_id = asset_id
	ghost = LevelMap.make_kit(o, true)
	add_child(ghost)
	var stack: Array[Node] = [ghost]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		if n is GeometryInstance3D:
			(n as GeometryInstance3D).transparency = 0.45
		elif n is CollisionObject3D:
			(n as CollisionObject3D).collision_layer = 0
			(n as CollisionObject3D).collision_mask = 0
	var def: AssetDef = AssetRegistry.get_def(asset_id)
	say("Placing %s: click to place, [ ] rotate, Esc to stop." % (def.label if def != null else asset_id))

func stop_placing(clear_browser: bool = true) -> void:
	placing = ""
	if ghost != null:
		ghost.free()
		ghost = null
	if clear_browser and browser != null:
		browser.clear_selection()

func placement_point(pos: Vector2) -> Vector3:
	var g: Dictionary = ray_ground(pos)
	if not bool(g["ok"]):
		return ghost.global_position if ghost != null else Vector3.ZERO
	var p: Vector3 = g["point"] as Vector3
	var y: float = p.y if bool(g["surface"]) else 0.0
	return Vector3(snap_value(p.x), y, snap_value(p.z))

func place_here() -> void:
	var def: AssetDef = AssetRegistry.get_def(placing)
	if def == null or ghost == null:
		return
	push_undo()
	var o: LevelObject = level.add_object(placing, ghost.global_position, def.default_props())
	o.rotation_deg = Vector3(0.0, placing_yaw, 0.0)
	var k: ObjectKit = LevelMap.make_kit(o, true)
	map.add_child(k)
	map.kits[o.uid] = k
	add_pick(k)
	selection = [o.uid]
	refresh_all()

# ================= input =================

func _unhandled_input(event: InputEvent) -> void:
	if cam.handle_event(event):
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if (event as InputEventMouseButton).pressed:
			left_press(event as InputEventMouseButton)
		else:
			left_release()
	elif event is InputEventMouseMotion:
		mouse_move()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		key_press(event as InputEventKey)

func left_press(e: InputEventMouseButton) -> void:
	var pos: Vector2 = e.position
	if placing != "":
		place_here()
		return
	if tool != "select" and not selection.is_empty():
		var r: Dictionary = ray_from(pos)
		var h: String = gizmo.hit_test(r["o"] as Vector3, r["d"] as Vector3)
		if h != "":
			begin_gizmo_drag(h, r)
			return
	var uid: int = pick_object(pos)
	if uid == 0:
		if not (e.shift_pressed or e.ctrl_pressed):
			select_uids([])
		return
	if e.shift_pressed or e.ctrl_pressed:
		toggle_select(uid)
		return
	if not selection.has(uid):
		select_uids([uid])
	if tool == "select" or tool == "move":
		begin_body_drag(pos)

func left_release() -> void:
	if drag.is_empty():
		return
	finish_drag()

func mouse_move() -> void:
	var pos: Vector2 = mouse_pos()
	if not drag.is_empty():
		update_drag(pos)
		return
	if placing != "" and ghost != null and not pointer_over_ui():
		ghost.global_position = placement_point(pos)
		ghost.rotation.y = deg_to_rad(placing_yaw)
		info_label.text = "%.2f, %.2f, %.2f" % [ghost.global_position.x, ghost.global_position.y, ghost.global_position.z]

func key_press(e: InputEventKey) -> void:
	if cam.fly:
		return
	var ctrl: bool = e.ctrl_pressed or e.meta_pressed
	match e.keycode:
		KEY_S:
			if ctrl:
				if e.shift_pressed:
					act_save_as()
				else:
					act_save()
		KEY_N:
			if ctrl:
				act_new()
		KEY_O:
			if ctrl:
				act_open()
		KEY_Z:
			if ctrl:
				if e.shift_pressed:
					act_redo()
				else:
					act_undo()
		KEY_Y:
			if ctrl:
				act_redo()
		KEY_D:
			if ctrl:
				act_duplicate()
		KEY_G:
			if ctrl:
				if e.shift_pressed:
					act_ungroup()
				else:
					act_group()
			else:
				snap_check.button_pressed = not snap_check.button_pressed
		KEY_A:
			if ctrl:
				var all: Array = []
				for o: LevelObject in level.objects:
					all.append(o.uid)
				select_uids(all)
		KEY_DELETE, KEY_BACKSPACE:
			act_delete()
		KEY_F:
			act_focus()
		KEY_F5:
			act_play()
		KEY_Q:
			set_tool("select")
		KEY_W:
			set_tool("move")
		KEY_E:
			set_tool("rotate")
		KEY_R:
			set_tool("scale")
		KEY_BRACKETLEFT:
			placing_yaw -= 15.0
			if ghost != null:
				ghost.rotation.y = deg_to_rad(placing_yaw)
		KEY_BRACKETRIGHT:
			placing_yaw += 15.0
			if ghost != null:
				ghost.rotation.y = deg_to_rad(placing_yaw)
		KEY_ESCAPE:
			if not drag.is_empty():
				cancel_drag()
			elif placing != "":
				stop_placing()
				say("Placement stopped.")
			else:
				select_uids([])
	# axis constraints while moving: X / Z toggle; Y toggles the vertical axis
	if not ctrl and (e.keycode == KEY_X or e.keycode == KEY_Z or e.keycode == KEY_C):
		var ax: String = "x" if e.keycode == KEY_X else ("z" if e.keycode == KEY_Z else "y")
		axis_lock = "" if axis_lock == ax else ax
		say("Axis lock: %s" % (axis_lock.to_upper() if axis_lock != "" else "off"))
		if not drag.is_empty() and String(drag.get("type", "")) == "body":
			update_drag(mouse_pos())

func _on_file_menu(id: int) -> void:
	if id == 0:
		act_new()
	elif id == 1:
		act_open()
	elif id == 2:
		act_save()
	elif id == 3:
		act_save_as()
	elif id == 4:
		act_validate()
	elif id == 5:
		act_exit()

func set_tool(t: String) -> void:
	tool = t
	gizmo.set_tool(t if t != "select" else "move")
	for k: String in tool_buttons.keys():
		(tool_buttons[k] as Button).set_pressed_no_signal(k == t)
	axis_lock = ""

# ================= dragging =================

func begin_body_drag(pos: Vector2) -> void:
	var tops: Array[int] = top_level_of(selection)
	if tops.is_empty():
		return
	var primary: Vector3 = kit_of(tops[0]).global_position
	var g: Dictionary = ray_from(pos)
	var plane_hit: Variant = Plane(Vector3.UP, primary.y).intersects_ray(g["o"] as Vector3, g["d"] as Vector3)
	drag = {"type": "body", "active": false, "start_mouse": pos, "tops": tops, "primary": primary,
		"start_hit": plane_hit if plane_hit != null else primary, "starts": starts_of(tops)}

func starts_of(tops: Array[int]) -> Dictionary:
	var out: Dictionary = {}
	for u: int in tops:
		out[u] = kit_of(u).global_transform
	return out

func begin_gizmo_drag(h: String, r: Dictionary) -> void:
	var tops: Array[int] = top_level_of(selection)
	var pivot: Vector3 = selection_pivot()
	var a: Vector3 = gizmo.axis_dir(h)
	var o: Vector3 = r["o"] as Vector3
	var d: Vector3 = r["d"] as Vector3
	var info: Dictionary = {"type": "gizmo", "tool": tool, "axis": h, "dir": a, "pivot": pivot, "tops": tops,
		"starts": starts_of(tops), "scales": {}, "active": true}
	for u: int in tops:
		(info["scales"] as Dictionary)[u] = level.find(u).scale
	if tool == "rotate":
		var p: Variant = Plane(a, a.dot(pivot)).intersects_ray(o, d)
		info["v0"] = ((p as Vector3) - pivot).normalized() if p != null else Vector3.RIGHT
	else:
		var cl: Dictionary = EditorGizmo.closest_on_axis(pivot, a, o, d)
		info["s0"] = float(cl["s"])
	push_undo()
	drag = info

func update_drag(pos: Vector2) -> void:
	if drag.is_empty():
		return
	var r: Dictionary = ray_from(pos)
	if String(drag["type"]) == "body":
		if not bool(drag["active"]):
			if pos.distance_to(drag["start_mouse"] as Vector2) < 4.0:
				return
			drag["active"] = true
			push_undo()
		update_body_drag(r, pos)
	else:
		match String(drag["tool"]):
			"move":
				update_gizmo_move(r)
			"rotate":
				update_gizmo_rotate(r)
			"scale":
				update_gizmo_scale(r)

func apply_world_xf(uid: int, xf: Transform3D) -> void:
	var k: ObjectKit = kit_of(uid)
	var o: LevelObject = level.find(uid)
	if k == null or o == null:
		return
	k.global_transform = xf
	o.set_from_transform(k.transform)

func update_body_drag(r: Dictionary, pos: Vector2) -> void:
	var tops: Array = drag["tops"] as Array
	var starts: Dictionary = drag["starts"] as Dictionary
	var primary: Vector3 = drag["primary"] as Vector3
	var o: Vector3 = r["o"] as Vector3
	var d: Vector3 = r["d"] as Vector3
	var delta: Vector3 = Vector3.ZERO
	var start_hit: Vector3 = drag["start_hit"] as Vector3
	if axis_lock == "y":
		var fwd: Vector3 = -cam.camera.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
		var hit_v: Variant = Plane(fwd, fwd.dot(start_hit)).intersects_ray(o, d)
		if hit_v != null:
			delta.y = (hit_v as Vector3).y - start_hit.y
	elif snap_surface and axis_lock == "":
		var g: Dictionary = ray_ground(pos, exclude_rids(tops))
		if bool(g["ok"]):
			delta = (g["point"] as Vector3) - primary
	else:
		var hit_p: Variant = Plane(Vector3.UP, primary.y).intersects_ray(o, d)
		if hit_p != null:
			delta = (hit_p as Vector3) - start_hit
			delta.y = 0.0
			if axis_lock == "x":
				delta.z = 0.0
			elif axis_lock == "z":
				delta.x = 0.0
	if snap_grid_on:
		var target: Vector3 = primary + delta
		if axis_lock != "z":
			target.x = snappedf(target.x, grid_size)
		if axis_lock != "x":
			target.z = snappedf(target.z, grid_size)
		if axis_lock == "y":
			target.y = snappedf(target.y, grid_size)
		delta = target - primary
	for u: Variant in tops:
		var xf: Transform3D = starts[u] as Transform3D
		xf.origin += delta
		apply_world_xf(int(u), xf)
	sync_inspector_fields()
	info_label.text = "Move %.2f, %.2f, %.2f" % [delta.x, delta.y, delta.z]

func update_gizmo_move(r: Dictionary) -> void:
	var a: Vector3 = drag["dir"] as Vector3
	var cl: Dictionary = EditorGizmo.closest_on_axis(drag["pivot"] as Vector3, a, r["o"] as Vector3, r["d"] as Vector3)
	var delta_s: float = snap_value(float(cl["s"]) - float(drag["s0"]))
	for u: Variant in drag["tops"] as Array:
		var xf: Transform3D = (drag["starts"] as Dictionary)[u] as Transform3D
		xf.origin += a * delta_s
		apply_world_xf(int(u), xf)
	sync_inspector_fields()
	info_label.text = "Move %.2f along %s" % [delta_s, String(drag["axis"]).to_upper()]

func update_gizmo_rotate(r: Dictionary) -> void:
	var a: Vector3 = drag["dir"] as Vector3
	var pivot: Vector3 = drag["pivot"] as Vector3
	var p: Variant = Plane(a, a.dot(pivot)).intersects_ray(r["o"] as Vector3, r["d"] as Vector3)
	if p == null:
		return
	var v1: Vector3 = ((p as Vector3) - pivot).normalized()
	var ang: float = (drag["v0"] as Vector3).signed_angle_to(v1, a)
	if snap_grid_on:
		ang = deg_to_rad(snappedf(rad_to_deg(ang), rot_snap))
	var rot: Basis = Basis(a, ang)
	for u: Variant in drag["tops"] as Array:
		var xf: Transform3D = (drag["starts"] as Dictionary)[u] as Transform3D
		xf.basis = (rot * xf.basis).orthonormalized()
		xf.origin = pivot + rot * (xf.origin - pivot)
		apply_world_xf(int(u), xf)
	sync_inspector_fields()
	info_label.text = "Rotate %.0f° about %s" % [rad_to_deg(ang), String(drag["axis"]).to_upper()]

func update_gizmo_scale(r: Dictionary) -> void:
	var a: Vector3 = drag["dir"] as Vector3
	var pivot: Vector3 = drag["pivot"] as Vector3
	var cl: Dictionary = EditorGizmo.closest_on_axis(pivot, a, r["o"] as Vector3, r["d"] as Vector3)
	var s0: float = float(drag["s0"])
	if absf(s0) < 0.05:
		s0 = 0.05
	var f: float = clampf(float(cl["s"]) / s0, 0.05, 20.0)
	if snap_grid_on:
		f = maxf(0.1, snappedf(f, 0.1))
	var uniform: bool = Input.is_key_pressed(KEY_SHIFT) or drag["tops"].size() > 1
	var axis_i: int = EditorGizmo.AXES.find(String(drag["axis"]))
	for u: Variant in drag["tops"] as Array:
		var o: LevelObject = level.find(int(u))
		var def: AssetDef = AssetRegistry.get_def(o.asset_id)
		if def != null and def.kind == "group":
			continue
		var s_start: Vector3 = (drag["scales"] as Dictionary)[u] as Vector3
		var ns: Vector3 = s_start
		if uniform:
			ns = s_start * f
		else:
			ns[axis_i] = s_start[axis_i] * f
		o.scale = ns
		if drag["tops"].size() > 1 and o.parent_uid == 0:
			var st: Transform3D = (drag["starts"] as Dictionary)[u] as Transform3D
			o.position = pivot + (st.origin - pivot) * f
		rebuild_object(int(u))
	sync_inspector_fields()
	info_label.text = "Scale x%.2f" % f

func sync_inspector_fields() -> void:
	if selection.size() == 1:
		var o: LevelObject = level.find(selection[0])
		if o != null:
			inspector.sync_transform(o)

func finish_drag() -> void:
	var was_active: bool = bool(drag.get("active", false))
	drag = {}
	if was_active:
		for u: int in selection:
			if kit_of(u) != null and not aabbs.has(u):
				add_pick(kit_of(u))
	info_label.text = ""

func cancel_drag() -> void:
	if drag.is_empty():
		return
	var active: bool = bool(drag.get("active", false))
	drag = {}
	if active:
		act_undo()          # revert the half-done drag
		LevelSession.editor_redo.clear()
		redo_button.disabled = true

# ================= per-frame =================

func _process(_delta: float) -> void:
	grid.global_position = Vector3(snappedf(cam.pivot.x, 10.0), 0.012, snappedf(cam.pivot.z, 10.0))
	update_gizmo()
	draw_outlines()
	if drag.is_empty() and not cam.fly and not pointer_over_ui():
		var pos: Vector2 = mouse_pos()
		var h: int = 0
		if placing == "" and gizmo_idle_ok():
			var r: Dictionary = ray_from(pos)
			gizmo.set_hover(gizmo.hit_test(r["o"] as Vector3, r["d"] as Vector3) if gizmo.visible else "")
			if gizmo.hover == "":
				h = pick_object(pos)
		hover_uid = h
	else:
		hover_uid = 0

func gizmo_idle_ok() -> bool:
	return drag.is_empty()

func update_gizmo() -> void:
	var show: bool = tool != "select" and not selection.is_empty() and placing == ""
	gizmo.visible = show
	if not show:
		return
	var pivot: Vector3 = selection_pivot()
	var b: Basis = Basis.IDENTITY
	if local_space and selection.size() == 1 and kit_of(selection[0]) != null:
		b = kit_of(selection[0]).global_transform.basis
	gizmo.place(pivot, b, cam.camera)

func draw_outlines() -> void:
	outline_mesh.clear_surfaces()
	if selection.is_empty() and hover_uid == 0:
		return
	outline_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for u: int in selection:
		draw_box(u, Color(0.3, 0.9, 1.0) if u == selection[selection.size() - 1] else Color(0.5, 0.75, 1.0))
	if hover_uid != 0 and not selection.has(hover_uid):
		draw_box(hover_uid, Color(1.0, 1.0, 1.0, 0.45))
	outline_mesh.surface_end()

func draw_box(uid: int, col: Color) -> void:
	var k: ObjectKit = kit_of(uid)
	if k == null or not aabbs.has(uid):
		return
	var bb: AABB = aabbs[uid] as AABB
	var xf: Transform3D = k.global_transform
	var c: Array[Vector3] = []
	for i in 8:
		c.append(xf * bb.get_endpoint(i))
	for e: Array in [[0, 1], [1, 5], [5, 4], [4, 0], [2, 3], [3, 7], [7, 6], [6, 2], [0, 2], [1, 3], [5, 7], [4, 6]]:
		outline_mesh.surface_set_color(col)
		outline_mesh.surface_add_vertex(c[int(e[0])])
		outline_mesh.surface_set_color(col)
		outline_mesh.surface_add_vertex(c[int(e[1])])

# ================= object commands =================

func act_delete() -> void:
	if selection.is_empty() or not drag.is_empty():
		return
	push_undo()
	for u: int in top_level_of(selection):
		level.remove_with_children(u)
	selection = []
	rebuild_all()
	refresh_all()
	say("Deleted.")

func clone_branch(src_uid: int, new_parent: int, offset: Vector3) -> int:
	var src: LevelObject = level.find(src_uid)
	var kids: Array[LevelObject] = level.children_of(src_uid)
	var c: LevelObject = src.copy()
	c.uid = level.next_uid
	level.next_uid += 1
	c.parent_uid = new_parent
	c.position += offset
	level.objects.append(c)
	for k: LevelObject in kids:
		clone_branch(k.uid, c.uid, Vector3.ZERO)
	return c.uid

func act_duplicate() -> void:
	if selection.is_empty():
		return
	push_undo()
	var fresh: Array = []
	for u: int in top_level_of(selection):
		fresh.append(clone_branch(u, level.find(u).parent_uid, Vector3(grid_size, 0.0, grid_size)))
	rebuild_all()
	select_uids(fresh)
	say("Duplicated %d object(s)." % fresh.size())

func act_focus() -> void:
	var have: bool = false
	var bb: AABB = AABB()
	var uids: Array = selection if not selection.is_empty() else map.kits.keys()
	for u: Variant in uids:
		var w: AABB = world_aabb_of(int(u))
		if w.size.length() > 400.0:      # ignore giant ground slabs when framing everything
			continue
		bb = w if not have else bb.merge(w)
		have = true
	if have:
		cam.focus_on(bb)

# Reparent top-level selected objects, keeping their world transforms.
func reparent_objects(uids: Array, target: int, record_undo: bool = true) -> void:
	var tops: Array[int] = top_level_of(uids)
	if record_undo:
		push_undo()
	var parent_xf: Transform3D = Transform3D.IDENTITY if target == 0 else kit_of(target).global_transform
	for u: int in tops:
		if u == target or level.is_descendant(target, u):
			continue
		var o: LevelObject = level.find(u)
		var world: Transform3D = kit_of(u).global_transform
		o.parent_uid = target
		o.set_from_transform(parent_xf.affine_inverse() * world)
	rebuild_all()
	refresh_all()

func act_group() -> void:
	var tops: Array[int] = top_level_of(selection)
	if tops.size() < 1:
		return
	push_undo()
	var g: LevelObject = level.add_object("group", selection_pivot(), {})
	g.object_name = "Group " + str(g.uid)
	rebuild_all()
	reparent_objects(tops, g.uid, false)
	select_uids([g.uid])
	say("Grouped %d object(s)." % tops.size())

func act_ungroup() -> void:
	var groups: Array[int] = []
	for u: int in selection:
		var o: LevelObject = level.find(u)
		if o != null and o.asset_id == "group":
			groups.append(u)
	if groups.is_empty():
		return
	push_undo()
	var released: Array = []
	for g: int in groups:
		var go: LevelObject = level.find(g)
		for c: LevelObject in level.children_of(g):
			var world: Transform3D = kit_of(c.uid).global_transform
			var parent_xf: Transform3D = Transform3D.IDENTITY if go.parent_uid == 0 else kit_of(go.parent_uid).global_transform
			c.parent_uid = go.parent_uid
			c.set_from_transform(parent_xf.affine_inverse() * world)
			released.append(c.uid)
		level.objects.erase(go)
	rebuild_all()
	select_uids(released)
	say("Ungrouped.")

# ================= inspector / hierarchy callbacks =================

func _on_transform_edited(uid: int, pos: Vector3, rot: Vector3, scl: Vector3) -> void:
	var o: LevelObject = level.find(uid)
	if o == null:
		return
	push_undo("xf%d" % uid)
	var scale_changed: bool = not o.scale.is_equal_approx(scl)
	o.position = pos
	o.rotation_deg = rot
	o.scale = scl
	if scale_changed:
		rebuild_object(uid)
	else:
		kit_of(uid).transform = o.make_transform()

func _on_prop_edited(uid: int, key: String, value: Variant) -> void:
	var o: LevelObject = level.find(uid)
	if o == null:
		return
	push_undo("p%d_%s" % [uid, key])
	o.props[key] = value
	rebuild_object(uid)

func _on_name_edited(uid: int, text: String) -> void:
	var o: LevelObject = level.find(uid)
	if o == null:
		return
	push_undo("n%d" % uid)
	o.object_name = text
	hierarchy.refresh(level, selection)

func _on_setting_edited(key: String, value: Variant) -> void:
	push_undo("s_" + key)
	if key == "level_name":
		level.level_name = String(value)
	else:
		level.settings[key] = value
	if key == "environment":
		rebuild_environment()
	update_title()

# ================= file operations =================

func guard_unsaved(next: Callable) -> void:
	if not dirty:
		next.call()
		return
	_pending = next
	dlg_unsaved.dialog_text = "'%s' has unsaved changes." % level.level_name
	dlg_unsaved.popup_centered()

func act_new() -> void:
	guard_unsaved(func() -> void:
		level = LevelData.new_template()
		level_path = ""
		dirty = false
		LevelSession.editor_undo = []
		LevelSession.editor_redo = []
		selection = []
		after_data_swap()
		dirty = false
		update_title()
		cam.pivot = Vector3(0.0, 1.0, 6.0)
		cam.distance = 28.0
		cam.apply()
		say("New level."))

func act_open() -> void:
	guard_unsaved(show_open_dialog)

func show_open_dialog() -> void:
	dlg_open_list.clear()
	for e: Dictionary in LevelSession.list_levels():
		var idx: int = dlg_open_list.add_item(("[built-in] " if bool(e["builtin"]) else "") + String(e["name"]))
		dlg_open_list.set_item_metadata(idx, String(e["path"]))
	if dlg_open_list.item_count == 0:
		dlg_open_list.add_item("(no saved levels yet)")
		dlg_open_list.set_item_disabled(0, true)
	dlg_open.popup_centered()

func do_open(path: String) -> void:
	var d: LevelData = LevelSession.load_level(path)
	if d == null:
		message("Could not open this level file:\n" + path)
		return
	level = d
	level_path = path if path.begins_with("user://") else ""
	LevelSession.editor_undo = []
	LevelSession.editor_redo = []
	selection = []
	after_data_swap()
	dirty = false
	update_title()
	act_focus()
	say("Opened %s." % d.level_name)

func act_save() -> void:
	if level_path == "":
		act_save_as()
	else:
		do_save(level_path)

func act_save_as() -> void:
	dlg_saveas_edit.text = level.level_name
	dlg_saveas.popup_centered()
	dlg_saveas_edit.grab_focus()
	dlg_saveas_edit.select_all()

func _on_saveas_confirmed() -> void:
	var nm: String = dlg_saveas_edit.text.strip_edges()
	if nm.is_empty():
		return
	var path: String = LevelSession.path_for_name(nm)
	level.level_name = nm
	if FileAccess.file_exists(path) and path != level_path:
		_pending_path = path
		dlg_overwrite.dialog_text = "A level named '%s' already exists. Overwrite it?" % nm
		dlg_overwrite.popup_centered()
		return
	do_save(path)

func do_save(path: String) -> void:
	var err: int = LevelSession.save_level(level, path)
	if err != OK:
		message("Saving failed (error %d):\n%s" % [err, path])
		return
	level_path = path
	dirty = false
	update_title()
	say("Saved to %s" % path)

func act_exit() -> void:
	guard_unsaved(func() -> void:
		LevelSession.reset_editor()
		LevelSession.clear_play()
		get_tree().change_scene_to_file("res://scenes/StartScreen.tscn"))

# ================= validation / playtest =================

func run_validation() -> Array[Dictionary]:
	var issues: Array[Dictionary] = LevelValidator.validate(level, map)
	var errs: int = LevelValidator.count(issues, "error")
	var warns: int = LevelValidator.count(issues, "warning")
	say("Validation: %d error(s), %d warning(s)." % [errs, warns])
	return issues

func show_report(issues: Array[Dictionary], header: String) -> void:
	var t: String = header + "\n\n"
	if issues.is_empty():
		t += "[color=#6EE7A0]No problems found.[/color]"
	for i: Dictionary in issues:
		var is_err: bool = String(i["level"]) == "error"
		t += "[color=%s]%s[/color]  %s\n" % ["#FF6B6B" if is_err else "#FFC857", "ERROR  " if is_err else "WARNING", String(i["msg"])]
	dlg_report_text.text = t
	dlg_report.popup_centered()
	for i: Dictionary in issues:
		if not (i["uids"] as Array).is_empty():
			select_uids(i["uids"] as Array)
			break

func act_validate() -> void:
	show_report(run_validation(), "Level validation")

func act_play() -> void:
	if not drag.is_empty():
		return
	await get_tree().physics_frame      # make sure freshly built bodies are in the physics space
	await get_tree().physics_frame
	var issues: Array[Dictionary] = run_validation()
	if LevelValidator.count(issues, "error") > 0:
		show_report(issues, "Fix these errors before playtesting:")
		return
	if LevelValidator.count(issues, "warning") > 0:
		say("Playtesting with %d warning(s) (use Validate to see them)." % LevelValidator.count(issues, "warning"))
	LevelSession.editor_level = level
	LevelSession.editor_path = level_path
	LevelSession.editor_dirty = dirty
	LevelSession.editor_cam = cam.state()
	LevelSession.level = level.snapshot()
	LevelSession.level_path = level_path
	LevelSession.playtest = true
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

# ================= UI =================

func say(text: String) -> void:
	if status_label != null:
		status_label.text = text

func message(text: String) -> void:
	dlg_message.dialog_text = text
	dlg_message.popup_centered()

func update_title() -> void:
	if title_label != null:
		title_label.text = "%s%s" % [level.level_name, "  *" if dirty else ""]

func make_button(text: String, tip: String, cb: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.pressed.connect(cb)
	b.focus_mode = Control.FOCUS_NONE
	return b

func make_panel(width: float) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.custom_minimum_size = Vector2(width, 0.0)
	return p

func build_ui() -> void:
	ui_layer = CanvasLayer.new()
	add_child(ui_layer)
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th: Theme = MenuTheme.make()
	th.default_font_size = 14
	ui_root.theme = th
	ui_layer.add_child(ui_root)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 0)
	ui_root.add_child(vb)

	# ---- toolbar ----
	var top: PanelContainer = PanelContainer.new()
	vb.add_child(top)
	var tb: HFlowContainer = HFlowContainer.new()      # wraps to a second row on narrow windows
	tb.add_theme_constant_override("h_separation", 6)
	tb.add_theme_constant_override("v_separation", 4)
	top.add_child(tb)
	var file: MenuButton = MenuButton.new()
	file.text = "FILE"
	file.focus_mode = Control.FOCUS_NONE
	var pm: PopupMenu = file.get_popup()
	for item: Array in [["New level", 0], ["Open...", 1], ["Save", 2], ["Save as...", 3], ["Validate", 4], ["Exit to menu", 5]]:
		pm.add_item(String(item[0]), int(item[1]))
	pm.id_pressed.connect(_on_file_menu)
	tb.add_child(file)
	var play: Button = make_button("PLAY  (F5)", "Playtest this level", act_play)
	play.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))
	tb.add_child(play)
	tb.add_child(make_button("Validate", "Check the level for problems", act_validate))
	title_label = Label.new()
	title_label.add_theme_color_override("font_color", MenuTheme.AMBER)
	tb.add_child(title_label)
	tb.add_child(VSeparator.new())
	undo_button = make_button("Undo", "Ctrl+Z", act_undo)
	redo_button = make_button("Redo", "Ctrl+Y", act_redo)
	tb.add_child(undo_button)
	tb.add_child(redo_button)
	tb.add_child(VSeparator.new())
	for t: Array in [["select", "Select (Q)"], ["move", "Move (W)"], ["rotate", "Rotate (E)"], ["scale", "Scale (R)"]]:
		var b: Button = Button.new()
		b.text = String(t[1]).split(" (")[0]
		b.tooltip_text = String(t[1])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(set_tool.bind(String(t[0])))
		tb.add_child(b)
		tool_buttons[String(t[0])] = b
	(tool_buttons["select"] as Button).set_pressed_no_signal(true)
	tb.add_child(VSeparator.new())
	snap_check = CheckButton.new()
	snap_check.text = "Snap"
	snap_check.tooltip_text = "Grid + rotation snapping (G)"
	snap_check.button_pressed = true
	snap_check.focus_mode = Control.FOCUS_NONE
	snap_check.toggled.connect(func(on: bool) -> void: snap_grid_on = on)
	tb.add_child(snap_check)
	var grid_opt: OptionButton = OptionButton.new()
	for g: float in GRID_SIZES:
		grid_opt.add_item("%s m" % str(g))
	grid_opt.select(GRID_SIZES.find(grid_size))
	grid_opt.focus_mode = Control.FOCUS_NONE
	grid_opt.item_selected.connect(func(i: int) -> void:
		grid_size = GRID_SIZES[i]
		grid_mat.set_shader_parameter("cell", grid_size))
	tb.add_child(grid_opt)
	var rot_opt: OptionButton = OptionButton.new()
	for r: float in ROT_SNAPS:
		rot_opt.add_item("%d°" % int(r))
	rot_opt.select(ROT_SNAPS.find(rot_snap))
	rot_opt.focus_mode = Control.FOCUS_NONE
	rot_opt.item_selected.connect(func(i: int) -> void: rot_snap = ROT_SNAPS[i])
	tb.add_child(rot_opt)
	surface_check = CheckButton.new()
	surface_check.text = "Surface"
	surface_check.tooltip_text = "Surface snapping: dragged objects land on whatever is under the cursor"
	surface_check.focus_mode = Control.FOCUS_NONE
	surface_check.toggled.connect(func(on: bool) -> void: snap_surface = on)
	tb.add_child(surface_check)
	space_button = make_button("Local", "Gizmo space: local / world", func() -> void:
		local_space = not local_space
		space_button.text = "Local" if local_space else "World")
	tb.add_child(space_button)
	bright_check = CheckButton.new()
	bright_check.text = "Bright"
	bright_check.tooltip_text = "Bright editing light. Turn off to preview the level's real lighting."
	bright_check.button_pressed = true
	bright_check.focus_mode = Control.FOCUS_NONE
	bright_check.toggled.connect(func(on: bool) -> void:
		bright_view = on
		rebuild_environment())
	tb.add_child(bright_check)

	# ---- middle: asset browser | viewport | hierarchy + inspector ----
	var mid: HBoxContainer = HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_theme_constant_override("separation", 0)
	vb.add_child(mid)
	var left: PanelContainer = make_panel(228.0)
	mid.add_child(left)
	var lm: MarginContainer = MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		lm.add_theme_constant_override(side, 8)
	left.add_child(lm)
	browser = AssetBrowser.new()
	browser.asset_chosen.connect(start_placing)
	lm.add_child(browser)
	var gap: Control = Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(gap)
	var right: PanelContainer = make_panel(300.0)
	mid.add_child(right)
	var rm: MarginContainer = MarginContainer.new()
	for side2: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		rm.add_theme_constant_override(side2, 8)
	right.add_child(rm)
	var split: VSplitContainer = VSplitContainer.new()
	rm.add_child(split)
	hierarchy = HierarchyPanel.new()
	hierarchy.custom_minimum_size = Vector2(0.0, 230.0)
	hierarchy.selection_changed.connect(func(u: Array) -> void: select_uids(u))
	hierarchy.reparent_requested.connect(func(u: Array, p: int) -> void: reparent_objects(u, p))
	hierarchy.focus_requested.connect(func(u: int) -> void:
		select_uids([u])
		act_focus())
	split.add_child(hierarchy)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0.0, 200.0)
	split.add_child(scroll)
	inspector = InspectorPanel.new()
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector.transform_edited.connect(_on_transform_edited)
	inspector.prop_edited.connect(_on_prop_edited)
	inspector.name_edited.connect(_on_name_edited)
	inspector.setting_edited.connect(_on_setting_edited)
	scroll.add_child(inspector)

	# ---- status bar ----
	var bottom: PanelContainer = PanelContainer.new()
	vb.add_child(bottom)
	var sb: HBoxContainer = HBoxContainer.new()
	bottom.add_child(sb)
	status_label = Label.new()
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.clip_text = true
	sb.add_child(status_label)
	info_label = Label.new()
	info_label.modulate = Color(0.6, 0.9, 1.0)
	sb.add_child(info_label)

	# ---- dialogs ----
	dlg_open = ConfirmationDialog.new()
	dlg_open.title = "Open Level"
	dlg_open.ok_button_text = "Open"
	dlg_open_list = ItemList.new()
	dlg_open_list.custom_minimum_size = Vector2(380.0, 220.0)
	dlg_open_list.item_activated.connect(func(_i: int) -> void: dlg_open.get_ok_button().emit_signal("pressed"))
	dlg_open.add_child(dlg_open_list)
	dlg_open.confirmed.connect(func() -> void:
		var sel: PackedInt32Array = dlg_open_list.get_selected_items()
		if not sel.is_empty() and dlg_open_list.get_item_metadata(sel[0]) != null:
			do_open(String(dlg_open_list.get_item_metadata(sel[0]))))
	ui_root.add_child(dlg_open)

	dlg_saveas = ConfirmationDialog.new()
	dlg_saveas.title = "Save Level As"
	dlg_saveas.ok_button_text = "Save"
	dlg_saveas_edit = LineEdit.new()
	dlg_saveas_edit.custom_minimum_size = Vector2(320.0, 0.0)
	dlg_saveas_edit.text_submitted.connect(func(_t: String) -> void:
		dlg_saveas.hide()
		_on_saveas_confirmed())
	dlg_saveas.add_child(dlg_saveas_edit)
	dlg_saveas.confirmed.connect(_on_saveas_confirmed)
	ui_root.add_child(dlg_saveas)

	dlg_overwrite = ConfirmationDialog.new()
	dlg_overwrite.title = "Overwrite?"
	dlg_overwrite.ok_button_text = "Overwrite"
	dlg_overwrite.confirmed.connect(func() -> void: do_save(_pending_path))
	ui_root.add_child(dlg_overwrite)

	dlg_unsaved = ConfirmationDialog.new()
	dlg_unsaved.title = "Unsaved changes"
	dlg_unsaved.ok_button_text = "Save"
	dlg_unsaved.cancel_button_text = "Cancel"
	dlg_unsaved.add_button("Discard", true, "discard")
	dlg_unsaved.confirmed.connect(func() -> void:
		var next: Callable = _pending
		if level_path == "":
			# Save As, then continue once it has been written
			_pending = next
			act_save_as()
			dlg_saveas.confirmed.connect(func() -> void:
				if not dirty and _pending.is_valid():
					_pending.call(), CONNECT_ONE_SHOT)
		else:
			do_save(level_path)
			if not dirty:
				next.call()
	)
	dlg_unsaved.custom_action.connect(func(action: StringName) -> void:
		if action == &"discard":
			dlg_unsaved.hide()
			dirty = false
			if _pending.is_valid():
				_pending.call())
	ui_root.add_child(dlg_unsaved)

	dlg_report = AcceptDialog.new()
	dlg_report.title = "Level check"
	dlg_report.min_size = Vector2i(560, 320)
	dlg_report_text = RichTextLabel.new()
	dlg_report_text.bbcode_enabled = true
	dlg_report_text.custom_minimum_size = Vector2(540.0, 280.0)
	dlg_report.add_child(dlg_report_text)
	ui_root.add_child(dlg_report)

	dlg_message = AcceptDialog.new()
	dlg_message.title = "Level editor"
	ui_root.add_child(dlg_message)
