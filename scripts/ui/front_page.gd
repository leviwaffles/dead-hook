class_name FrontPage extends Control
## The newspaper as it lies on the table. Any key puts it away.
signal closed
const INK := Color(0.09, 0.085, 0.08)
const PAGE := Color(0.82, 0.79, 0.71)
var paper := {}
var photo: Texture2D
var gray: ShaderMaterial
var age := 0.0


func _init(p: Dictionary) -> void:
	paper = p
	photo = Newspaper.picture(p)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	if photo: # coarse black and white, the way it comes off the press
		var t := TextureRect.new()
		t.texture = photo
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gray = ShaderMaterial.new()
		gray.shader = Shader.new()
		gray.shader.code = "shader_type canvas_item;\nvoid fragment(){\nvec3 c=texture(TEXTURE,UV).rgb;\nfloat l=pow(clamp(dot(c,vec3(.3,.59,.11))*1.9+.04,0.,1.),.72);\nvec2 p=mat2(vec2(.707,.707),vec2(-.707,.707))*(FRAGCOORD.xy/3.2);\nfloat d=(sin(p.x*3.1416)*sin(p.y*3.1416)+1.)*.5;\nl=smoothstep(d-.42,d+.42,l*1.12-.06);\nCOLOR=vec4(mix(vec3(.09,.085,.08),vec3(.80,.77,.69),l),1.);}"
		t.material = gray
		t.name = "photo"
		add_child(t)
	if DisplayServer.get_name() != "headless":
		Sfx.ui("step_2", -12.0, 1.8)


func _process(dt: float) -> void:
	age += dt
	var s := _sheet()
	if photo:
		var t: TextureRect = get_node("photo")
		t.position = s.position + Vector2(s.size.x * 0.05, s.size.y * 0.415)
		t.size = Vector2(s.size.x * 0.56, s.size.y * 0.36)
	modulate.a = clampf(age * 4.0, 0.0, 1.0)
	queue_redraw()


func _sheet() -> Rect2:
	var h := size.y * 0.90
	var w := h * 0.80
	return Rect2((size - Vector2(w, h)) * 0.5, Vector2(w, h))


func _unhandled_input(e: InputEvent) -> void:
	if age > 0.25 and e.is_pressed() and not e.is_echo() and (e is InputEventKey or e is InputEventMouseButton or e is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		_close()


func _gui_input(e: InputEvent) -> void:
	if age > 0.25 and e is InputEventMouseButton and e.pressed:
		accept_event()
		_close()


func _close() -> void:
	set_process(false)
	closed.emit()
	queue_free()


## Text set in lines of a width; returns where it ends.
func _type(text: String, face: String, at: Vector2, w: float, px: int, lead := 1.16, align := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	var f := Style.font(face)
	var y := at.y
	var line := ""
	for word: String in (text + " \n").split(" "):
		var next := (line + " " + word).strip_edges()
		if word == "\n" or f.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
			y += px * lead
			draw_string(f, Vector2(at.x, y), line, align, w, px, INK)
			line = "" if word == "\n" else word
		else:
			line = next
	return y


## The largest size at which a headline fits its place.
func _fit(text: String, face: String, w: float, h: float, most: int) -> int:
	var f := Style.font(face)
	var px := most
	while px > 18:
		var lines := 1
		var line := ""
		var wide := false
		for word: String in text.split(" "):
			var next := (line + " " + word).strip_edges()
			if f.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
				lines += 1
				line = word
				wide = wide or f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w
			else:
				line = next
		if not wide and lines * px * 1.10 <= h:
			break
		px -= 2
	return px


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.009, 0.011, 0.93))
	var s := _sheet()
	var u := s.size.y / 900.0
	draw_rect(Rect2(s.position + Vector2(10, 14) * u, s.size), Color(0, 0, 0, 0.45))
	draw_rect(s, PAGE)
	draw_rect(Rect2(s.position + Vector2(0, s.size.y * 0.5), Vector2(s.size.x, 1.5 * u)), Color(0, 0, 0, 0.10)) # the fold
	var x := s.position.x + s.size.x * 0.05
	var w := s.size.x * 0.90
	var y := s.position.y + 24.0 * u
	y = _type(Newspaper.NAME, "Limelight", Vector2(x, y), w, int(58 * u), 0.98, HORIZONTAL_ALIGNMENT_CENTER) + 16.0 * u
	draw_rect(Rect2(x, y, w, 2.5 * u), INK)
	var small := Style.font("BarlowCond")
	draw_string(small, Vector2(x, y + 20 * u), "No. %d" % (4100 + int(paper.no)), HORIZONTAL_ALIGNMENT_LEFT, w, int(17 * u), INK)
	draw_string(small, Vector2(x, y + 20 * u), "New York, 199X. Rain.", HORIZONTAL_ALIGNMENT_CENTER, w, int(17 * u), INK)
	draw_string(small, Vector2(x, y + 20 * u), "35 cents", HORIZONTAL_ALIGNMENT_RIGHT, w, int(17 * u), INK)
	draw_rect(Rect2(x, y + 27 * u, w, 1.2 * u), INK)
	var top := y + 34.0 * u
	var px := _fit(paper.head, "Oswald", w, s.position.y + s.size.y * 0.40 - top, int(84 * u))
	_type(paper.head, "Oswald", Vector2(x, top - px * 0.10), w, px, 1.10)
	var pic := Rect2(s.position + Vector2(s.size.x * 0.05, s.size.y * 0.415), Vector2(s.size.x * 0.56, s.size.y * 0.36))
	if photo == null:
		draw_rect(pic, Color(0.42, 0.40, 0.36))
		draw_string(small, pic.position + Vector2(0, pic.size.y * 0.5), "Our photographer slept in.", HORIZONTAL_ALIGNMENT_CENTER, pic.size.x, int(20 * u), PAGE)
	draw_string(small, pic.position + Vector2(0, pic.size.y + 19 * u), "Last night. Photo: a reader who wishes to remain dry.", HORIZONTAL_ALIGNMENT_LEFT, pic.size.x, int(15 * u), Color(INK, 0.75))
	var cx := pic.end.x + s.size.x * 0.028
	var cw := x + w - cx
	draw_rect(Rect2(cx - s.size.x * 0.014, pic.position.y, 1.0 * u, pic.size.y), Color(INK, 0.4))
	var e := _type(paper.text, "BarlowCondBold", Vector2(cx, pic.position.y - 6 * u), cw, int(25 * u), 1.18)
	_type(paper.more, "BarlowCond", Vector2(cx, e + 8 * u), cw, int(22 * u), 1.20)
	var by := pic.end.y + 34.0 * u
	draw_rect(Rect2(x, by, w, 1.2 * u), INK)
	draw_string(Style.font("BarlowCondBold"), Vector2(x, by + 28 * u), "ALSO IN THE CITY", HORIZONTAL_ALIGNMENT_LEFT, w, int(20 * u), INK)
	_type(paper.small, "BarlowCond", Vector2(x, by + 32 * u), w, int(26 * u), 1.18)
	if age > 0.8:
		draw_string(small, Vector2(0, size.y - size.y * 0.018), "Any key", HORIZONTAL_ALIGNMENT_CENTER, size.x, int(19 * u), Style.DIM)
