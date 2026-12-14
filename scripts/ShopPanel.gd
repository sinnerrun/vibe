class_name ShopPanel
extends VBoxContainer
# The meta shop: UPGRADES tab (abilities + stat ranks) and ARMORY tab (weapons + skins).
# Shared by the death screen, the start screen and the pause menu.

var bank_label: Label
var ability_rows: Dictionary = {}
var upgrade_rows: Dictionary = {}
var weapon_rows: Dictionary = {}
var skin_rows: Dictionary = {}

func _ready() -> void:
	build()
	refresh_shop()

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

func build() -> void:
	add_theme_constant_override("separation", 8)
	bank_label = make_label("", 22, Color(0.4, 0.95, 1.0))
	bank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(bank_label)

	var tabs: TabContainer = TabContainer.new()
	add_child(tabs)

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

