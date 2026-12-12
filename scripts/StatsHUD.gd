class_name StatsHUD
extends CanvasLayer
# HP bar, run timer, kills, essence and the red hit vignette. Signal-driven; no game logic.

const VIGNETTE_SHADER: String = """
shader_type canvas_item;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
void fragment() {
    float d = clamp(length(UV - vec2(0.5)) * 1.6, 0.0, 1.0);
    COLOR = vec4(0.85, 0.0, 0.0, smoothstep(0.35, 1.0, d) * intensity);
}
"""

var stats: RunStats
var hp_bar: ProgressBar
var hp_label: Label
var timer_label: Label
var kills_label: Label
var essence_label: Label
var xp_bar: ProgressBar
var level_label: Label
var vignette_mat: ShaderMaterial
var flash_tween: Tween

func _ready() -> void:
	layer = 2
	build_ui()
	call_deferred("bind_stats")

func make_label(text: String, size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.modulate = color
	add_child(l)
	return l

func build_ui() -> void:
	# Hit vignette (full screen, ignores mouse)
	var vignette: ColorRect = ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader: Shader = Shader.new()
	shader.code = VIGNETTE_SHADER
	vignette_mat = ShaderMaterial.new()
	vignette_mat.shader = shader
	vignette.material = vignette_mat
	add_child(vignette)

	# HP bar (bottom center)
	hp_bar = ProgressBar.new()
	hp_bar.anchor_left = 0.5
	hp_bar.anchor_right = 0.5
	hp_bar.anchor_top = 1.0
	hp_bar.anchor_bottom = 1.0
	hp_bar.offset_left = -170.0
	hp_bar.offset_right = 170.0
	hp_bar.offset_top = -50.0
	hp_bar.offset_bottom = -28.0
	hp_bar.show_percentage = false
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.12, 0.15)
	var back: StyleBoxFlat = StyleBoxFlat.new()
	back.bg_color = Color(0.1, 0.05, 0.06, 0.8)
	hp_bar.add_theme_stylebox_override("fill", fill)
	hp_bar.add_theme_stylebox_override("background", back)
	add_child(hp_bar)

	hp_label = Label.new()
	hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_label.add_theme_font_size_override("font_size", 15)
	hp_bar.add_child(hp_label)

	# Run timer (top center)
	timer_label = make_label("00:00", 28, Color(1, 1, 1))
	timer_label.anchor_left = 0.5
	timer_label.anchor_right = 0.5
	timer_label.offset_left = -60.0
	timer_label.offset_right = 60.0
	timer_label.offset_top = 14.0
	timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Kills + essence (top right)
	kills_label = make_label("KILLS 0", 20, Color(1.0, 0.6, 0.5))
	kills_label.anchor_left = 1.0
	kills_label.anchor_right = 1.0
	kills_label.offset_left = -220.0
	kills_label.offset_right = -24.0
	kills_label.offset_top = 14.0
	kills_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	essence_label = make_label("ESSENCE 0", 20, Color(0.4, 0.95, 1.0))
	essence_label.anchor_left = 1.0
	essence_label.anchor_right = 1.0
	essence_label.offset_left = -220.0
	essence_label.offset_right = -24.0
	essence_label.offset_top = 42.0
	essence_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# XP bar + level (just above the HP bar)
	xp_bar = ProgressBar.new()
	xp_bar.anchor_left = 0.5
	xp_bar.anchor_right = 0.5
	xp_bar.anchor_top = 1.0
	xp_bar.anchor_bottom = 1.0
	xp_bar.offset_left = -170.0
	xp_bar.offset_right = 170.0
	xp_bar.offset_top = -64.0
	xp_bar.offset_bottom = -56.0
	xp_bar.show_percentage = false
	var xp_fill: StyleBoxFlat = StyleBoxFlat.new()
	xp_fill.bg_color = Color(0.3, 0.9, 1.0)
	var xp_back: StyleBoxFlat = StyleBoxFlat.new()
	xp_back.bg_color = Color(0.05, 0.08, 0.1, 0.8)
	xp_bar.add_theme_stylebox_override("fill", xp_fill)
	xp_bar.add_theme_stylebox_override("background", xp_back)
	add_child(xp_bar)

	level_label = make_label("LV 1", 18, Color(0.4, 0.95, 1.0))
	level_label.anchor_left = 0.5
	level_label.anchor_right = 0.5
	level_label.anchor_top = 1.0
	level_label.anchor_bottom = 1.0
	level_label.offset_left = -60.0
	level_label.offset_right = 60.0
	level_label.offset_top = -92.0
	level_label.offset_bottom = -66.0
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func bind_stats() -> void:
	stats = get_tree().get_first_node_in_group("run_stats") as RunStats
	if stats == null:
		push_warning("StatsHUD: no RunStats found")
		return
	stats.hp_changed.connect(_on_hp_changed)
	stats.damage_taken.connect(_on_damage_taken)
	stats.kills_changed.connect(_on_kills_changed)
	stats.essence_changed.connect(_on_essence_changed)
	stats.xp_changed.connect(_on_xp_changed)
	stats.level_changed.connect(_on_level_changed)
	_on_xp_changed(stats.xp, stats.xp_needed())
	_on_level_changed(stats.level)
	_on_hp_changed(stats.current_hp, stats.max_hp)

func _process(_delta: float) -> void:
	if stats == null:
		return
	var total: int = int(stats.run_time)
	timer_label.text = "%02d:%02d" % [floori(total / 60.0), total % 60]

func _on_hp_changed(current: float, max_value: float) -> void:
	hp_bar.max_value = max_value
	hp_bar.value = current
	hp_label.text = "%d / %d" % [ceili(current), int(max_value)]

func _on_damage_taken(_amount: float) -> void:
	if flash_tween != null and flash_tween.is_valid():
		flash_tween.kill()
	flash_tween = create_tween()
	flash_tween.tween_method(set_vignette, 0.9, 0.0, 0.45)

func set_vignette(value: float) -> void:
	vignette_mat.set_shader_parameter("intensity", value)

func _on_kills_changed(kills: int) -> void:
	kills_label.text = "KILLS %d" % kills

func _on_essence_changed(essence: int) -> void:
	essence_label.text = "ESSENCE %d" % essence

func _on_xp_changed(xp: float, needed: int) -> void:
	xp_bar.max_value = float(needed)
	xp_bar.value = xp

func _on_level_changed(level: int) -> void:
	level_label.text = "LV %d" % level
