class_name CityMap extends Control
## The whole city from above, opened with M. Buildings are the real footprints, so what is on the map is what is on the street.
## Drag or use the stick to move, wheel or triggers to zoom, click or press A to set a waypoint.
const INK := Color(0.030, 0.036, 0.046)
const ROAD := Color(0.190, 0.205, 0.235)
const AVENUE := Color(0.245, 0.262, 0.298)
const PAVE := Color(0.062, 0.070, 0.086)
const NAMES := {1: "Picture house", 3: "Warehouses", 4: "Car park", 5: "Park", 6: "Gas station", 7: "Building site", 8: "Ball court", 9: "Towers", 11: "Market", 12: "Hotel"}

var city: City
var sheet: Control           # the drawn city; moved and scaled as a whole, so it is only drawn once
var pins: Control            # everything that changes
var zoom := 1.0
var centre := Vector2.ZERO   # world x, z in the middle of the screen
var cursor := Vector2.ZERO
var moved := 0.0
var feet := {}               # building footprints per block kind: [Rect2, height]
var hint: Label
var title: Label


func setup(c: City) -> void:
	city = c
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	visible = false
	for m in c.makers:
		feet[m.kind] = _prints(m.solid)
	feet[-1] = _prints(c.solid)
	var back := ColorRect.new()
	back.color = INK
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	sheet = Control.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.draw.connect(_draw_city)
	add_child(sheet)
	pins = Control.new()
	pins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pins.draw.connect(_draw_pins)
	add_child(pins)
	title = Style.label("", 40, "Oswald")
	title.position = Vector2(64, 40)
	add_child(title)
	hint = Style.label("", 24, "BarlowCond", Style.DIM)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(64, -64)
	hint.offset_left = 64
	hint.offset_top = -64
	add_child(hint)
	Game.mode_changed.connect(func(_m: int) -> void:
		if visible and Game.mode != Game.Mode.PAUSE:
			visible = false)


func _prints(boxes: Array[AABB]) -> Array:
	var out := []
	for b in boxes:
		out.append([Rect2(b.position.x, b.position.z, b.size.x, b.size.z), b.size.y])
	return out


func open() -> void:
	Game.set_mode(Game.Mode.PAUSE)
	visible = true
	var p := Game.player_pos()
	zoom = maxf(_least(), 2.0)
	centre = Vector2(p.x, p.z)
	cursor = size * 0.5
	moved = 0.0
	Sfx.ui("ui", -14.0, 1.2)
	_place()


func close() -> void:
	visible = false
	Game.set_mode(Game.Mode.PLAY)


## The zoom at which the whole city just fits.
func _least() -> float:
	return minf((size.x - 80.0) / (City.EX * 2.0 + 90.0), (size.y - 90.0) / (City.EZ * 2.0 + 90.0))


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("map"):
		if visible:
			close()
		elif Game.mode == Game.Mode.PLAY:
			open()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if not visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
	elif event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		cursor = _local(b.position)
		if b.button_index == MOUSE_BUTTON_WHEEL_UP and b.pressed:
			_zoom_at(1.18, cursor)
		elif b.button_index == MOUSE_BUTTON_WHEEL_DOWN and b.pressed:
			_zoom_at(1.0 / 1.18, cursor)
		elif b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				moved = 0.0
			elif moved < 6.0:
				_mark(cursor)
		elif b.button_index == MOUSE_BUTTON_RIGHT and b.pressed:
			Game.world.mission.waypoint = Vector3.INF
	elif event is InputEventMouseMotion:
		var m := event as InputEventMouseMotion
		cursor = _local(m.position)
		if m.button_mask & MOUSE_BUTTON_MASK_LEFT:
			var by := m.relative * (cursor / m.position if m.position.x > 1.0 and m.position.y > 1.0 else Vector2.ONE)
			moved += by.length()
			centre -= by / zoom
	elif event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A and event.pressed:
		_mark(size * 0.5)
	get_viewport().set_input_as_handled()


func _local(at: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * at


func _zoom_at(k: float, at: Vector2) -> void:
	var under := to_world(at)
	zoom = clampf(zoom * k, _least(), 9.0)
	centre += under - to_world(at)


func to_world(at: Vector2) -> Vector2:
	return centre + (at - size * 0.5) / zoom


func to_screen(q: Vector2) -> Vector2:
	return size * 0.5 + (q - centre) * zoom


## Puts the waypoint on the street nearest to the click, or takes it away when clicked again.
func _mark(at: Vector2) -> void:
	var m := Game.world.mission
	if m.waypoint != Vector3.INF and to_screen(Vector2(m.waypoint.x, m.waypoint.z)).distance_to(at) < 22.0:
		m.waypoint = Vector3.INF
		return
	var q := to_world(at)
	var ax := clampf(City.avenue_x(q.x), -City.EX, City.EX)
	var az := clampf(City.street_z(q.y), -City.EZ, City.EZ)
	q = Vector2(ax, clampf(q.y, -City.EZ, City.EZ)) if absf(q.x - ax) < absf(q.y - az) else Vector2(clampf(q.x, -City.EX, City.EX), az)
	m.waypoint = Vector3(q.x, 1.6, q.y)
	Sfx.ui("ui", -12.0, 1.4)


func _process(dt: float) -> void:
	if not visible:
		return
	var stick := Vector2(Input.get_axis("look_l", "look_r"), Input.get_axis("look_u", "look_d")) + Input.get_vector("left", "right", "fwd", "back")
	centre += stick * dt * 900.0 / zoom
	if Game.using_pad:
		cursor = size * 0.5
		var z := Input.get_action_strength("gas") - Input.get_action_strength("brake")
		if absf(z) > 0.1:
			_zoom_at(1.0 + z * dt * 1.6, cursor)
	_place()


func _place() -> void:
	var room := Vector2(maxf(0.0, City.EX + 45.0 - size.x * 0.5 / zoom), maxf(0.0, City.EZ + 45.0 - (size.y * 0.5 - 20.0) / zoom))
	centre = centre.clamp(-room, room)
	sheet.scale = Vector2.ONE * zoom
	sheet.position = to_screen(Vector2.ZERO)
	var m := Game.world.mission
	title.text = "Free Roam   $%s" % Style.money(Save.cash) if m.roaming() else ("Night %d: %s" % [m.night, m.objective] if m.objective != "" else Nights.LIST[m.night - 1].title)
	hint.text = "Stick: move    Triggers: zoom    A: set a waypoint    D-pad up: close" if Game.using_pad else "Drag: move    Wheel: zoom    Click: set a waypoint    Right click: clear it    M: close"
	pins.queue_redraw()


# ---------------------------------------------------------------- the city itself, in metres

func _draw_city() -> void:
	var reach := Vector2(City.EX, City.EZ)
	var hw := City.RW * 0.5
	sheet.draw_rect(Rect2(-reach - Vector2(hw, hw), (reach + Vector2(hw, hw)) * 2.0), ROAD)
	for i in range(-City.EDGE - 1, City.EDGE + 1):
		var x := City.CX + i * City.PX
		sheet.draw_rect(Rect2(x - hw, -reach.y - hw, City.RW, reach.y * 2.0 + City.RW), AVENUE)
	for cx in range(-City.EDGE, City.EDGE + 1):
		for cz in range(-City.EDGE, City.EDGE + 1):
			_draw_block(Vector2i(cx, cz))
	# centre lines
	for i in range(-City.EDGE - 1, City.EDGE + 1):
		var x := City.CX + i * City.PX
		sheet.draw_line(Vector2(x, -reach.y), Vector2(x, reach.y), Color(0.75, 0.55, 0.15, 0.30), 0.7)
	for j in range(-City.EDGE - 1, City.EDGE + 1):
		var z := City.CZ + j * City.PZ
		sheet.draw_line(Vector2(-reach.x, z), Vector2(reach.x, z), Color(0.75, 0.55, 0.15, 0.22), 0.7)
	# the closures round the edge
	for i in range(-City.EDGE - 1, City.EDGE + 1):
		for s: float in [-1.0, 1.0]:
			_barrier(Vector2(City.CX + i * City.PX, s * (reach.y + 9.0)), true)
	for j in range(-City.EDGE - 1, City.EDGE + 1):
		for s: float in [-1.0, 1.0]:
			_barrier(Vector2(s * (reach.x + 9.0), City.CZ + j * City.PZ), false)


func _barrier(at: Vector2, across_x: bool) -> void:
	for k in 4:
		var o := Vector2(-6.0 + k * 3.0, -0.8) if across_x else Vector2(-0.8, -6.0 + k * 3.0)
		sheet.draw_rect(Rect2(at + o, Vector2(3.0, 1.6) if across_x else Vector2(1.6, 3.0)), Style.SODIUM if k % 2 == 0 else Style.PALE)


func _draw_block(c: Vector2i) -> void:
	var o3 := City.cell_pos(c)
	var o := Vector2(o3.x, o3.z)
	var whole := Rect2(o - Vector2(City.BX, City.BZ), Vector2(City.BX, City.BZ) * 2.0)
	sheet.draw_rect(whole, PAVE.lightened(0.10))
	sheet.draw_rect(whole.grow(-City.SW), PAVE)
	var hand := City.by_hand(c)
	var kind := -1 if hand and c == Vector2i.ZERO else City.kind_at(c)
	var turned := posmod(c.x * 7 + c.y * 11 + c.x * c.y, 2) == 1 and not hand
	var flip := -1.0 if turned else 1.0
	var open := Rect2()
	match kind:
		4: open = Rect2(-56, 2, 112, 28)
		5: open = Rect2(-56, -30, 112, 60)
		6, 7, 8: open = Rect2(-56, -16 if kind == 6 else 0, 112, 46 if kind == 6 else 30)
	if open.size != Vector2.ZERO:
		var col := Color(0.070, 0.180, 0.110) if kind == 5 else (Color(0.150, 0.162, 0.182) if kind in [4, 6] else (Color(0.230, 0.175, 0.100) if kind == 7 else Color(0.090, 0.140, 0.190)))
		sheet.draw_rect(_put(open, o, flip), col)
	if kind == 5:
		for i in 12:
			sheet.draw_circle(o + Vector2(-48.0 + (i % 6) * 19.0, -16.0 if i < 6 else 16.0), 4.6, Color(0.110, 0.270, 0.160))
	elif kind == 8:
		sheet.draw_rect(_put(Rect2(-14, 4, 28, 22), o, flip), Color(0.30, 0.34, 0.38, 0.6), false, 0.6)
	elif kind == 4:
		for i in 17:
			sheet.draw_line(o + Vector2(-48 + i * 6, 5) * flip, o + Vector2(-48 + i * 6, 10) * flip, Color(1, 1, 1, 0.22), 0.4)
	var prints: Array = feet[-1] if hand else feet.get(kind, [])
	for f: Array in prints:
		var r: Rect2 = f[0]
		if hand:
			if City.cell_of(Vector3(r.get_center().x, 0, r.get_center().y)) != c:
				continue
			_house(r, f[1])
		else:
			_house(_put(r, o, flip), f[1])


func _put(r: Rect2, o: Vector2, flip: float) -> Rect2:
	return Rect2(o + r.position, r.size) if flip > 0.0 else Rect2(o - r.end, r.size)


## A roof from above: taller is lighter, with a shadow to one side.
func _house(r: Rect2, h: float) -> void:
	var k := clampf(h / 48.0, 0.12, 1.0)
	sheet.draw_rect(Rect2(r.position + Vector2(1.0, 1.0) * (0.8 + k * 2.4), r.size), Color(0, 0, 0, 0.45))
	var roof := Color(0.27, 0.285, 0.32).lerp(Color(0.62, 0.65, 0.70), k)
	sheet.draw_rect(r, roof)
	sheet.draw_rect(r.grow(-0.9), roof.darkened(0.16))


# ---------------------------------------------------------------- names, people, places

func _draw_pins() -> void:
	var w := Game.world
	if w == null or w.player == null:
		return
	var m := w.mission
	var f := Style.font("BarlowCond")
	var fb := Style.font("BarlowCondBold")
	var frame := Rect2(Vector2.ZERO, size)
	# street names, once they fit
	if zoom > 1.0:
		for j in range(-City.EDGE - 1, City.EDGE + 1):
			var z := City.CZ + j * City.PZ
			for i in range(-City.EDGE, City.EDGE + 1, 2):
				var at := to_screen(Vector2(i * City.PX, z))
				if frame.grow(80).has_point(at):
					pins.draw_string(f, at + Vector2(-80, 5), City.street_name(j), HORIZONTAL_ALIGNMENT_CENTER, 160, 16, Color(Style.PALE, 0.6))
		for i in range(-City.EDGE - 1, City.EDGE + 1):
			var x := City.CX + i * City.PX
			for j in range(-City.EDGE, City.EDGE + 1, 3):
				var at := to_screen(Vector2(x, j * City.PZ))
				if frame.grow(80).has_point(at):
					pins.draw_set_transform(at, -PI * 0.5)
					pins.draw_string(f, Vector2(-80, 5), City.AVENUES[posmod(i, City.AVENUES.size())], HORIZONTAL_ALIGNMENT_CENTER, 160, 16, Color(Style.PALE, 0.6))
					pins.draw_set_transform(Vector2.ZERO)
	for cx in range(-City.EDGE, City.EDGE + 1):
		for cz in range(-City.EDGE, City.EDGE + 1):
			var c := Vector2i(cx, cz)
			var kind := City.kind_at(c)
			if City.by_hand(c) or not NAMES.has(kind):
				continue
			var at := to_screen(Vector2(cx * City.PX, cz * City.PZ))
			if frame.grow(40).has_point(at):
				if zoom > 1.5:
					pins.draw_string_outline(fb, at + Vector2(-90, 6), NAMES[kind], HORIZONTAL_ALIGNMENT_CENTER, 180, 17, 5, Color(INK, 0.8))
					pins.draw_string(fb, at + Vector2(-90, 6), NAMES[kind], HORIZONTAL_ALIGNMENT_CENTER, 180, 17, Color(0.72, 0.78, 0.86, 0.85))
	_place_pin(Vector2(Mission.YARD.x, Mission.YARD.z), "Kessler Towing", Style.PALE, frame)
	_place_pin(Vector2(Mission.ALLEY.x, Mission.ALLEY.z), "Delancey Auto Glass", Style.PALE, frame)
	_place_pin(Vector2(w.city.payphone_pos.x, w.city.payphone_pos.z), "Payphone", Style.PALE, frame)
	var me := Vector2(w.player.where().x, w.player.where().z)
	for q: Array in [[m.waypoint, Style.COP_BLUE], [m.marker, Style.SODIUM]]:
		if q[0] == Vector3.INF:
			continue
		var to := Vector2(q[0].x, q[0].z)
		var line := PackedVector2Array()
		for k: Vector2 in _way(me, to):
			line.append(to_screen(k))
		pins.draw_polyline(line, Color(q[1], 0.75), 4.0, true)
		var at := to_screen(to).clamp(Vector2(30, 90), size - Vector2(30, 90))
		var beat := 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
		pins.draw_circle(at, 15.0 * beat, Color(q[1], 0.22))
		pins.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -11), at + Vector2(10, 0), at + Vector2(0, 11), at + Vector2(-10, 0)]), q[1])
	var tow := w.traffic.tow
	if is_instance_valid(tow) and w.player.car != tow:
		_place_pin(Vector2(tow.global_position.x, tow.global_position.z), "Your truck" if tow.global_position.distance_to(Mission.YARD) > 45.0 else "", Style.SODIUM, frame, true)
	if Game.wanted > 0:
		for u in w.police.units:
			if is_instance_valid(u):
				var at := to_screen(Vector2(u.global_position.x, u.global_position.z))
				pins.draw_circle(at, 7.0, Style.COP_BLUE if fmod(Time.get_ticks_msec() * 0.004, 1.0) < 0.5 else Style.BLOOD)
	pins.draw_rect(Rect2(0, 0, size.x, 104), Color(INK, 0.82))
	pins.draw_rect(Rect2(0, size.y - 78, size.x, 78), Color(INK, 0.82))
	# the player: an arrow the way they face
	var yaw := w.player.car.global_rotation.y if w.player.car else w.player.cam.yaw
	var at := to_screen(me)
	var d := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(-d.y, d.x)
	pins.draw_circle(at, 21.0, Color(1, 1, 1, 0.13))
	pins.draw_colored_polygon(PackedVector2Array([at + d * 17.0, at - d * 11.0 + side * 11.0, at - d * 5.0, at - d * 11.0 - side * 11.0]), Color.WHITE)


func _place_pin(q: Vector2, text: String, tint: Color, frame: Rect2, always := false) -> void:
	var at := to_screen(q)
	if not frame.has_point(at):
		return
	pins.draw_circle(at, 6.5, INK)
	pins.draw_circle(at, 4.5, tint)
	if zoom > 1.5 or always:
		var f := Style.font("BarlowCondBold")
		pins.draw_string_outline(f, at + Vector2(12, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(INK, 0.9))
		pins.draw_string(f, at + Vector2(12, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, tint)


## A route along the streets: out to the nearest street, along it, one corner, and in.
func _way(a: Vector2, b: Vector2) -> Array[Vector2]:
	var on_road := func(q: Vector2) -> Vector2:
		var ax := clampf(City.avenue_x(q.x), -City.EX, City.EX)
		var az := clampf(City.street_z(q.y), -City.EZ, City.EZ)
		return Vector2(ax, q.y) if absf(q.x - ax) < absf(q.y - az) else Vector2(q.x, az)
	if absf(a.x - b.x) < 70.0 and absf(a.y - b.y) < 45.0:
		return [a, b]
	var p: Vector2 = on_road.call(a)
	var q: Vector2 = on_road.call(b)
	var p_ns := absf(p.x - City.avenue_x(p.x)) < 0.1 # standing on an avenue
	var q_ns := absf(q.x - City.avenue_x(q.x)) < 0.1
	if p_ns and q_ns and absf(p.x - q.x) > 1.0:
		var z := clampf(City.street_z((p.y + q.y) * 0.5), -City.EZ, City.EZ)
		return [a, p, Vector2(p.x, z), Vector2(q.x, z), q, b]
	if not p_ns and not q_ns and absf(p.y - q.y) > 1.0:
		var x := clampf(City.avenue_x((p.x + q.x) * 0.5), -City.EX, City.EX)
		return [a, p, Vector2(x, p.y), Vector2(x, q.y), q, b]
	return [a, p, Vector2(p.x, q.y) if p_ns else Vector2(q.x, p.y), q, b]
