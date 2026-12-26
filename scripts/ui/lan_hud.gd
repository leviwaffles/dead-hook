class_name LanHud extends Control
## What only a game on the network needs on the screen: where the others are, what they say, and a line to answer in.
const KEEP := 9.0
var lines: Array = []            # {who, color, text, t}
var edit: LineEdit
var typing := false
var font: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = Style.font("BarlowCond")
	edit = LineEdit.new()
	edit.visible = false
	edit.max_length = 120
	edit.placeholder_text = "Say something"
	edit.add_theme_font_override("font", font)
	edit.add_theme_font_size_override("font_size", 26)
	add_child(edit)
	edit.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	edit.offset_left = 64
	edit.offset_top = -330
	edit.offset_right = 624
	edit.offset_bottom = -288
	edit.text_submitted.connect(_say)
	Lobby.me.said.connect(func(who: String, color: Color, text: String) -> void:
		lines.append({"who": who, "color": color, "text": text, "t": KEEP})
		if lines.size() > 7:
			lines.pop_front())


func _input(e: InputEvent) -> void:
	if Net.me == null or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if typing:
		if e.keycode == KEY_ESCAPE:
			_shut()
			get_viewport().set_input_as_handled()
	elif e.keycode in [KEY_ENTER, KEY_KP_ENTER] and Game.mode in [Game.Mode.PLAY, Game.Mode.DEAD, Game.Mode.BUSTED]:
		open()
		get_viewport().set_input_as_handled()


func open() -> void:
	typing = true
	Controls.mute(true)
	edit.text = ""
	edit.visible = true
	edit.grab_focus.call_deferred()


func _say(t: String) -> void:
	var q := t.strip_edges()
	if q != "" and Lobby.me.net:
		Lobby.me.say(str(Lobby.me.net.card.name), q)
	_shut()


func _shut() -> void:
	if not typing:
		return
	typing = false
	edit.release_focus()
	edit.visible = false
	Controls.mute(false)


func _process(dt: float) -> void:
	visible = Net.me != null and Game.playing()
	if not visible:
		if typing:
			_shut()
		lines.clear()
		return
	for l: Dictionary in lines:
		l.t -= dt
	lines = lines.filter(func(l: Dictionary) -> bool: return l.t > 0.0)
	if typing and Game.mode == Game.Mode.PAUSE:
		_shut()
	queue_redraw()


func _draw() -> void:
	if Net.me == null or Game.mode == Game.Mode.PAUSE and false:
		return
	var y := size.y - 344.0
	for i in range(lines.size() - 1, -1, -1):
		var l: Dictionary = lines[i]
		var a := clampf(l.t, 0.0, 1.0) * 0.82
		var x := 64.0
		if l.who != "":
			var c: Color = l.color
			draw_string_outline(font, Vector2(x, y), l.who, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 5, Color(0, 0, 0, a * 0.7))
			draw_string(font, Vector2(x, y), l.who, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(c, a))
			x += font.get_string_size(l.who, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 12.0
		draw_string_outline(font, Vector2(x, y), l.text, HORIZONTAL_ALIGNMENT_LEFT, 620, 24, 5, Color(0, 0, 0, a * 0.7))
		draw_string(font, Vector2(x, y), l.text, HORIZONTAL_ALIGNMENT_LEFT, 620, 24, Color(Style.PALE, a))
		y -= 30.0
	if Mates.me and Mates.me.down:
		var t := Mates.me.words()
		draw_string_outline(font, Vector2(0, size.y - 190), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, 6, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(0, size.y - 190), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, Style.PALE)
	if Ask.me and Ask.me.words() != "":
		var t := Ask.me.words()
		draw_string_outline(font, Vector2(0, 128), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, 6, Color(0, 0, 0, 0.8))
		draw_string(font, Vector2(0, 128), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, Style.SODIUM)
	var cam := get_viewport().get_camera_3d()
	if cam == null or Game.mode == Game.Mode.PAUSE:
		return
	for n: Nick in Net.me.nicks.values():
		if n.buf.is_empty():
			continue
		_arrow(cam, n)


## At the edge of the screen, for whoever can't be seen: which way, and how far.
func _arrow(cam: Camera3D, n: Nick) -> void:
	var at := n.where() + Vector3.UP * 1.6
	var far := cam.global_position.distance_to(at)
	var here := cam.is_position_behind(at)
	var p := cam.unproject_position(at)
	var frame := Rect2(Vector2.ZERO, size).grow(-54.0)
	var c: Color = Net.me.cards.get(n.id, {}).get("color", Color.WHITE)
	if not here and frame.has_point(p):
		if far < 60.0:
			return
		_tag(p, c, "%s %d m" % [n.label.text, roundi(far)], 0.40)
		return
	var l := cam.global_transform.affine_inverse() * at
	var way := Vector2(l.x, -l.y * 0.35).normalized() if here or absf(l.x) > 0.01 else Vector2.RIGHT
	if here and absf(way.x) < 0.3:
		way = Vector2(signf(l.x) if l.x != 0.0 else 1.0, 0.2).normalized()
	var mid := size * 0.5
	var k := minf(absf((frame.size.x * 0.5) / way.x) if absf(way.x) > 0.001 else 1e9, absf((frame.size.y * 0.5) / way.y) if absf(way.y) > 0.001 else 1e9)
	var q := mid + way * k
	var s := way.orthogonal()
	draw_colored_polygon(PackedVector2Array([q + way * 12.0, q - way * 5.0 + s * 8.0, q - way * 5.0 - s * 8.0]), Color(c, 0.5))
	_tag(q - way * 26.0, c, "%d m" % roundi(far), 0.45)


func _tag(p: Vector2, c: Color, t: String, a: float) -> void:
	draw_string_outline(font, p + Vector2(-60, 6), t, HORIZONTAL_ALIGNMENT_CENTER, 120, 19, 5, Color(0, 0, 0, a * 0.8))
	draw_string(font, p + Vector2(-60, 6), t, HORIZONTAL_ALIGNMENT_CENTER, 120, 19, Color(c, a))
