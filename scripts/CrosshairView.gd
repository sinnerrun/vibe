class_name CrosshairView
extends Control
# The crosshair: four bars (no dot, no extra shapes), drawn from the saved settings, plus the
# red hit-marker X. Used by the HUD (spread comes from the pistol) and by the options preview
# (animated_preview fakes a bloom so Adaptive vs Static is visible).

const HIT_COLOR: Color = Color("ff3737")
const HIT_TIME: float = 0.12

var spread_px: float = 0.0            # extra gap from weapon spread (Adaptive only)
var flash_color: Color = Color(0, 0, 0, 0)   # crit flash overlay, alpha 0 = none
var animated_preview: bool = false
var _hit_t: float = 0.0
var _hit_crit: bool = false
var _t: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	SaveManager.settings_changed.connect(queue_redraw)

func show_hit(is_crit: bool) -> void:
	_hit_t = HIT_TIME
	_hit_crit = is_crit
	queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	if _hit_t > 0.0:
		_hit_t = maxf(0.0, _hit_t - delta)
		queue_redraw()
	if animated_preview or spread_px > 0.0 or flash_color.a > 0.0:
		queue_redraw()

# Current gap in px: Adaptive adds the live spread, Static ignores it.
func current_gap() -> float:
	var gap: float = float(int(SaveManager.get_setting("cross_gap")))
	if String(SaveManager.get_setting("cross_mode")) == "adaptive":
		var extra: float = spread_px
		if animated_preview:
			extra = 18.0 * (0.5 + 0.5 * sin(_t * 2.2))
		gap += extra
	return gap

func _draw() -> void:
	var length: float = float(int(SaveManager.get_setting("cross_length")))
	var thick: float = float(int(SaveManager.get_setting("cross_thickness")))
	var gap: float = roundf(current_gap())
	var col: Color = SaveManager.crosshair_color()
	if flash_color.a > 0.0:
		col = flash_color
	var half: float = floorf(thick * 0.5)
	# Bars as pixel-snapped rects: top, bottom, left, right
	var bars: Array[Rect2] = [
		Rect2(-half, -gap - length, thick, length),
		Rect2(-half, gap, thick, length),
		Rect2(-gap - length, -half, length, thick),
		Rect2(gap, -half, length, thick)]
	if bool(SaveManager.get_setting("cross_outline")):
		for r: Rect2 in bars:
			draw_rect(r.grow(1.0), Color(0.02, 0.02, 0.03, 0.9), true)
	for r: Rect2 in bars:
		draw_rect(r, col, true)
	if _hit_t > 0.0:
		var k: float = _hit_t / HIT_TIME
		var s: float = 1.45 if _hit_crit else 1.0
		var w: float = (3.5 if _hit_crit else 2.0)
		var near: float = (gap + 5.0) * 0.7 * s
		var far: float = near + 8.0 * s
		var c: Color = Color(HIT_COLOR.r, HIT_COLOR.g, HIT_COLOR.b, k)
		var shadow: Color = Color(0.0, 0.0, 0.0, 0.6 * k)
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var a: Vector2 = d * near
			var b: Vector2 = d * far
			draw_line(a, b, shadow, w + 2.0)
			draw_line(a, b, c, w)
