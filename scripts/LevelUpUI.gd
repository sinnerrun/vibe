class_name LevelUpUI
extends CanvasLayer
# Pauses the game and offers 3 random cards. Handles several queued level-ups in a row.
# process_mode is WHEN_PAUSED so the card buttons work while the tree is paused.

var stats: RunStats
var root: Control
var title_label: Label
var card_row: HBoxContainer
var buttons: Array[Button] = []
var offered: Array[String] = []

func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	build_ui()
	root.visible = false
	call_deferred("bind_stats")

func bind_stats() -> void:
	stats = get_tree().get_first_node_in_group("run_stats") as RunStats
	if stats != null:
		stats.levelup_pending.connect(open_next)

func build_ui() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.0, 0.02, 0.05, 0.75)
	root.add_child(dim)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	center.add_child(box)

	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 44)
	title_label.modulate = Color(0.4, 0.95, 1.0)
	box.add_child(title_label)

	card_row = HBoxContainer.new()
	card_row.add_theme_constant_override("separation", 18)
	box.add_child(card_row)

	for i in 3:
		var b: Button = Button.new()
		b.custom_minimum_size = Vector2(250.0, 200.0)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(_on_card_pressed.bind(i))
		card_row.add_child(b)
		buttons.append(b)

func open_next() -> void:
	if stats == null or stats.is_dead or stats.pending_levelups <= 0:
		return
	offered = UpgradePool.roll(stats, 3)
	if offered.is_empty():
		# Every card maxed: nothing to offer, just consume the level-up.
		stats.pending_levelups = 0
		return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title_label.text = "LEVEL %d" % stats.level
	for i in buttons.size():
		var b: Button = buttons[i]
		if i < offered.size():
			var id: String = offered[i]
			b.visible = true
			b.text = "%s\n\n[rank %d / %d]\n\n%s" % [
				UpgradePool.card_name(id), stats.get_upgrade_rank(id) + 1,
				UpgradePool.max_rank(id), UpgradePool.card_desc(id)]
		else:
			b.visible = false
	root.visible = true

func _on_card_pressed(index: int) -> void:
	if index < offered.size():
		pick_card(offered[index])

func pick_card(id: String) -> void:
	stats.take_upgrade(id)
	stats.pending_levelups = maxi(0, stats.pending_levelups - 1)
	if stats.pending_levelups > 0:
		open_next()
		return
	root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false
	# The click that chose the card must not also fire the pistol.
	var pistol: Node = get_tree().get_first_node_in_group("pistol")
	if pistol != null and pistol.has_method("lock_fire"):
		pistol.call("lock_fire", 0.25)
