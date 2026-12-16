class_name PauseUI
extends CanvasLayer
# Escape menu: RESUME / ARMORY-UPGRADES / OPTIONS / MAIN MENU. Always processing so it can
# open while the game runs; it ignores Escape while the level-up or death screens are up.

var root: Control
var menu: Control
var shop_screen: Control
var options_screen: Control
var shop: ShopPanel
var options: OptionsPanel
var is_open: bool = false

func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	build_ui()
	root.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("toggle_mouse"):
		return
	if is_open:
		if menu.visible:
			close()
		else:
			show_menu()
		get_viewport().set_input_as_handled()
	elif not get_tree().paused:
		var stats: RunStats = get_tree().get_first_node_in_group("run_stats") as RunStats
		if stats != null and stats.is_dead:
			return
		open()
		get_viewport().set_input_as_handled()

func open() -> void:
	is_open = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	root.visible = true
	show_menu()

func close() -> void:
	is_open = false
	root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func build_ui() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = MenuTheme.make()
	add_child(root)
	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.012, 0.02, 0.8)
	root.add_child(dim)

	var c: CenterContainer = CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	c.add_child(col)
	menu = col
	col.add_child(MenuTheme.make_label("PAUSED", 56, MenuTheme.BONE))
	for entry: Array in [["RESUME", close], ["ARMORY / UPGRADES", show_shop], ["OPTIONS", show_options], ["RETURN TO EDITOR" if LevelSession.playtest else "ABANDON RUN  (bank essence)", _on_abandon]]:
		var b: Button = MenuTheme.menu_button(String(entry[0]))
		b.pressed.connect(entry[1] as Callable)
		col.add_child(b)

	shop = ShopPanel.new()
	shop_screen = center_wrap(MenuTheme.framed("ARMORY / UPGRADES   (loadout applies next run)", shop, show_menu))
	options = OptionsPanel.new()
	options_screen = center_wrap(MenuTheme.framed("OPTIONS", options, show_menu))
	root.add_child(shop_screen)
	root.add_child(options_screen)

func center_wrap(panel: Control) -> Control:
	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.add_child(panel)
	return cc

func show_menu() -> void:
	menu.visible = true
	shop_screen.visible = false
	options_screen.visible = false

func show_shop() -> void:
	menu.visible = false
	options_screen.visible = false
	shop_screen.visible = true
	shop.refresh_shop()

func show_options() -> void:
	menu.visible = false
	shop_screen.visible = false
	options_screen.visible = true
	options.sync_from_settings()

func _on_abandon() -> void:
	var stats: RunStats = get_tree().get_first_node_in_group("run_stats") as RunStats
	if stats != null:
		stats.abandon()
	is_open = false
	get_tree().paused = false
	if LevelSession.playtest:
		get_tree().change_scene_to_file("res://scenes/LevelEditor.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/StartScreen.tscn")
