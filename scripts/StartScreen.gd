class_name StartScreen
extends Node3D
# Start screen. The courtyard itself is the backdrop (Map1 at twilight, slow camera drift),
# with PLAY / ARMORY-UPGRADES / OPTIONS / QUIT on a dark band down the left.

var map: Map1
var cam: Camera3D
var ui: CanvasLayer
var main_column: Control
var shop_screen: Control
var levels_screen: Control
var levels_list: ItemList
var options_screen: Control
var shop: ShopPanel
var options: OptionsPanel
var bank_label: Label
var _t: float = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_F11:
			SaveManager.set_setting("fullscreen", not bool(SaveManager.get_setting("fullscreen")))
			SaveManager.apply_window()
	if event.is_action_pressed("toggle_mouse") and not main_column.visible:
		show_main()

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	SaveManager.apply_window()
	Main.add_environment(self)
	map = Map1.new()
	map.name = "Map1"
	add_child(map)
	map.build()
	cam = Camera3D.new()
	cam.fov = 62.0
	add_child(cam)
	cam.current = true
	build_ui()
	update_camera()

func _process(delta: float) -> void:
	_t += delta
	update_camera()

# Slow drift from the south stem up toward the shed and the apartment block.
func update_camera() -> void:
	var a: float = sin(_t * 0.07)
	cam.global_position = Vector3(-1.0 + a * 4.0, 2.7 + sin(_t * 0.11) * 0.3, 24.0)
	cam.look_at(Vector3(5.0 + a * 3.0, 1.5, -6.0), Vector3.UP)

func build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = MenuTheme.make()
	ui.add_child(root)

	# dark band on the left so the text reads over any part of the scene
	var band: TextureRect = TextureRect.new()
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(0.01, 0.012, 0.02, 0.92))
	grad.set_color(1, Color(0.01, 0.012, 0.02, 0.0))
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.0, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	band.texture = gt
	band.set_anchors_preset(Control.PRESET_FULL_RECT)
	band.anchor_right = 0.62
	band.stretch_mode = TextureRect.STRETCH_SCALE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(band)

	main_column = VBoxContainer.new()
	main_column.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	main_column.offset_left = 70.0
	main_column.offset_right = 500.0
	main_column.alignment = BoxContainer.ALIGNMENT_CENTER
	main_column.add_theme_constant_override("separation", 12)
	root.add_child(main_column)

	main_column.add_child(MenuTheme.make_label("VIBE", 96, MenuTheme.BONE))
	main_column.add_child(MenuTheme.make_label("SABURTALO DVOR   -   ALPHA", 20, MenuTheme.AMBER))
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, 36.0)
	main_column.add_child(gap)

	var play: Button = MenuTheme.menu_button("PLAY")
	play.pressed.connect(_on_play)
	main_column.add_child(play)
	var custom: Button = MenuTheme.menu_button("CUSTOM LEVELS")
	custom.pressed.connect(show_levels)
	main_column.add_child(custom)
	var armory: Button = MenuTheme.menu_button("ARMORY / UPGRADES")
	armory.pressed.connect(show_shop)
	main_column.add_child(armory)
	var opts: Button = MenuTheme.menu_button("OPTIONS")
	opts.pressed.connect(show_options)
	main_column.add_child(opts)
	var editor_btn: Button = MenuTheme.menu_button("LEVEL EDITOR")
	editor_btn.pressed.connect(_on_editor)
	main_column.add_child(editor_btn)
	var quit: Button = MenuTheme.menu_button("QUIT")
	quit.pressed.connect(_on_quit)
	main_column.add_child(quit)

	bank_label = MenuTheme.make_label("", 18, Color(0.4, 0.95, 1.0))
	var pad: Control = Control.new()
	pad.custom_minimum_size = Vector2(0.0, 24.0)
	main_column.add_child(pad)
	main_column.add_child(bank_label)
	refresh_bank()

	shop = ShopPanel.new()
	shop_screen = centered(MenuTheme.framed("ARMORY / UPGRADES", shop, show_main))
	root.add_child(shop_screen)
	options = OptionsPanel.new()
	options_screen = centered(MenuTheme.framed("OPTIONS", options, show_main))
	root.add_child(options_screen)
	levels_list = ItemList.new()
	levels_list.custom_minimum_size = Vector2(460.0, 260.0)
	levels_list.item_activated.connect(func(_i: int) -> void: _on_play_level())
	var levels_box: VBoxContainer = VBoxContainer.new()
	levels_box.add_theme_constant_override("separation", 8)
	levels_box.add_child(MenuTheme.make_label("Levels made in the Level Editor (saved in your user folder).", 14, Color(0.7, 0.7, 0.75)))
	levels_box.add_child(levels_list)
	var play_level: Button = MenuTheme.menu_button("PLAY SELECTED LEVEL")
	play_level.pressed.connect(_on_play_level)
	levels_box.add_child(play_level)
	levels_screen = centered(MenuTheme.framed("CUSTOM LEVELS", levels_box, show_main))
	root.add_child(levels_screen)
	shop_screen.visible = false
	options_screen.visible = false
	levels_screen.visible = false

func centered(panel: Control) -> Control:
	var c: CenterContainer = CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(panel)
	return c

func refresh_bank() -> void:
	var best: int = int(SaveManager.best_run_time)
	bank_label.text = "Soul Essence  %d      Best run  %02d:%02d" % [SaveManager.soul_essence, floori(best / 60.0), best % 60]

func show_main() -> void:
	main_column.visible = true
	shop_screen.visible = false
	options_screen.visible = false
	levels_screen.visible = false
	refresh_bank()

func show_levels() -> void:
	main_column.visible = false
	shop_screen.visible = false
	options_screen.visible = false
	levels_screen.visible = true
	levels_list.clear()
	for e: Dictionary in LevelSession.list_levels():
		var idx: int = levels_list.add_item(("[built-in] " if bool(e["builtin"]) else "") + String(e["name"]))
		levels_list.set_item_metadata(idx, String(e["path"]))
	if levels_list.item_count == 0:
		levels_list.add_item("(no levels yet: make one in the Level Editor)")
		levels_list.set_item_disabled(0, true)

func _on_play_level() -> void:
	var sel: PackedInt32Array = levels_list.get_selected_items()
	if sel.is_empty() or levels_list.get_item_metadata(sel[0]) == null:
		return
	var d: LevelData = LevelSession.load_level(String(levels_list.get_item_metadata(sel[0])))
	if d == null:
		return
	LevelSession.clear_play()
	LevelSession.level = d
	LevelSession.level_path = String(levels_list.get_item_metadata(sel[0]))
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _on_editor() -> void:
	LevelSession.reset_editor()
	LevelSession.clear_play()
	get_tree().change_scene_to_file("res://scenes/LevelEditor.tscn")

func show_shop() -> void:
	main_column.visible = false
	options_screen.visible = false
	shop_screen.visible = true
	shop.refresh_shop()

func show_options() -> void:
	main_column.visible = false
	shop_screen.visible = false
	options_screen.visible = true
	options.sync_from_settings()

func _on_play() -> void:
	LevelSession.clear_play()       # the main game: Saburtalo Dvor
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _on_quit() -> void:
	get_tree().quit()
