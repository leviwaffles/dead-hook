class_name CityMap extends Control
## The whole city from above, opened with M. The picture is the city itself: every kind of block was photographed from straight overhead
## (tools/map-photos.sh) and is laid out here exactly as it stands in the streets, with the traffic that is out there right now on top.
## Drag or use the stick to move, wheel or triggers to zoom, click or press A to set a waypoint.
const INK := Color(0.030, 0.036, 0.046)
const ROAD := Color(0.190, 0.205, 0.235)
const AVENUE := Color(0.245, 0.262, 0.298)
const PAVE := Color(0.062, 0.070, 0.086)
const JOB_TINTS := {"derby": Color(0.80, 0.55, 0.30), "dice": Color(0.93, 0.90, 0.82), "fights": Color(0.86, 0.16, 0.12), "race": Color(0.98, 0.80, 0.12), "shop": Color(0.20, 0.82, 0.90), "food": Color(0.42, 0.82, 0.32), "bounty": Color(0.93, 0.45, 0.62), "courier": Color(0.66, 0.48, 0.98), "tow": Color(0.98, 0.64, 0.20)}
const FILTERS := ["showing everything", "crimes only", "jobs only", "streets only"]
const NAMES := {1: "Movie theater", 3: "Warehouses", 4: "Parking lot", 5: "Park", 6: "Gas station", 7: "Construction site", 8: "Basketball court", 9: "Apartment towers", 11: "Market", 12: "Hotel"}

var city: City
const PHOTO := "res://assets/tex/citymap_c.webp"
const PHOTO_COLS := 4
const PHOTO_PIER := "res://assets/tex/citymap_pier_c.webp"
const PIER := Rect2(-118.0, City.EZ + 6.0, 236.0, 143.0)
const WATER := Color(0.030, 0.044, 0.060)
var pier: Texture2D
var photo: Texture2D         # one aerial picture per block kind, then the three story blocks
var ways: Control            # streets drawn over the photograph; they fade as you come closer
var sheet: Control           # the drawn city; moved and scaled as a whole, so it is only drawn once
var pins: Control            # everything that changes
var zoom := 1.0
var centre := Vector2.ZERO   # world x, z in the middle of the screen
var cursor := Vector2.ZERO
var moved := 0.0
var feet := {}               # building footprints per block kind: [Rect2, height]
var hint: Label
var side: Control            # places to go, at the right: see Places
var title: Label
var line: LineMap            # the subway instead of the city, for somebody who is down there
static var me: CityMap
var route: Array = []         # corners picked for a race, the start first
var route_n := 0
var route_done := Callable()


## Opened to pick corners for a race: click a crossing to add it, the last one again to take it back.
func pick_corners(from: Vector2i, n: int, done: Callable) -> void:
	await get_tree().process_frame # the page that asked for it closes first
	route = [from]
	route_n = n
	route_done = done
	open()


func _corner(at: Vector2) -> void:
	var q := to_world(at)
	var c := Cup.corner_at(Vector3(q.x, 0, q.y))
	if to_screen(Vector2(Cup.crossing(c).x, Cup.crossing(c).z)).distance_to(at) > maxf(34.0, 30.0 * zoom) or not City.inside(Cup.crossing(c), 1.0):
		return
	if route.size() > 1 and route[-1] == c:
		route.pop_back()
		Sfx.ui("ui", -12.0, 0.9)
		return
	if c in route:
		return
	route.append(c)
	Sfx.ui("ui", -10.0, 1.4)
	if route.size() > route_n:
		var list := route.slice(1)
		var done := route_done
		close()
		done.call(list)


func setup(c: City) -> void:
	me = self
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
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ResourceLoader.exists(PHOTO):
		photo = load(PHOTO)
	if ResourceLoader.exists(PHOTO_PIER):
		pier = load(PHOTO_PIER)
	add_child(sheet)
	ways = Control.new()
	ways.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ways.draw.connect(_draw_ways)
	add_child(ways)
	pins = Control.new()
	pins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pins.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pins.draw.connect(_draw_pins)
	add_child(pins)
	side = Places.new(self)
	add_child(side)
	line = LineMap.new()
	add_child(line)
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
	side.fill()
	_subway(LineMap.wanted() and not route_done.is_valid())
	Hints.done("map")
	Sfx.ui("ui", -14.0, 1.2)
	_place()


## The subway or the city. V, or a click of the right stick, goes from one to the other below the street.
func _subway(on: bool) -> void:
	line.visible = on
	for n: Control in [sheet, ways, pins, side]:
		n.visible = not on


func close() -> void:
	visible = false
	route_done = Callable()
	Game.set_mode(Game.Mode.PLAY)


## The zoom at which the whole city just fits.
func _least() -> float:
	return minf((size.x - 80.0) / (City.EX * 2.0 + 90.0), (size.y - 212.0) / (City.EZ * 2.0 + 30.0))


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
	elif (line.visible or LineMap.wanted()) and not route_done.is_valid() and ((event is InputEventKey and event.keycode == KEY_V and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_RIGHT_STICK and event.pressed)):
		_subway(not line.visible)
		Sfx.ui("ui", -12.0, 1.2)
	elif line.visible: # nothing to pick on it
		pass
	elif side.takes(event):
		pass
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
			elif moved < 6.0 and route_done.is_valid():
				_corner(cursor)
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
		if route_done.is_valid():
			_corner(size * 0.5)
		else:
			_mark(size * 0.5)
	elif (event is InputEventKey and event.keycode == KEY_F and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.button_index == JOY_BUTTON_X and event.pressed):
		filter = (filter + 1) % 4
		Sfx.ui("ui", -12.0, 1.2)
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
	for e: Dictionary in Finder.marks(): # a car that was marked: right to it
		if to_screen(Vector2(e.at.x, e.at.z)).distance_to(at) < 16.0:
			m.waypoint = Vector3(e.at.x, 1.6, e.at.z)
			Sfx.ui("ui", -12.0, 1.4)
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
	if line.visible:
		_place()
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
	centre = centre.clamp(-room, room + Vector2(0, 100.0))
	sheet.scale = Vector2.ONE * zoom
	sheet.position = to_screen(Vector2.ZERO)
	ways.scale = sheet.scale
	ways.position = sheet.position
	ways.modulate.a = 1.0 if photo == null else 1.0 - smoothstep(1.4, 4.5, zoom) * 0.9
	var m := Game.world.mission
	title.text = "Free Roam   $%s   Paid double: %s" % [Style.money(Save.cash), m.jobs.hot_name() if m.jobs else ""] if m.roaming() else ("Night %d: %s" % [m.night, m.objective] if m.objective != "" else Nights.LIST[m.night - 1].title)
	hint.text = "LB, RB: choose a place    Stick: move    Triggers: zoom    A: arrows to the middle    X: %s    D-pad up: close" % FILTERS[filter] if Game.using_pad else "Click a place, or anywhere on the map: arrows    Right click: no arrows    Drag: move    Wheel: zoom    F: %s    M: close" % FILTERS[filter]
	if route_done.is_valid():
		title.text = "Pick %d corners" % route_n if route.size() == 1 else "Corner %d of %d" % [route.size(), route_n]
		hint.text = "Click a crossing. The last one again takes it back. Esc: never mind" if not Game.using_pad else "Stick: move    A: the crossing in the middle    B: never mind"
	if line.visible:
		title.text = "Subway"
		hint.text = "Right stick click: city map    D-pad up: close" if Game.using_pad else "V: city map    M: close"
	elif LineMap.wanted() and not route_done.is_valid():
		hint.text += "    Right stick click: subway map" if Game.using_pad else "    V: subway map"
	pins.queue_redraw()


# ---------------------------------------------------------------- the city itself, in metres

func _draw_city() -> void:
	if photo:
		for cx in range(-City.EDGE - 1, City.EDGE + 2):
			for cz in range(-City.EDGE - 1, City.EDGE + 2):
				if cz <= City.EDGE:
					_draw_photo(Vector2i(cx, cz))
		_draw_pier()
		return
	var reach := Vector2(City.EX, City.EZ)
	var hw := City.RW * 0.5
	sheet.draw_rect(Rect2(-reach - Vector2(hw, hw), (reach + Vector2(hw, hw)) * 2.0), ROAD)
	for i in range(-City.EDGE - 1, City.EDGE + 1):
		var x := City.CX + i * City.PX
		sheet.draw_rect(Rect2(x - hw, -reach.y - hw, City.RW, reach.y * 2.0 + City.RW), AVENUE)
	for cx in range(-City.EDGE, City.EDGE + 1):
		for cz in range(-City.EDGE, City.EDGE + 1):
			_draw_block(Vector2i(cx, cz))


## The south end is the harbor, with the docks in front of it.
func _draw_pier() -> void:
	var far := City.EX + City.PX
	var z := Waterfront.WALL
	sheet.draw_rect(Rect2(-far, City.EZ + 6.0, far * 2.0, City.PZ), WATER)
	sheet.draw_rect(Rect2(-far, City.EZ + 6.0, far * 2.0, Waterfront.BANK - City.EZ - 6.0), PAVE)
	if pier:
		sheet.draw_texture_rect(pier, PIER, false)
	else:
		sheet.draw_rect(Rect2(Waterfront.WEST, z, Waterfront.EAST - Waterfront.WEST, Waterfront.QUAY - z), PAVE.lightened(0.1))


## One block as it looks from the air, turned the way it stands. Past the closures the city goes on in the dark.
func _draw_photo(c: Vector2i) -> void:
	var hand := City.by_hand(c)
	var n := 14 + c.y if hand else (7 if City.kind_at(c) == 15 else int(Block.LIKE.get(City.kind_at(c), City.kind_at(c))))
	var turned := posmod(c.x * 7 + c.y * 11 + c.x * c.y, 2) == 1 and not hand
	var tile := Vector2(photo.get_width() / float(PHOTO_COLS), photo.get_height() / 4.0)
	var from := Rect2(Vector2(n % PHOTO_COLS, n / PHOTO_COLS) * tile, tile).grow(-1.0)
	var beyond := absi(c.x) > City.EDGE or absi(c.y) > City.EDGE
	sheet.draw_set_transform(Vector2(c.x * City.PX, c.y * City.PZ), PI if turned else 0.0)
	sheet.draw_texture_rect_region(photo, Rect2(-City.PX * 0.5, -City.PZ * 0.5, City.PX, City.PZ), from, Color(0.22, 0.24, 0.30) if beyond else Color.WHITE)
	sheet.draw_set_transform(Vector2.ZERO)


func _draw_ways() -> void:
	var reach := Vector2(City.EX, City.EZ)
	if photo:
		for i in range(-City.EDGE - 1, City.EDGE + 1):
			var x := City.CX + i * City.PX
			ways.draw_line(Vector2(x, -reach.y), Vector2(x, reach.y), Color(0.62, 0.68, 0.78, 0.55), 8.0)
		for j in range(-City.EDGE - 1, City.EDGE + 1):
			var z := City.CZ + j * City.PZ
			ways.draw_line(Vector2(-reach.x, z), Vector2(reach.x, z), Color(0.62, 0.68, 0.78, 0.42), 6.0)
	# centre lines
	for i in range(-City.EDGE - 1, City.EDGE + 1):
		var x := City.CX + i * City.PX
		ways.draw_line(Vector2(x, -reach.y), Vector2(x, reach.y), Color(0.75, 0.55, 0.15, 0.30), 0.7)
	for j in range(-City.EDGE - 1, City.EDGE + 1):
		var z := City.CZ + j * City.PZ
		ways.draw_line(Vector2(-reach.x, z), Vector2(reach.x, z), Color(0.75, 0.55, 0.15, 0.22), 0.7)
	# the closures round the edge
	for i in range(-City.EDGE - 1, City.EDGE + 1):
		_barrier(Vector2(City.CX + i * City.PX, -reach.y - 9.0), true)
	for j in range(-City.EDGE - 1, City.EDGE + 1):
		for s: float in [-1.0, 1.0]:
			_barrier(Vector2(s * (reach.x + 9.0), City.CZ + j * City.PZ), false)


func _barrier(at: Vector2, across_x: bool) -> void:
	for k in 4:
		var o := Vector2(-6.0 + k * 3.0, -0.8) if across_x else Vector2(-0.8, -6.0 + k * 3.0)
		ways.draw_rect(Rect2(at + o, Vector2(3.0, 1.6) if across_x else Vector2(1.6, 3.0)), Style.SODIUM if k % 2 == 0 else Style.PALE)


func _draw_block(c: Vector2i) -> void:
	var o3 := City.cell_pos(c)
	var o := Vector2(o3.x, o3.z)
	var whole := Rect2(o - Vector2(City.BX, City.BZ), Vector2(City.BX, City.BZ) * 2.0)
	sheet.draw_rect(whole, PAVE.lightened(0.10))
	sheet.draw_rect(whole.grow(-City.SW), PAVE)
	var hand := City.by_hand(c)
	var kind := -1 if hand and c == Vector2i.ZERO else int(Block.LIKE.get(City.kind_at(c), City.kind_at(c)))
	var turned := posmod(c.x * 7 + c.y * 11 + c.x * c.y, 2) == 1 and not hand
	var flip := -1.0 if turned else 1.0
	var open := Rect2()
	match kind:
		4: open = Rect2(-56, 2, 112, 28)
		5: open = Rect2(-56, -30, 112, 60)
		15: open = Rect2(-56, -30, 112, 60)
		6, 7, 8: open = Rect2(-56, -16 if kind == 6 else 0, 112, 46 if kind == 6 else 30)
	if open.size != Vector2.ZERO:
		var col := Color(0.070, 0.180, 0.110) if kind == 5 else Color(0.200, 0.140, 0.085) if kind == 15 else (Color(0.150, 0.162, 0.182) if kind in [4, 6] else (Color(0.230, 0.175, 0.100) if kind == 7 else Color(0.090, 0.140, 0.190)))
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
	_draw_traffic(w, frame)
	# street names, once they fit
	if zoom > 1.0:
		for j in range(-City.EDGE - 1, City.EDGE + 1):
			var z := City.CZ + j * City.PZ
			for i in range(-City.EDGE, City.EDGE + 1, 2):
				var at := to_screen(Vector2(i * City.PX, z))
				if frame.grow(80).has_point(at):
					_street(at, City.street_name(j), f)
		for i in range(-City.EDGE - 1, City.EDGE + 1):
			var x := City.CX + i * City.PX
			for j in range(-City.EDGE, City.EDGE + 1, 3):
				var at := to_screen(Vector2(x, j * City.PZ))
				if frame.grow(80).has_point(at):
					pins.draw_set_transform(at, -PI * 0.5)
					_street(Vector2.ZERO, City.AVENUES[posmod(i, City.AVENUES.size())], f)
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
	if m.roaming() and m.jobs and shows("jobs"): # what there is to do, each with its own colour
		for cx in range(-City.EDGE, City.EDGE + 1):
			for cz in range(-City.EDGE, City.EDGE + 1):
				for s in Jobs.spots(w.city, Vector2i(cx, cz)):
					var at := to_screen(Vector2(s.at.x, s.at.z))
					if frame.grow(30).has_point(at):
						var r := clampf(3.0 + zoom * 2.0, 4.0, 9.0)
						pins.draw_circle(at, r + 2.0, Color(INK, 0.85))
						pins.draw_circle(at, r, JOB_TINTS[s.kind])
						if zoom > 1.5:
							pins.draw_string_outline(fb, at + Vector2(14, 6), Jobs.NAMES[s.kind], HORIZONTAL_ALIGNMENT_LEFT, 180, 18, 5, Color(INK, 0.85))
							pins.draw_string(fb, at + Vector2(14, 6), Jobs.NAMES[s.kind], HORIZONTAL_ALIGNMENT_LEFT, 180, 18, Style.PALE)
	if m.roaming() and m.crimes:
		for s: Dictionary in m.crimes.spots:
			if not shows("crimes"):
				break
			var at := to_screen(Vector2(s.at.x, s.at.z))
			if frame.grow(30).has_point(at):
				_crime_icon(at, s.kind, clampf(5.0 + zoom * 2.2, 7.0, 13.0))
				if zoom > 1.5:
					pins.draw_string_outline(fb, at + Vector2(18, 6), Crime.KINDS[s.kind].name, HORIZONTAL_ALIGNMENT_LEFT, 200, 18, 5, Color(INK, 0.85))
					pins.draw_string(fb, at + Vector2(18, 6), Crime.KINDS[s.kind].name, HORIZONTAL_ALIGNMENT_LEFT, 200, 18, Style.PALE)
	_draw_line(frame)
	for e: Dictionary in Finder.marks():
		_place_pin(Vector2(e.at.x, e.at.z), CarSpecs.of(e.kind).name, Finder.TINT, frame, true)
	for e: Dictionary in Antenna.marks():
		_place_pin(Vector2(e.at.x, e.at.z), "Police call, %s" % e.clock, Style.COP_BLUE.lightened(0.2), frame, true)
	for e: Dictionary in Lookout.moving:
		_place_pin(Vector2(e.at.x, e.at.z), e.name, Style.COP_BLUE if e.police else Lookout.TINT, frame, true)
	_place_pin(Vector2(Mission.YARD.x, Mission.YARD.z), "Kessler Towing and garage", Style.PALE, frame)
	_place_pin(Vector2(Mission.ALLEY.x, Mission.ALLEY.z), "Delancey Auto Glass", Style.PALE, frame)
	if m.roaming() and not Hideout.owned():
		_place_pin(Vector2(Garage.PASS.get_center().x, Garage.PASS.get_center().y), "Rest of the garage for sale", Style.SODIUM, frame)
	for id: String in Rooms.LIST:
		var b := Rooms.box(id)
		_place_pin(Vector2(b.get_center().x, Rooms.FRONT), Rooms.LIST[id].name, Color(Rooms.LIST[id].light), frame)
	if Badge.here():
		var pr := Badge.ground(Badge.PRECINCT, Vector3(4, 0, 30.5))
		_place_pin(Vector2(pr.x, pr.z), "7th Precinct", Style.COP_BLUE, frame)
	_place_pin(Vector2(Waterfront.GATE, Waterfront.WALL + 6.0), "South Pier", Color(0.45, 0.70, 0.85), frame)
	_place_pin(Vector2(w.city.payphone_pos.x, w.city.payphone_pos.z), "Payphone", Style.PALE, frame)
	for c in w.police.checks:
		if is_instance_valid(c) and (c.seen or Garage.level("scanner") > 0) and not c.spent:
			_place_pin(Vector2(c.global_position.x, c.global_position.z), "Police checkpoint", Style.COP_BLUE, frame, true)
	var me := Vector2(w.player.where().x, w.player.where().z)
	for q: Array in [[m.waypoint, Style.COP_BLUE], [m.aside, Style.PALE], [m.marker, Style.SODIUM]]:
		if q[0] == Vector3.INF:
			continue
		var to := Vector2(q[0].x, q[0].z)
		var line := PackedVector2Array()
		for k: Vector2 in way(me, to):
			line.append(to_screen(k))
		pins.draw_polyline(line, Color(INK, 0.8), 9.0, true)
		pins.draw_polyline(line, q[1], 5.0, true)
		var at := to_screen(to).clamp(Vector2(30, 90), size - Vector2(30, 90))
		var beat := 1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.006)
		pins.draw_circle(at, 15.0 * beat, Color(q[1], 0.22))
		pins.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -11), at + Vector2(10, 0), at + Vector2(0, 11), at + Vector2(-10, 0)]), q[1])
	var tow := w.traffic.tow
	if is_instance_valid(tow) and w.player.car != tow:
		_place_pin(Vector2(tow.global_position.x, tow.global_position.z), "Your truck" if tow.global_position.distance_to(Mission.YARD) > 45.0 else "", Style.SODIUM, frame, true)
	var spare := w.traffic.spare
	if is_instance_valid(spare):
		_place_pin(Vector2(spare.global_position.x, spare.global_position.z), "The other truck" if spare.global_position.distance_to(Mission.YARD) > 45.0 else "", Style.DIM, frame, true)
	if Game.wanted > 0 or (m.roaming() and Garage.level("scanner") > 0):
		for u in w.police.units:
			if is_instance_valid(u):
				var at := to_screen(Vector2(u.global_position.x, u.global_position.z))
				pins.draw_circle(at, 7.0, Style.COP_BLUE if fmod(Time.get_ticks_msec() * 0.004, 1.0) < 0.5 else Style.BLOOD)
	if route_done.is_valid() or (Cup.me and Cup.me.phase != "" and Cup.me.in_it()):
		var pts: Array = route.map(Cup.crossing) if route_done.is_valid() else [Cup.me.spot] + Cup.me.stops
		var before := Vector2(pts[0].x, pts[0].z)
		for i in pts.size():
			var q := Vector2(pts[i].x, pts[i].z)
			if i > 0:
				var leg := PackedVector2Array()
				for k: Vector2 in way(before, q):
					leg.append(to_screen(k))
				if leg.size() > 1:
					pins.draw_polyline(leg, Color(INK, 0.8), 9.0, true)
					pins.draw_polyline(leg, JOB_TINTS.race, 4.0, true)
			before = q
		for i in pts.size():
			var at := to_screen(Vector2(pts[i].x, pts[i].z))
			pins.draw_circle(at, 17.0, Color(INK, 0.92))
			pins.draw_circle(at, 14.0, JOB_TINTS.race)
			pins.draw_string(fb, at + Vector2(-20, 7), "S" if i == 0 else str(i), HORIZONTAL_ALIGNMENT_CENTER, 40, 20, INK)
	pins.draw_rect(Rect2(0, 0, size.x, 104), Color(INK, 0.82))
	pins.draw_rect(Rect2(0, size.y - 78, size.x, 78), Color(INK, 0.82))
	if Net.me:
		for n: Nick in Net.me.nicks.values():
			var q := n.where()
			if not n.buf.is_empty():
				_place_pin(Vector2(q.x, q.z), n.label.text + (", down" if n.down else ""), Net.me.cards.get(n.id, {}).get("color", Color.WHITE), frame, true)
	# the player: an arrow the way they face
	var yaw := w.player.car.global_rotation.y if w.player.car else w.player.cam.yaw
	var at := to_screen(me)
	var d := Vector2(-sin(yaw), -cos(yaw))
	var side := Vector2(-d.y, d.x)
	pins.draw_circle(at, 21.0, Color(1, 1, 1, 0.13))
	pins.draw_colored_polygon(PackedVector2Array([at + d * 17.0, at - d * 11.0 + side * 11.0, at - d * 5.0, at - d * 11.0 - side * 11.0]), Color.WHITE)


## The subway: its loop, the five stations with the minutes to the next train, and the ladders that have been climbed.
const LINE := Color(0.86, 0.50, 0.22)
func _draw_line(frame: Rect2) -> void:
	if not Under.up_and_running():
		return
	if loop.is_empty():
		for i in 180:
			var q := Under.at(Under.LOOP * i / 180.0).origin
			loop.append(Vector2(q.x, q.z))
		loop.append(loop[0])
	var line := PackedVector2Array()
	for q in loop:
		line.append(to_screen(q))
	pins.draw_polyline(line, Color(INK, 0.55), 6.0, true)
	pins.draw_polyline(line, Color(LINE, 0.55), 2.5, true)
	for i in Under.stops.size():
		var no: int = Under.stops[i].no
		var at := Under.spot(no, Vector3(-24.0, 0, 8.05))
		var left := int(Under.wait_at(i))
		_place_pin(Vector2(at.x, at.z), "Subway, %s%s" % [str(Under.STATIONS[no].name).capitalize(), "  %d:%02d" % [left / 60, left % 60] if left > 0 else "  now"], LINE, frame)
	for i: int in Under.own().get("ladders", []):
		var g: Dictionary = Under.me.grates[i]
		_place_pin(Vector2(g.top.x, g.top.z), "Ladder to the tunnel", Style.DIM, frame)
var loop: PackedVector2Array = []


## Which of the three things the map can show: everything, crimes only, jobs only, or neither.
var filter := 0
func shows(what: String) -> bool:
	return filter == 0 or (filter == 1 and what == "crimes") or (filter == 2 and what == "jobs")


## Each crime has a sign of its own on a dark disc.
func _crime_icon(at: Vector2, kind: String, r: float) -> void:
	var c: Color = Crime.KINDS[kind].tint
	pins.draw_circle(at, r + 2.0, Color(INK, 0.9))
	pins.draw_arc(at, r, 0.0, TAU, 24, c, maxf(1.5, r * 0.16), true)
	var s := r * 0.55
	var w := maxf(1.5, r * 0.18)
	var line := func(q: Array) -> void: pins.draw_polyline(PackedVector2Array(q.map(func(v: Vector2) -> Vector2: return at + v * s)), c, w, true)
	match kind:
		"rip": # a cable, pulled tight, and a bolt
			line.call([Vector2(-1, 0.8), Vector2(0.2, -0.1)])
			pins.draw_rect(Rect2(at + Vector2(0.0, -0.95) * s, Vector2(0.95, 0.95) * s), c)
		"scam": # a price tag
			line.call([Vector2(-0.9, 0), Vector2(-0.2, -0.75), Vector2(0.9, -0.75), Vector2(0.9, 0.75), Vector2(-0.2, 0.75), Vector2(-0.9, 0)])
		"hijack": # a truck
			pins.draw_rect(Rect2(at + Vector2(-1.0, -0.6) * s, Vector2(1.2, 0.95) * s), c)
			pins.draw_rect(Rect2(at + Vector2(0.35, -0.2) * s, Vector2(0.65, 0.55) * s), c)
			for x: float in [-0.6, 0.6]:
				pins.draw_circle(at + Vector2(x, 0.62) * s, s * 0.26, c)
		"armored": # a shield
			line.call([Vector2(-0.8, -0.8), Vector2(0.8, -0.8), Vector2(0.7, 0.2), Vector2(0, 0.95), Vector2(-0.7, 0.2), Vector2(-0.8, -0.8)])
		"money": # a coin with a hole in it
			pins.draw_arc(at, s * 0.85, 0.0, TAU, 18, c, w, true)
			pins.draw_arc(at, s * 0.30, 0.0, TAU, 10, c, w, true)
		"chop": # a wheel
			pins.draw_arc(at, s * 0.8, 0.0, TAU, 16, c, w, true)
			line.call([Vector2(-0.8, 0), Vector2(0.8, 0)])
			line.call([Vector2(0, -0.8), Vector2(0, 0.8)])
		"insurance": # a paper with lines on it
			line.call([Vector2(-0.65, -0.9), Vector2(0.65, -0.9), Vector2(0.65, 0.9), Vector2(-0.65, 0.9), Vector2(-0.65, -0.9)])
			line.call([Vector2(-0.3, -0.2), Vector2(0.3, -0.2)])
			line.call([Vector2(-0.3, 0.3), Vector2(0.3, 0.3)])
		"protection": # a shopfront
			line.call([Vector2(-0.9, -0.3), Vector2(-0.6, -0.9), Vector2(0.6, -0.9), Vector2(0.9, -0.3), Vector2(-0.9, -0.3)])
			line.call([Vector2(-0.7, -0.3), Vector2(-0.7, 0.85), Vector2(0.7, 0.85), Vector2(0.7, -0.3)])
		"getaway": # two arrowheads
			line.call([Vector2(-0.8, -0.8), Vector2(0, 0), Vector2(-0.8, 0.8)])
			line.call([Vector2(0.0, -0.8), Vector2(0.8, 0), Vector2(0.0, 0.8)])
		"bank": # a roof on columns
			line.call([Vector2(-0.95, -0.25), Vector2(0, -0.95), Vector2(0.95, -0.25), Vector2(-0.95, -0.25)])
			for x: float in [-0.6, 0.0, 0.6]:
				line.call([Vector2(x, -0.2), Vector2(x, 0.7)])
			line.call([Vector2(-0.95, 0.85), Vector2(0.95, 0.85)])
		"shakedown": # a chair under a lamp
			line.call([Vector2(-0.5, -0.9), Vector2(-0.5, 0.9)])
			line.call([Vector2(-0.5, 0.1), Vector2(0.5, 0.1), Vector2(0.5, 0.9)])
		_: # a crate
			line.call([Vector2(-0.8, -0.7), Vector2(0.8, -0.7), Vector2(0.8, 0.7), Vector2(-0.8, 0.7), Vector2(-0.8, -0.7), Vector2(0.8, 0.7)])


func _street(at: Vector2, text: String, f: Font) -> void:
	pins.draw_string_outline(f, at + Vector2(-80, 6), text, HORIZONTAL_ALIGNMENT_CENTER, 160, 17, 7, Color(INK, 0.9))
	pins.draw_string(f, at + Vector2(-80, 6), text, HORIZONTAL_ALIGNMENT_CENTER, 160, 17, Style.PALE)


## Every car and person near you, where they are at this moment.
func _draw_traffic(w: Node, frame: Rect2) -> void:
	if zoom < 1.8:
		return
	for v: Vehicle in w.traffic.cars:
		if not is_instance_valid(v) or v.is_player:
			continue
		var at := to_screen(Vector2(v.global_position.x, v.global_position.z))
		if not frame.grow(20).has_point(at):
			continue
		var half := Vector2(maxf(1.6, v.d.half_width * zoom), maxf(3.4, v.d.length * 0.5 * zoom))
		pins.draw_set_transform(at, -v.global_rotation.y)
		pins.draw_rect(Rect2(-half - Vector2.ONE, half * 2.0 + Vector2(2, 2)), Color(INK, 0.8))
		pins.draw_rect(Rect2(-half, half * 2.0), v.color.lerp(Style.PALE, 0.35))
		pins.draw_rect(Rect2(-half.x * 0.8, -half.y * 0.45, half.x * 1.6, half.y * 0.95), Color(INK, 0.55))
		if v.ai:
			pins.draw_rect(Rect2(-half.x, -half.y - 1.0, half.x * 2.0, 2.0), Color(1.0, 0.93, 0.75))
	pins.draw_set_transform(Vector2.ZERO)
	if zoom < 3.2:
		return
	for n in w.crowd.npcs:
		if is_instance_valid(n) and n.visible:
			var at := to_screen(Vector2(n.global_position.x, n.global_position.z))
			pins.draw_circle(at, 3.4, INK)
			pins.draw_circle(at, 2.3, Style.PALE)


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
static func way(a: Vector2, b: Vector2) -> Array[Vector2]:
	var on_road := func(q: Vector2) -> Vector2:
		var ax := clampf(City.avenue_x(q.x), -City.EX, City.EX)
		var az := clampf(City.street_z(q.y), -City.EZ, City.EZ)
		return Vector2(ax, q.y) if absf(q.x - ax) < absf(q.y - az) else Vector2(q.x, az)
	if (a.y > Waterfront.WALL) != (b.y > Waterfront.WALL): # in and out of the docks by the gate
		var g := Vector2(Waterfront.GATE, City.EZ)
		var by := Vector2(Waterfront.GATE, Waterfront.WALL + 6.0)
		var list: Array[Vector2] = []
		if b.y > Waterfront.WALL:
			list = way(a, g)
			list.append_array([by, b])
		else:
			list = [a, by]
			list.append_array(way(g, b))
		return list
	if a.y > Waterfront.WALL or (absf(a.x - b.x) < 70.0 and absf(a.y - b.y) < 45.0):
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
