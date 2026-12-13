class_name HUD
extends CanvasLayer

var crosshair_root: Control
var crosshair_top: ColorRect
var crosshair_bottom: ColorRect
var crosshair_left: ColorRect
var crosshair_right: ColorRect

var ammo_label: Label
var reload_label: Label
var crouch_label: Label
var dash_label: Label
var cleaver_label: Label
var cleaver_bar: ProgressBar
var dash_bar: ProgressBar
var combo_label: Label
var overload_label: Label
var weapon_label: Label
var cross_color: Color = Color(0.2, 1.0, 0.8, 0.9)
var crit_tween: Tween

var pistol_ref: Pistol
var base_gap: float = 6.0
var line_length: float = 10.0
var line_thickness: float = 2.0

func _ready() -> void:
	build_hud_ui()
	call_deferred("bind_signals")

func build_hud_ui() -> void:
	# Crosshair Root Container
	crosshair_root = Control.new()
	crosshair_root.anchor_left = 0.5
	crosshair_root.anchor_right = 0.5
	crosshair_root.anchor_top = 0.5
	crosshair_root.anchor_bottom = 0.5
	add_child(crosshair_root)


	crosshair_top = ColorRect.new()
	crosshair_top.color = cross_color
	crosshair_top.size = Vector2(line_thickness, line_length)
	crosshair_root.add_child(crosshair_top)

	crosshair_bottom = ColorRect.new()
	crosshair_bottom.color = cross_color
	crosshair_bottom.size = Vector2(line_thickness, line_length)
	crosshair_root.add_child(crosshair_bottom)

	crosshair_left = ColorRect.new()
	crosshair_left.color = cross_color
	crosshair_left.size = Vector2(line_length, line_thickness)
	crosshair_root.add_child(crosshair_left)

	crosshair_right = ColorRect.new()
	crosshair_right.color = cross_color
	crosshair_right.size = Vector2(line_length, line_thickness)
	crosshair_root.add_child(crosshair_right)

	# Ammo Label (Bottom-Right)
	ammo_label = Label.new()
	ammo_label.anchor_left = 1.0
	ammo_label.anchor_right = 1.0
	ammo_label.anchor_top = 1.0
	ammo_label.anchor_bottom = 1.0
	ammo_label.offset_left = -220.0
	ammo_label.offset_top = -80.0
	ammo_label.offset_right = -30.0
	ammo_label.offset_bottom = -20.0
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ammo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ammo_label.text = "12 / 12"
	ammo_label.add_theme_font_size_override("font_size", 32)
	ammo_label.modulate = Color(1.0, 1.0, 1.0)
	add_child(ammo_label)

	# Reloading Label (Center-Down)
	reload_label = Label.new()
	reload_label.anchor_left = 0.5
	reload_label.anchor_right = 0.5
	reload_label.anchor_top = 0.56
	reload_label.anchor_bottom = 0.56
	reload_label.offset_left = -120.0
	reload_label.offset_top = -20.0
	reload_label.offset_right = 120.0
	reload_label.offset_bottom = 20.0
	reload_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reload_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	reload_label.text = "RELOADING..."
	reload_label.add_theme_font_size_override("font_size", 24)
	reload_label.modulate = Color(1.0, 0.85, 0.2)
	reload_label.visible = false
	add_child(reload_label)

	# Crouch Status (Bottom-Left)
	crouch_label = Label.new()
	crouch_label.anchor_left = 0.0
	crouch_label.anchor_right = 0.0
	crouch_label.anchor_top = 1.0
	crouch_label.anchor_bottom = 1.0
	crouch_label.offset_left = 30.0
	crouch_label.offset_top = -105.0
	crouch_label.offset_right = 200.0
	crouch_label.offset_bottom = -80.0
	crouch_label.text = "CROUCHING"
	crouch_label.add_theme_font_size_override("font_size", 20)
	crouch_label.modulate = Color(0.3, 0.9, 1.0)
	crouch_label.visible = false
	add_child(crouch_label)

	# Dash Label & Cooldown Bar (Bottom-Left)
	dash_label = Label.new()
	dash_label.anchor_left = 0.0
	dash_label.anchor_right = 0.0
	dash_label.anchor_top = 1.0
	dash_label.anchor_bottom = 1.0
	dash_label.offset_left = 30.0
	dash_label.offset_top = -75.0
	dash_label.offset_right = 200.0
	dash_label.offset_bottom = -50.0
	dash_label.text = "DASH: READY"
	dash_label.add_theme_font_size_override("font_size", 18)
	dash_label.modulate = Color(0.3, 1.0, 0.4)
	add_child(dash_label)

	dash_bar = ProgressBar.new()
	dash_bar.anchor_left = 0.0
	dash_bar.anchor_right = 0.0
	dash_bar.anchor_top = 1.0
	dash_bar.anchor_bottom = 1.0
	dash_bar.offset_left = 30.0
	dash_bar.offset_top = -45.0
	dash_bar.offset_right = 180.0
	dash_bar.offset_bottom = -30.0
	dash_bar.min_value = 0.0
	dash_bar.max_value = 1.0
	dash_bar.value = 1.0
	dash_bar.show_percentage = false
	add_child(dash_bar)

	# Utility (cleaver) cooldown, right of the dash readout. Hidden while no utility is equipped.
	cleaver_label = Label.new()
	cleaver_label.anchor_top = 1.0
	cleaver_label.anchor_bottom = 1.0
	cleaver_label.offset_left = 215.0
	cleaver_label.offset_top = -75.0
	cleaver_label.offset_right = 420.0
	cleaver_label.offset_bottom = -50.0
	cleaver_label.text = "[Q] CLEAVER: READY"
	cleaver_label.add_theme_font_size_override("font_size", 18)
	cleaver_label.modulate = Color(0.3, 1.0, 0.4)
	add_child(cleaver_label)

	cleaver_bar = ProgressBar.new()
	cleaver_bar.anchor_top = 1.0
	cleaver_bar.anchor_bottom = 1.0
	cleaver_bar.offset_left = 215.0
	cleaver_bar.offset_top = -45.0
	cleaver_bar.offset_right = 365.0
	cleaver_bar.offset_bottom = -30.0
	cleaver_bar.min_value = 0.0
	cleaver_bar.max_value = 1.0
	cleaver_bar.value = 1.0
	cleaver_bar.show_percentage = false
	add_child(cleaver_bar)

	# Crit combo readout (above crosshair)
	combo_label = Label.new()
	combo_label.anchor_left = 0.5
	combo_label.anchor_right = 0.5
	combo_label.anchor_top = 0.40
	combo_label.anchor_bottom = 0.40
	combo_label.offset_left = -120.0
	combo_label.offset_right = 120.0
	combo_label.offset_top = -30.0
	combo_label.offset_bottom = 30.0
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	combo_label.add_theme_font_size_override("font_size", 24)
	combo_label.modulate = Color(1.0, 0.82, 0.2)
	combo_label.visible = false
	add_child(combo_label)

	overload_label = Label.new()
	overload_label.text = "OVERLOAD"
	overload_label.anchor_left = 0.5
	overload_label.anchor_right = 0.5
	overload_label.anchor_top = 0.34
	overload_label.anchor_bottom = 0.34
	overload_label.offset_left = -120.0
	overload_label.offset_right = 120.0
	overload_label.offset_top = -16.0
	overload_label.offset_bottom = 16.0
	overload_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overload_label.add_theme_font_size_override("font_size", 22)
	overload_label.modulate = Color(1.0, 0.45, 0.1)
	overload_label.visible = false
	add_child(overload_label)

	weapon_label = Label.new()
	weapon_label.anchor_left = 1.0
	weapon_label.anchor_right = 1.0
	weapon_label.anchor_top = 1.0
	weapon_label.anchor_bottom = 1.0
	weapon_label.offset_left = -320.0
	weapon_label.offset_right = -24.0
	weapon_label.offset_top = -112.0
	weapon_label.offset_bottom = -84.0
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_label.add_theme_font_size_override("font_size", 16)
	weapon_label.modulate = Color(0.8, 0.8, 0.8)
	add_child(weapon_label)

func bind_signals() -> void:
	var dash_known: bool = SaveManager.has_ability("dash")
	dash_label.visible = dash_known
	dash_bar.visible = dash_known
	var cleaver: Cleaver = get_tree().get_first_node_in_group("cleaver") as Cleaver
	var cleaver_on: bool = cleaver != null and cleaver.is_unlocked()
	cleaver_label.visible = cleaver_on
	cleaver_bar.visible = cleaver_on
	if cleaver_on:
		cleaver.cooldown_changed.connect(_on_cleaver_cooldown_changed)
	var player: Player = get_tree().get_first_node_in_group("player") as Player
	if not player:
		player = get_parent().find_child("Player", true, false) as Player

	if player:
		player.crouch_changed.connect(_on_crouch_changed)
		player.dash_cooldown_changed.connect(_on_dash_cooldown_changed)
		_on_crouch_changed(player.is_crouching)
		_on_dash_cooldown_changed(player.dash_cooldown_ratio)

		var pistol: Pistol = player.find_child("Viewmodel", true, false) as Pistol
		if not pistol:
			pistol = get_tree().get_first_node_in_group("pistol") as Pistol

		if pistol:
			pistol_ref = pistol
			pistol.ammo_changed.connect(_on_ammo_changed)
			pistol.reloading_changed.connect(_on_reloading_changed)
			pistol.crit_hit.connect(_on_crit_hit)
			pistol.combo_changed.connect(_on_combo_changed)
			pistol.overload_changed.connect(_on_overload_changed)
			pistol.weapon_changed.connect(_on_weapon_changed)
			if pistol.weapon_id != "":
				_on_weapon_changed(Weapons.weapon_name(pistol.weapon_id))
			_on_ammo_changed(pistol.current_ammo, pistol.max_ammo)
			_on_reloading_changed(pistol.is_reloading)

func _process(_delta: float) -> void:
	if not pistol_ref:
		return

	var spread: float = pistol_ref.get_spread()
	var gap: float = base_gap + spread * 350.0

	crosshair_top.position = Vector2(-line_thickness * 0.5, -gap - line_length)
	crosshair_bottom.position = Vector2(-line_thickness * 0.5, gap)
	crosshair_left.position = Vector2(-gap - line_length, -line_thickness * 0.5)
	crosshair_right.position = Vector2(gap, -line_thickness * 0.5)

func _on_ammo_changed(current: int, max_val: int) -> void:
	ammo_label.text = str(current) + " / " + str(max_val)

func _on_reloading_changed(reloading: bool) -> void:
	reload_label.visible = reloading

func _on_crouch_changed(crouching: bool) -> void:
	crouch_label.visible = crouching

func _on_dash_cooldown_changed(ratio: float) -> void:
	dash_bar.value = ratio
	if ratio >= 1.0:
		dash_label.text = "DASH: READY"
		dash_label.modulate = Color(0.3, 1.0, 0.4)
	else:
		dash_label.text = "DASH: " + str(int(ratio * 100.0)) + "%"
		dash_label.modulate = Color(1.0, 0.7, 0.2)

func _on_cleaver_cooldown_changed(ratio: float) -> void:
	cleaver_bar.value = ratio
	if ratio >= 1.0:
		cleaver_label.text = "[Q] CLEAVER: READY"
		cleaver_label.modulate = Color(0.3, 1.0, 0.4)
	else:
		cleaver_label.text = "[Q] CLEAVER: " + str(int(ratio * 100.0)) + "%"
		cleaver_label.modulate = Color(1.0, 0.7, 0.2)

func _on_crit_hit() -> void:
	if crit_tween != null and crit_tween.is_valid():
		crit_tween.kill()
	crit_tween = create_tween()
	crit_tween.tween_method(_set_cross_color, Color(1.0, 0.85, 0.2, 1.0), cross_color, 0.25)

func _set_cross_color(c: Color) -> void:
	crosshair_top.color = c
	crosshair_bottom.color = c
	crosshair_left.color = c
	crosshair_right.color = c

func _on_combo_changed(combo: int) -> void:
	if combo < 2 or pistol_ref == null:
		combo_label.visible = false
		return
	combo_label.visible = true
	var nxt: Vector2i = pistol_ref.get_next_milestone(combo)
	combo_label.text = "CRIT x%d" % combo
	if nxt.x > 0:
		combo_label.text += "\n+%d ammo at x%d" % [nxt.y, nxt.x]
	combo_label.pivot_offset = combo_label.size * 0.5
	combo_label.scale = Vector2(1.25, 1.25)
	create_tween().tween_property(combo_label, "scale", Vector2.ONE, 0.15)

func _on_overload_changed(armed: bool) -> void:
	overload_label.visible = armed

func _on_weapon_changed(weapon_name: String) -> void:
	weapon_label.text = weapon_name.to_upper()
