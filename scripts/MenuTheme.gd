class_name MenuTheme
extends RefCounted
# Shared look for the start screen, pause menu and options: flat charcoal panels, bone-white
# text, a sodium-amber accent. No glow, no neon.

const AMBER: Color = Color("E89B3C")
const BONE: Color = Color("E6E1D6")
const PANEL: Color = Color(0.055, 0.06, 0.075, 0.95)

static func box(bg: Color, border: Color, left_border: int = 0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.border_width_left = maxi(1, left_border)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 8.0
	sb.content_margin_bottom = 8.0
	return sb

static func make() -> Theme:
	var t: Theme = Theme.new()
	t.set_color("font_color", "Button", BONE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", AMBER)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.48))
	t.set_stylebox("normal", "Button", box(Color(0.1, 0.105, 0.125, 0.92), Color(0.22, 0.23, 0.26)))
	t.set_stylebox("hover", "Button", box(Color(0.16, 0.15, 0.14, 0.95), AMBER, 4))
	t.set_stylebox("pressed", "Button", box(Color(0.2, 0.15, 0.09, 0.95), AMBER, 4))
	t.set_stylebox("disabled", "Button", box(Color(0.07, 0.075, 0.09, 0.85), Color(0.15, 0.16, 0.18)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Color(0.25, 0.26, 0.3)))
	t.set_color("font_color", "Label", BONE)
	t.set_color("font_selected_color", "TabContainer", AMBER)
	t.set_color("font_unselected_color", "TabContainer", Color(0.6, 0.6, 0.64))
	t.set_stylebox("panel", "TabContainer", box(Color(0.07, 0.075, 0.09, 0.9), Color(0.2, 0.21, 0.24)))
	t.set_stylebox("tab_selected", "TabContainer", box(Color(0.12, 0.12, 0.13), AMBER))
	t.set_stylebox("tab_unselected", "TabContainer", box(Color(0.07, 0.075, 0.09), Color(0.2, 0.21, 0.24)))
	t.set_stylebox("tab_hovered", "TabContainer", box(Color(0.12, 0.12, 0.13), Color(0.5, 0.4, 0.25)))
	return t

static func make_label(text: String, size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func menu_button(text: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(340.0, 52.0)
	b.add_theme_font_size_override("font_size", 24)
	return b

# A titled panel around `content` with a BACK button underneath.
static func framed(title: String, content: Control, back_cb: Callable) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 18)
	panel.add_child(margin)
	var box_c: VBoxContainer = VBoxContainer.new()
	box_c.add_theme_constant_override("separation", 10)
	margin.add_child(box_c)
	box_c.add_child(make_label(title, 32, AMBER))
	box_c.add_child(content)
	box_c.add_child(HSeparator.new())
	var back: Button = menu_button("BACK")
	back.custom_minimum_size = Vector2(0.0, 44.0)
	back.pressed.connect(back_cb)
	box_c.add_child(back)
	return panel
