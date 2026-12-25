class_name Places extends Control
## The list at the right of the map: where one can go, what for and how far. Pick one and the arrows in the streets lead there.
const WIDE := 480.0
const HIGH := 40.0
const TOP := 156.0
const BAR := 40.0            # its title, which folds it away
const FOR := {
	"diner": "food, gets your health back", "clothes": "a new look", "pawn": "weapons, and buys your loot",
	"bar": "work, whiskey, fights", "guns": "guns and shots",
}
var map: CityMap
var rows: Array[Dictionary] = []           # head: a heading. Otherwise name, what, at, tint
var over := -1


func _init(m: CityMap) -> void:
	map = m
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Everything worth going to, nearest crime and nearest job of each kind included.
func fill() -> void:
	rows.clear()
	over = -1
	var w := Game.world
	var m := w.mission
	var me := w.player.where()
	var add := func(name_: String, what: String, at: Vector3, tint := Style.PALE) -> void:
		rows.append({"name": name_, "what": what, "at": Vector3(at.x, 1.6, at.z), "tint": tint, "gap": Vector2(at.x - me.x, at.z - me.z).length()})
	if m.marker != Vector3.INF:
		rows.append({"head": "Tonight"})
		add.call("The job", m.objective, m.marker, Style.SODIUM)
	rows.append({"head": "Yours"})
	add.call("The garage", "sell cars, upgrades", Vector3(0, 0, -4))
	var tow := w.traffic.tow
	if is_instance_valid(tow) and w.player.car != tow and tow.global_position.distance_to(Mission.YARD) > 45.0:
		add.call("Your truck", "where you left it", tow.global_position, Style.SODIUM)
	var cars := Finder.marks()
	if not cars.is_empty():
		rows.append({"head": "Cars you marked"})
		cars.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(me) < b.at.distance_squared_to(me))
		for e: Dictionary in cars:
			add.call(CarSpecs.of(e.kind).name, "", e.at, Finder.TINT)
	rows.append({"head": "Stores"})
	for id: String in Rooms.LIST:
		add.call(Rooms.LIST[id].name, FOR[id], Vector3(float(Rooms.LIST[id].door) + 0.57, 0, Rooms.FRONT + 2.5), Color(Rooms.LIST[id].light))
	if m.roaming():
		add.call("South Pier", "cars overseas, the crane", Vector3(Waterfront.GATE, 0, Waterfront.WALL + 6.0), Color(0.45, 0.70, 0.85))
		add.call("Payphone", "calls off the police", w.city.payphone_pos)
		if m.crimes and not m.crimes.spots.is_empty():
			rows.append({"head": "Crimes, the nearest of each"})
			_nearest(m.crimes.spots, me, func(k: String) -> Array: return [Crime.KINDS[k].name, "", Crime.KINDS[k].tint] if Crime.KINDS.has(k) else [])
		var all: Array[Dictionary] = []
		var c := City.cell_of(me)
		for x in range(maxi(-City.EDGE, c.x - 5), mini(City.EDGE, c.x + 5) + 1):
			for z in range(maxi(-City.EDGE, c.y - 8), mini(City.EDGE, c.y + 8) + 1):
				all.append_array(Jobs.spots(w.city, Vector2i(x, z)))
		rows.append({"head": "Work, the nearest of each"})
		_nearest(all, me, func(k: String) -> Array: return [Jobs.NAMES[k], "", CityMap.JOB_TINTS[k]] if Jobs.NAMES.has(k) else [])
	queue_redraw()


func _nearest(spots: Array, me: Vector3, say: Callable) -> void:
	var best := {}
	for s: Dictionary in spots:
		var g := Vector2(s.at.x - me.x, s.at.z - me.z).length()
		if not best.has(s.kind) or g < best[s.kind][0]:
			best[s.kind] = [g, s.at]
	var kinds := best.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return best[a][0] < best[b][0])
	for k: String in kinds:
		var words: Array = say.call(k)
		if not words.is_empty():
			rows.append({"name": words[0], "what": words[1], "tint": words[2], "gap": best[k][0], "at": Vector3(best[k][1].x, 1.6, best[k][1].z)})


## The title, all that is left when it is folded.
func _bar() -> Rect2:
	var wide := WIDE if Settings.map_list else 190.0
	return Rect2(size.x - wide, TOP - 14.0 - BAR, wide, BAR)


## Out of the way of the map, or back. It stays as it is left, the next evening too.
func fold() -> void:
	Settings.map_list = not Settings.map_list
	Settings.save()
	over = -1
	Sfx.ui("ui", -12.0, 1.2)
	queue_redraw()


## The space each row takes; the list gets tighter when there is a lot in it.
func _high() -> float:
	return minf(HIGH, (size.y - TOP - 150.0) / maxf(1.0, rows.size()))


func _row_at(at: Vector2) -> int:
	if not Settings.map_list or at.x < size.x - WIDE or at.y < TOP:
		return -1
	var i := int((at.y - TOP) / _high())
	return i if i < rows.size() and not rows[i].has("head") else -1


func _panel() -> Rect2:
	if not Settings.map_list:
		return Rect2()
	return Rect2(size.x - WIDE, TOP - 14.0, WIDE, _high() * rows.size() + 24.0)


## True when the list had a use for it and the map should not.
func takes(e: InputEvent) -> bool:
	if e is InputEventMouseMotion:
		var was := over
		over = _row_at(map._local((e as InputEventMouseMotion).position)) if not (e.button_mask & MOUSE_BUTTON_MASK_LEFT) else over
		if over != was:
			queue_redraw()
		return over >= 0
	if e is InputEventMouseButton:
		var at := map._local((e as InputEventMouseButton).position)
		if e.button_index == MOUSE_BUTTON_LEFT and _bar().has_point(at) and (e.pressed or map.moved < 6.0):
			map.moved = 0.0
			if not e.pressed:
				fold()
			return true
		if e.button_index == MOUSE_BUTTON_LEFT and _panel().has_point(at) and (e.pressed or map.moved < 6.0):
			map.moved = 0.0
			if not e.pressed:
				var i := _row_at(at)
				if i >= 0:
					choose(i)
			return true
		return false
	if (e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_H) or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_Y):
		fold()
		return true
	if (e is InputEventKey and e.pressed and e.keycode == KEY_TAB) or (e is InputEventJoypadButton and e.pressed and e.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]):
		var way := -1 if (e is InputEventKey and e.shift_pressed) or (e is InputEventJoypadButton and e.button_index == JOY_BUTTON_LEFT_SHOULDER) else 1
		var i := chosen()
		for n in rows.size():
			i = posmod(i + way, rows.size())
			if not rows[i].has("head"):
				break
		choose(i, true)
		return true
	return false


## Which one the arrows lead to now.
func chosen() -> int:
	var to := Game.world.mission.waypoint
	for i in rows.size():
		if to != Vector3.INF and rows[i].has("at") and (rows[i].at as Vector3).distance_to(to) < 0.5:
			return i
	return -1


func choose(i: int, stay := false) -> void:
	var m := Game.world.mission
	if i == chosen() and not stay: # again: never mind
		m.waypoint = Vector3.INF
	else:
		m.waypoint = rows[i].at
		var at := map.to_screen(Vector2(m.waypoint.x, m.waypoint.z))
		var wide := WIDE if Settings.map_list else 0.0
		if not Rect2(60, 130, size.x - wide - 120, size.y - 270).has_point(at): # bring it into view
			map.centre = Vector2(m.waypoint.x, m.waypoint.z) + Vector2(wide * 0.5, 0) / map.zoom
	Sfx.ui("ui", -12.0, 1.4)
	queue_redraw()


func _process(_dt: float) -> void:
	if map.visible:
		queue_redraw()


func _draw() -> void:
	var f := Style.font("BarlowCond")
	var b := Style.font("BarlowCondBold")
	var h := _high()
	var bar := _bar()
	var key := "Y" if Game.using_pad else "H"
	draw_rect(bar, Color(CityMap.INK, 0.95 if bar.has_point(map.cursor) else 0.90))
	draw_string(b, Vector2(bar.position.x + 24.0, bar.position.y + 27.0), "Places", HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Style.PALE)
	draw_string(f, Vector2(size.x - 174.0, bar.position.y + 27.0), "%s: %s" % [key, "hide" if Settings.map_list else "show"], HORIZONTAL_ALIGNMENT_RIGHT, 150, 21, Style.DIM)
	if not Settings.map_list:
		return
	draw_rect(_panel(), Color(CityMap.INK, 0.90))
	var on := chosen()
	var x := size.x - WIDE + 24.0
	for i in rows.size():
		var r := rows[i]
		var y := TOP + h * i
		var base := y + h * 0.70
		if r.has("head"):
			draw_string(b, Vector2(x, base + 2.0), r.head, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Style.SODIUM)
			continue
		if i == on or i == over:
			draw_rect(Rect2(size.x - WIDE, y, WIDE, h), Color(Style.COP_BLUE, 0.34) if i == on else Color(1, 1, 1, 0.08))
		draw_circle(Vector2(x + 6.0, y + h * 0.5), 5.0, r.tint)
		var far := "%d m" % roundi(r.gap) if r.gap < 1000.0 else "%.1f km" % (r.gap / 1000.0)
		draw_string(f, Vector2(size.x - 104.0, base), far, HORIZONTAL_ALIGNMENT_RIGHT, 80, 21, Style.DIM)
		draw_string(b, Vector2(x + 22.0, base), r.name, HORIZONTAL_ALIGNMENT_LEFT, 200, 23, Style.PALE)
		if r.what != "":
			var nx := x + 22.0 + minf(200.0, b.get_string_size(r.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x) + 10.0
			var room := size.x - 108.0 - nx
			if f.get_string_size(r.what, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x <= room:
				draw_string(f, Vector2(nx, base), r.what, HORIZONTAL_ALIGNMENT_LEFT, room, 18, Style.DIM)
