class_name OptionsPanel
extends HBoxContainer
# Options: mouse sensitivity, FOV, fullscreen, and the crosshair maker with a live preview.
# Every control writes straight to SaveManager.settings (the HUD, the player and the preview
# all listen to settings_changed), so changes apply instantly and persist.

const PRESETS: Array = [
	["Crisp White", "F2F4F8"], ["Cyan", "38E8FF"], ["Sodium Amber", "E89B3C"],
	["Toxic Green", "4ADE80"], ["Crimson", "EF4444"]]

var preview: CrosshairView
var picker: ColorPickerButton
var mode_button: OptionButton
var outline_check: CheckButton
var fullscreen_check: CheckButton
var sliders: Dictionary = {}     # key -> HSlider
var value_labels: Dictionary = {}
var _syncing: bool = false

func _ready() -> void:
	add_theme_constant_override("separation", 28)
	build()
	sync_from_settings()

func make_label(text: String, size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.modulate = color
	return l

func add_slider(parent: Control, title: String, key: String, lo: float, hi: float, step: float) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var name_label: Label = make_label(title, 16, Color(1, 1, 1))
	name_label.custom_minimum_size = Vector2(150.0, 0.0)
	row.add_child(name_label)
	var slider: HSlider = HSlider.new()
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.custom_minimum_size = Vector2(230.0, 0.0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_slider.bind(key))
	slider.drag_ended.connect(_on_drag_ended)
	row.add_child(slider)
	var value_label: Label = make_label("", 16, Color(0.4, 0.95, 1.0))
	value_label.custom_minimum_size = Vector2(60.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	parent.add_child(row)
	sliders[key] = slider
	value_labels[key] = value_label

func build() -> void:
	var left: VBoxContainer = VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	add_child(left)
	left.add_child(make_label("GAMEPLAY", 22, Color(1.0, 0.85, 0.3)))
	add_slider(left, "Mouse Sensitivity", "mouse_sens", 0.05, 1.5, 0.01)
	add_slider(left, "Field of View", "fov", 75.0, 110.0, 1.0)
	fullscreen_check = CheckButton.new()
	fullscreen_check.text = "Fullscreen  (F11)"
	fullscreen_check.toggled.connect(_on_fullscreen)
	left.add_child(fullscreen_check)

	left.add_child(HSeparator.new())
	left.add_child(make_label("CROSSHAIR", 22, Color(1.0, 0.85, 0.3)))
	var mode_row: HBoxContainer = HBoxContainer.new()
	var mode_label: Label = make_label("Mode", 16, Color(1, 1, 1))
	mode_label.custom_minimum_size = Vector2(150.0, 0.0)
	mode_row.add_child(mode_label)
	mode_button = OptionButton.new()
	mode_button.add_item("Adaptive  (blooms with movement / spread)")
	mode_button.add_item("Static  (fixed gap)")
	mode_button.item_selected.connect(_on_mode)
	mode_row.add_child(mode_button)
	left.add_child(mode_row)
	add_slider(left, "Length", "cross_length", 4.0, 24.0, 1.0)
	add_slider(left, "Thickness", "cross_thickness", 1.0, 6.0, 1.0)
	add_slider(left, "Center Gap", "cross_gap", 0.0, 18.0, 1.0)
	outline_check = CheckButton.new()
	outline_check.text = "Outline (1 px dark border)"
	outline_check.toggled.connect(_on_outline)
	left.add_child(outline_check)

	var color_row: HBoxContainer = HBoxContainer.new()
	color_row.add_theme_constant_override("separation", 6)
	var color_label: Label = make_label("Color", 16, Color(1, 1, 1))
	color_label.custom_minimum_size = Vector2(150.0, 0.0)
	color_row.add_child(color_label)
	for p: Array in PRESETS:
		var b: Button = Button.new()
		b.custom_minimum_size = Vector2(30.0, 30.0)
		b.tooltip_text = String(p[0])
		var sb: StyleBoxFlat = StyleBoxFlat.new()
		sb.bg_color = Color.html(String(p[1]))
		sb.set_border_width_all(2)
		sb.border_color = Color(0.0, 0.0, 0.0, 0.8)
		for state: String in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, sb)
		b.pressed.connect(_on_preset.bind(String(p[1])))
		color_row.add_child(b)
	picker = ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(64.0, 30.0)
	picker.edit_alpha = false
	picker.color_changed.connect(_on_picker)
	color_row.add_child(picker)
	left.add_child(color_row)

	# Live preview on a dark courtyard-coloured swatch
	var right: VBoxContainer = VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	add_child(right)
	right.add_child(make_label("PREVIEW", 22, Color(0.6, 0.9, 1.0)))
	var swatch: Panel = Panel.new()
	swatch.custom_minimum_size = Vector2(260.0, 200.0)
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.115, 0.15)
	bg.border_color = Color(0.91, 0.61, 0.24, 0.5)
	bg.set_border_width_all(2)
	swatch.add_theme_stylebox_override("panel", bg)
	right.add_child(swatch)
	# a faint amber lamp pool and a dark strip of asphalt so the preview reads against real tones
	var pool: ColorRect = ColorRect.new()
	pool.color = Color(0.91, 0.61, 0.24, 0.12)
	pool.position = Vector2(60.0, 40.0)
	pool.size = Vector2(140.0, 120.0)
	pool.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swatch.add_child(pool)
	var ground: ColorRect = ColorRect.new()
	ground.color = Color(0.07, 0.075, 0.085)
	ground.position = Vector2(2.0, 140.0)
	ground.size = Vector2(256.0, 58.0)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	swatch.add_child(ground)
	preview = CrosshairView.new()
	preview.animated_preview = true
	preview.position = Vector2(130.0, 100.0)
	swatch.add_child(preview)
	var note: Label = make_label("Adaptive bloom is simulated here.", 13, Color(0.7, 0.7, 0.75))
	right.add_child(note)

func sync_from_settings() -> void:
	_syncing = true
	for key: String in sliders.keys():
		var slider: HSlider = sliders[key] as HSlider
		slider.value = float(SaveManager.get_setting(key))
		update_value_label(key)
	fullscreen_check.button_pressed = bool(SaveManager.get_setting("fullscreen"))
	outline_check.button_pressed = bool(SaveManager.get_setting("cross_outline"))
	mode_button.select(1 if String(SaveManager.get_setting("cross_mode")) == "static" else 0)
	picker.color = SaveManager.crosshair_color()
	_syncing = false
	preview.queue_redraw()

func update_value_label(key: String) -> void:
	var v: float = float(SaveManager.get_setting(key))
	var l: Label = value_labels[key] as Label
	if key == "mouse_sens":
		l.text = "%.2f" % v
	elif key == "fov":
		l.text = "%d°" % int(v)
	else:
		l.text = "%d px" % int(v)

func _on_slider(v: float, key: String) -> void:
	if _syncing:
		return
	SaveManager.set_setting(key, v, false)
	update_value_label(key)
	SaveManager.settings_changed.emit()

func _on_drag_ended(_changed: bool) -> void:
	SaveManager.save_data()

func _on_fullscreen(on: bool) -> void:
	if _syncing:
		return
	SaveManager.set_setting("fullscreen", on)
	SaveManager.apply_window()

func _on_mode(idx: int) -> void:
	if _syncing:
		return
	SaveManager.set_setting("cross_mode", "static" if idx == 1 else "adaptive")

func _on_outline(on: bool) -> void:
	if _syncing:
		return
	SaveManager.set_setting("cross_outline", on)

func _on_preset(hex: String) -> void:
	SaveManager.set_setting("cross_color", hex)
	_syncing = true
	picker.color = SaveManager.crosshair_color()
	_syncing = false

func _on_picker(c: Color) -> void:
	if _syncing:
		return
	SaveManager.set_setting("cross_color", c.to_html(false))
