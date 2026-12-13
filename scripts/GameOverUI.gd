class_name GameOverUI
extends CanvasLayer
# Death screen: run summary + meta shop (abilities on the left, stat upgrades on the right)
# + restart. process_mode is WHEN_PAUSED so the buttons keep working while paused.

var stats: RunStats
var root: Control
var summary_label: Label
var bank_label: Label
var ability_rows: Dictionary = {}
var upgrade_rows: Dictionary = {}
var weapon_rows: Dictionary = {}
var skin_rows: Dictionary = {}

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

# One shop row: description label on the left, buy button on the right.
func make_row(parent: Control, callback: Callable) -> Dictionary:
	var row: HBoxContainer = HBoxContainer.new()
	var label: Label = make_label("", 16, Color(1, 1, 1))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(120.0, 0.0)
	button.pressed.connect(callback)
	row.add_child(label)
	row.add_child(button)
	parent.add_child(row)
	return {"label": label, "button": button}

func make_column(parent: Control, header: String, color: Color) -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size = Vector2(470.0, 0.0)
	col.add_theme_constant_override("separation", 8)
	col.add_child(make_label(header, 22, color))
	parent.add_child(col)
	return col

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

	var title: Label = make_label("YOU DIED", 40, Color(0.95, 0.2, 0.25))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	summary_label = make_label("", 18, Color(1, 1, 1))
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(summary_label)

	box.add_child(HSeparator.new())
	bank_label = make_label("", 22, Color(0.4, 0.95, 1.0))
	bank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(bank_label)

	var tabs: TabContainer = TabContainer.new()
	box.add_child(tabs)

	var columns: HBoxContainer = HBoxContainer.new()
	columns.name = "UPGRADES"
	columns.add_theme_constant_override("separation", 30)
	tabs.add_child(columns)

	var armory: VBoxContainer = VBoxContainer.new()
	armory.name = "ARMORY"
	armory.add_theme_constant_override("separation", 6)
	tabs.add_child(armory)
	armory.add_child(make_label("WEAPONS", 20, Color(1.0, 0.85, 0.3)))
	for id: String in Weapons.IDS:
		weapon_rows[id] = make_row(armory, _on_weapon_pressed.bind(id))
	armory.add_child(make_label("SKINS  (apply to every weapon)", 20, Color(0.6, 0.9, 1.0)))
	for id: String in Weapons.SKIN_IDS:
		skin_rows[id] = make_row(armory, _on_skin_pressed.bind(id))

	var left: VBoxContainer = make_column(columns, "ABILITIES", Color(1.0, 0.85, 0.3))
	for id: String in SaveManager.ABILITY_IDS:
		ability_rows[id] = make_row(left, _on_ability_pressed.bind(id))

	var right: VBoxContainer = make_column(columns, "UPGRADES", Color(0.6, 0.9, 1.0))
	for id: String in SaveManager.UPGRADE_IDS:
		upgrade_rows[id] = make_row(right, _on_upgrade_pressed.bind(id))

	box.add_child(HSeparator.new())
	var restart: Button = Button.new()
	restart.text = "START NEW RUN"
	restart.custom_minimum_size = Vector2(0.0, 46.0)
	restart.add_theme_font_size_override("font_size", 22)
	restart.pressed.connect(_on_restart_pressed)
	box.add_child(restart)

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
	refresh_shop()

func refresh_shop() -> void:
	bank_label.text = "Soul Essence: %d" % SaveManager.soul_essence
	for id: String in SaveManager.ABILITY_IDS:
		refresh_ability_row(id)
	for id: String in SaveManager.UPGRADE_IDS:
		refresh_upgrade_row(id)
	for id: String in Weapons.IDS:
		refresh_weapon_row(id)
	for id: String in Weapons.SKIN_IDS:
		refresh_skin_row(id)

func refresh_ability_row(id: String) -> void:
	var row: Dictionary = ability_rows[id]
	var label: Label = row["label"] as Label
	var button: Button = row["button"] as Button
	var desc: String = SaveManager.ability_desc(id)
	var req: String = SaveManager.ability_requirement(id)
	label.text = "%s\n%s" % [SaveManager.ability_name(id), desc]
	if SaveManager.has_ability(id):
		button.text = "OWNED"
		button.disabled = true
	elif not SaveManager.ability_available(id):
		button.text = "COMING SOON"
		button.disabled = true
	elif req != "" and not SaveManager.has_ability(req):
		label.text += "  (needs %s)" % SaveManager.ability_name(req)
		button.text = "LOCKED"
		button.disabled = true
	else:
		button.text = "Buy (%d)" % SaveManager.ability_cost(id)
		button.disabled = not SaveManager.can_buy_ability(id)

func refresh_upgrade_row(id: String) -> void:
	var row: Dictionary = upgrade_rows[id]
	var label: Label = row["label"] as Label
	var button: Button = row["button"] as Button
	label.text = "%s  [%d/%d]\n%s" % [
		SaveManager.UPGRADE_NAMES[id], SaveManager.get_rank(id),
		int(SaveManager.MAX_RANKS[id]), SaveManager.UPGRADE_DESCS[id]]
	if SaveManager.is_maxed(id):
		button.text = "MAXED"
		button.disabled = true
	else:
		var cost: int = SaveManager.cost_for(id)
		button.text = "Buy (%d)" % cost
		button.disabled = SaveManager.soul_essence < cost

func refresh_weapon_row(id: String) -> void:
	var row: Dictionary = weapon_rows[id]
	var label: Label = row["label"] as Label
	var button: Button = row["button"] as Button
	label.text = "%s   |   %s" % [Weapons.weapon_name(id), Weapons.summary(id)]
	if SaveManager.has_weapon(id):
		var equipped: bool = SaveManager.equipped_weapon == id
		button.text = "EQUIPPED" if equipped else "EQUIP"
		button.disabled = equipped
	else:
		button.text = "Buy (%d)" % SaveManager.weapon_cost(id)
		button.disabled = SaveManager.soul_essence < SaveManager.weapon_cost(id)

func refresh_skin_row(id: String) -> void:
	var row: Dictionary = skin_rows[id]
	var label: Label = row["label"] as Label
	var button: Button = row["button"] as Button
	var skin: Dictionary = Weapons.SKINS[id]
	if SaveManager.has_skin(id):
		label.text = "%s  -  %s" % [String(skin["name"]), String(skin["req"])]
		var equipped: bool = SaveManager.equipped_skin == id
		button.text = "EQUIPPED" if equipped else "EQUIP"
		button.disabled = equipped
	else:
		label.text = "%s  -  %s  (%s)" % [String(skin["name"]), String(skin["req"]), SaveManager.skin_progress(id)]
		button.text = "LOCKED"
		button.disabled = true

func _on_weapon_pressed(id: String) -> void:
	if not SaveManager.has_weapon(id):
		SaveManager.buy_weapon(id)
	if SaveManager.has_weapon(id):
		SaveManager.equip_weapon(id)
	refresh_shop()

func _on_skin_pressed(id: String) -> void:
	SaveManager.equip_skin(id)
	refresh_shop()

func _on_ability_pressed(id: String) -> void:
	SaveManager.buy_ability(id)
	refresh_shop()

func _on_upgrade_pressed(id: String) -> void:
	SaveManager.try_buy(id)
	refresh_shop()

func _on_restart_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()
