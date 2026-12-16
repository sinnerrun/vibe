class_name GameOverUI
extends CanvasLayer
# Death screen: run summary + the shared ShopPanel + restart / main menu.
# process_mode is WHEN_PAUSED so the buttons keep working while paused.

var stats: RunStats
var root: Control
var summary_label: Label
var shop: ShopPanel

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	build_ui()
	root.visible = false
	call_deferred("bind_stats")

func bind_stats() -> void:
	stats = get_tree().get_first_node_in_group("run_stats") as RunStats
	if stats != null:
		stats.died.connect(_on_died)

func make_label(text: String, size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.modulate = color
	return l

func build_ui() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.0, 0.03, 0.84)
	root.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 20)
	panel.add_child(margin)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)

	var title: Label = make_label("YOU DIED" + ("   (playtest: nothing saved)" if LevelSession.playtest else ""), 40, Color(0.95, 0.2, 0.25))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	summary_label = make_label("", 18, Color(1, 1, 1))
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(summary_label)

	box.add_child(HSeparator.new())
	shop = ShopPanel.new()
	box.add_child(shop)

	box.add_child(HSeparator.new())
	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)
	var restart: Button = Button.new()
	restart.text = "START NEW RUN"
	restart.custom_minimum_size = Vector2(0.0, 46.0)
	restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart.add_theme_font_size_override("font_size", 22)
	restart.pressed.connect(_on_restart_pressed)
	buttons.add_child(restart)
	var menu: Button = Button.new()
	menu.text = "BACK TO EDITOR" if LevelSession.playtest else "MAIN MENU"
	menu.custom_minimum_size = Vector2(200.0, 46.0)
	menu.add_theme_font_size_override("font_size", 22)
	menu.pressed.connect(_on_menu_pressed)
	buttons.add_child(menu)

func _on_died() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var total: int = int(stats.run_time)
	summary_label.text = "Time Survived  %02d:%02d      Kills  %d      Level  %d      Essence Earned  +%d" % [
		floori(total / 60.0), total % 60, stats.kills, stats.level, stats.essence_earned]
	if not stats.new_skins.is_empty():
		var names: Array[String] = []
		for sid: String in stats.new_skins:
			names.append(String((Weapons.SKINS[sid] as Dictionary)["name"]))
		summary_label.text += "\nSKIN UNLOCKED: %s" % ", ".join(names)
	root.visible = true
	shop.refresh_shop()

func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_menu_pressed() -> void:
	get_tree().paused = false
	if LevelSession.playtest:
		get_tree().change_scene_to_file("res://scenes/LevelEditor.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/StartScreen.tscn")
