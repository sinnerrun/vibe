class_name InspectorPanel
extends VBoxContainer
# Property editor. Shows level settings when nothing is selected, the transform + every property
# of the asset's schema for one object, and a summary for several. It only reports edits through
# signals: the editor owns undo, the data and the rebuild.

signal transform_edited(uid: int, pos: Vector3, rot: Vector3, scl: Vector3)
signal prop_edited(uid: int, key: String, value: Variant)
signal name_edited(uid: int, text: String)
signal setting_edited(key: String, value: Variant)

var _uid: int = 0
var _syncing: bool = false
var _pos: Array[SpinBox] = []
var _rot: Array[SpinBox] = []
var _scl: Array[SpinBox] = []

func _ready() -> void:
	add_theme_constant_override("separation", 6)

func clear_ui() -> void:
	for c: Node in get_children():
		remove_child(c)
		c.queue_free()
	_pos.clear()
	_rot.clear()
	_scl.clear()

func heading(text: String) -> void:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	l.modulate = Color("E89B3C")
	add_child(l)

func row(label_text: String, control: Control) -> void:
	var h: HBoxContainer = HBoxContainer.new()
	var l: Label = Label.new()
	l.text = label_text
	l.custom_minimum_size = Vector2(112.0, 0.0)
	l.add_theme_font_size_override("font_size", 13)
	l.clip_text = true
	h.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)
	add_child(h)

func spin(value: float, lo: float, hi: float, step: float) -> SpinBox:
	var s: SpinBox = SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.allow_greater = true
	s.allow_lesser = lo < 0.0
	s.custom_minimum_size = Vector2(60.0, 0.0)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s

func vec_row(label_text: String, v: Vector3, lo: float, hi: float, step: float, boxes: Array[SpinBox], cb: Callable) -> void:
	var h: HBoxContainer = HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	for i in 3:
		var s: SpinBox = spin(v[i], lo, hi, step)
		s.value_changed.connect(cb)
		boxes.append(s)
		h.add_child(s)
	row(label_text, h)

func show_level(level: LevelData) -> void:
	_uid = 0
	clear_ui()
	heading("LEVEL")
	var name_edit: LineEdit = LineEdit.new()
	name_edit.text = level.level_name
	name_edit.text_changed.connect(func(t: String) -> void: setting_edited.emit("level_name", t))
	row("Name", name_edit)
	var env: OptionButton = OptionButton.new()
	var presets: Array = Main.PRESETS.keys()
	for p: Variant in presets:
		env.add_item(String(p).capitalize())
	env.select(maxi(0, presets.find(String(level.get_setting("environment")))))
	env.item_selected.connect(func(i: int) -> void: setting_edited.emit("environment", String(presets[i])))
	row("Environment", env)
	var horde: CheckBox = CheckBox.new()
	horde.button_pressed = bool(level.get_setting("horde_director"))
	horde.text = "Endless horde"
	horde.toggled.connect(func(b: bool) -> void: setting_edited.emit("horde_director", b))
	row("Horde director", horde)
	var cap: SpinBox = spin(float(level.get_setting("director_max_alive")), 1.0, 80.0, 1.0)
	cap.value_changed.connect(func(v: float) -> void: setting_edited.emit("director_max_alive", int(v)))
	row("Max alive", cap)
	var info: Label = Label.new()
	info.text = "The horde director spawns waves at\nHorde Spawn Points. Turn it off to rely\non placed enemies and encounter\nspawners only."
	info.add_theme_font_size_override("font_size", 12)
	info.modulate = Color(0.7, 0.7, 0.75)
	add_child(info)

func show_multi(count: int) -> void:
	_uid = 0
	clear_ui()
	heading("%d OBJECTS" % count)
	var l: Label = Label.new()
	l.text = "Move / rotate / scale act on the\nwhole selection around its centre.\nCtrl+D duplicates, Del deletes,\nCtrl+G groups."
	l.add_theme_font_size_override("font_size", 12)
	l.modulate = Color(0.7, 0.7, 0.75)
	add_child(l)

func show_object(obj: LevelObject) -> void:
	_uid = obj.uid
	clear_ui()
	var def: AssetDef = AssetRegistry.get_def(obj.asset_id)
	heading((def.label if def != null else "MISSING ASSET").to_upper())
	var name_edit: LineEdit = LineEdit.new()
	name_edit.text = obj.object_name
	name_edit.text_changed.connect(func(t: String) -> void: name_edited.emit(_uid, t))
	row("Name", name_edit)
	var id_label: Label = Label.new()
	id_label.text = obj.asset_id
	id_label.modulate = Color(0.6, 0.6, 0.65)
	row("Asset id", id_label)
	var emit_t: Callable = func(_v: float) -> void:
		if not _syncing:
			transform_edited.emit(_uid, Vector3(_pos[0].value, _pos[1].value, _pos[2].value), Vector3(_rot[0].value, _rot[1].value, _rot[2].value), Vector3(_scl[0].value, _scl[1].value, _scl[2].value))
	vec_row("Position", obj.position, -100000.0, 100000.0, 0.05, _pos, emit_t)
	vec_row("Rotation", obj.rotation_deg, -360.0, 360.0, 1.0, _rot, emit_t)
	vec_row("Scale", obj.scale, 0.05, 1000.0, 0.05, _scl, emit_t)
	if def == null:
		return
	if not def.schema.is_empty():
		heading("PROPERTIES")
	var merged: Dictionary = def.merged_props(obj.props)
	for s: Dictionary in def.schema:
		add_prop(String(s["key"]), s, merged[String(s["key"])])

func add_prop(key: String, s: Dictionary, value: Variant) -> void:
	var label_text: String = String(s["label"])
	match String(s["type"]):
		"float", "int":
			var is_int: bool = String(s["type"]) == "int"
			var sb: SpinBox = spin(float(value), float(s["min"]), float(s["max"]), float(s["step"]))
			sb.allow_greater = false
			sb.value_changed.connect(func(v: float) -> void:
				if not _syncing:
					prop_edited.emit(_uid, key, int(v) if is_int else v))
			row(label_text, sb)
		"bool":
			var cb: CheckBox = CheckBox.new()
			cb.button_pressed = bool(value)
			cb.toggled.connect(func(b: bool) -> void: prop_edited.emit(_uid, key, b))
			row(label_text, cb)
		"enum":
			var ob: OptionButton = OptionButton.new()
			var opts: Array = s["options"] as Array
			for o: Variant in opts:
				ob.add_item(String(o))
			ob.select(maxi(0, opts.find(String(value))))
			ob.item_selected.connect(func(i: int) -> void: prop_edited.emit(_uid, key, String(opts[i])))
			row(label_text, ob)
		"color":
			var cp: ColorPickerButton = ColorPickerButton.new()
			cp.color = value as Color
			cp.custom_minimum_size = Vector2(60.0, 24.0)
			cp.color_changed.connect(func(c: Color) -> void: prop_edited.emit(_uid, key, c))
			row(label_text, cp)
		"string":
			var le: LineEdit = LineEdit.new()
			le.text = String(value)
			le.text_changed.connect(func(t: String) -> void: prop_edited.emit(_uid, key, t))
			row(label_text, le)
		"vec3":
			var boxes: Array[SpinBox] = []
			var cb3: Callable = func(_v: float) -> void:
				if not _syncing:
					prop_edited.emit(_uid, key, Vector3(boxes[0].value, boxes[1].value, boxes[2].value))
			vec_row(label_text, value as Vector3, float(s.get("min", 0.0)), float(s.get("max", 500.0)), float(s.get("step", 0.05)), boxes, cb3)

# Refresh the transform fields in place (during gizmo drags) without rebuilding the panel.
func sync_transform(obj: LevelObject) -> void:
	if _uid != obj.uid or _pos.is_empty():
		return
	_syncing = true
	for i in 3:
		_pos[i].value = obj.position[i]
		_rot[i].value = obj.rotation_deg[i]
		_scl[i].value = obj.scale[i]
	_syncing = false
