class_name GameOverUI
extends CanvasLayer
# Death screen: run summary + meta shop + restart. process_mode is WHEN_PAUSED so the
# buttons keep working while the tree is paused.

var stats: RunStats
var root: Control
var summary_label: Label
var bank_label: Label
var rows: Dictionary = {}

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
	dim.color = Color(0.02, 0.0, 0.03, 0.82)
	root.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(620.0, 0.0)
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 22)
	panel.add_child(margin)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	var title: Label = make_label("YOU DIED", 44, Color(0.95, 0.2, 0.25))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	summary_label = make_label("", 20, Color(1, 1, 1))
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(summary_label)

	box.add_child(HSeparator.new())
	bank_label = make_label("", 24, Color(0.4, 0.95, 1.0))
	bank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(bank_label)

	for id: String in SaveManager.UPGRADE_IDS:
		var row: HBoxContainer = HBoxContainer.new()
		var label: Label = make_label("", 18, Color(1, 1, 1))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var button: Button = Button.new()
		button.custom_minimum_size = Vector2(130.0, 0.0)
		button.pressed.connect(_on_buy_pressed.bind(id))
		row.add_child(label)
		row.add_child(button)
		box.add_child(row)
		rows[id] = {"label": label, "button": button}

	box.add_child(HSeparator.new())
	var restart: Button = Button.new()
	restart.text = "START NEW RUN"
	restart.custom_minimum_size = Vector2(0.0, 48.0)
	restart.add_theme_font_size_override("font_size", 22)
	restart.pressed.connect(_on_restart_pressed)
	box.add_child(restart)

func _on_died() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var total: int = int(stats.run_time)
	summary_label.text = "Time Survived  %02d:%02d\nKills  %d     Level  %d     Essence Earned  +%d" % [
		floori(total / 60.0), total % 60, stats.kills, stats.level, stats.essence_earned]
	root.visible = true
	refresh_shop()

func refresh_shop() -> void:
	bank_label.text = "Soul Essence: %d" % SaveManager.soul_essence
	for id: String in SaveManager.UPGRADE_IDS:
		var row: Dictionary = rows[id]
		var label: Label = row["label"] as Label
		var button: Button = row["button"] as Button
		label.text = "%s  [%d/%d]   %s" % [
			SaveManager.UPGRADE_NAMES[id], SaveManager.get_rank(id),
			int(SaveManager.MAX_RANKS[id]), SaveManager.UPGRADE_DESCS[id]]
		if SaveManager.is_maxed(id):
			button.text = "MAXED"
			button.disabled = true
		else:
			var cost: int = SaveManager.cost_for(id)
			button.text = "Buy (%d)" % cost
			button.disabled = SaveManager.soul_essence < cost

func _on_buy_pressed(id: String) -> void:
	SaveManager.try_buy(id)
	refresh_shop()

func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
