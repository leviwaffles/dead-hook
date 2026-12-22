class_name Style
## Shared type and colours for every screen.
const SODIUM := Color(1.0, 0.56, 0.18)
const PALE := Color(0.86, 0.89, 0.92)
const DIM := Color(0.86, 0.89, 0.92, 0.55)
const BLOOD := Color(0.80, 0.10, 0.07)
const COP_BLUE := Color(0.32, 0.52, 1.0)


## 31500 -> "31,500"
static func money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-" if n < 0 else "") + s + out


static func font(n: String) -> Font:
	return load("res://assets/fonts/%s.ttf" % n)


static func label(text: String, size: int, face := "BarlowCond", color := PALE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(face))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, action: Callable, size := 40) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", font("BarlowCondBold"))
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", DIM)
	for state: String in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, SODIUM)
	for box: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var s := StyleBoxEmpty.new()
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		b.add_theme_stylebox_override(box, s)
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func() -> void: Sfx.ui("ui", -20.0, 1.0))
	b.pressed.connect(func() -> void:
		Sfx.ui("ui", -12.0, 0.8)
		action.call())
	return b
