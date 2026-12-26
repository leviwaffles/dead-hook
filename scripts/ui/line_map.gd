class_name LineMap extends Control
## The subway on a sheet of its own: what M shows to somebody below the street. The loop is stretched to fill the sheet, but every train,
## station and ladder is where it belongs on it, and north is up as on the map of the city.
const TOP := 104.0
const LOW := 78.0
const EDGE := Vector2(470.0, 96.0)         # room for the names at the sides, and above and below
const TINT := Color(0.96, 0.58, 0.24)
const BED := Color(0.16, 0.18, 0.22)
var ring: PackedVector2Array = []
var said: Array = []                       # the words on the sheet and where they stand, for the tests


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


## Whether the player is down there, in the subway or on the way to it from the garage.
static func wanted() -> bool:
	return Under.up_and_running() and Game.world != null and Game.world.player != null and Under.below(Game.world.player.where()) and Under.holds(Game.world.player.where())


func _process(_dt: float) -> void:
	if visible:
		queue_redraw()


## From the city to the sheet.
func put(p: Vector3) -> Vector2:
	var room := Rect2(0, TOP, size.x, size.y - TOP - LOW)
	var half := room.size * 0.5 - EDGE
	return room.get_center() + Vector2(p.x / (Under.X + Under.R) * half.x, (p.z - (Under.Z0 + Under.Z1) * 0.5) / ((Under.Z1 - Under.Z0) * 0.5 + Under.R) * half.y)


static func called(no: int) -> String:
	return str(Under.STATIONS[no].name).capitalize()


## Where somebody is, in words: at a station, aboard, or between two of them with the way to both.
static func words(p: Vector3) -> Array[String]:
	var t := Under.me.riding()
	if t:
		var to := called(Under.stops[t.stop if t.stop >= 0 else t.next].no)
		return ["You're on the train", ("Standing at %s" if t.stop >= 0 else "Next stop: %s") % to]
	if Tunnel.inside(p):
		return ["You're in your secret tunnel", "It leads from the garage to the tracks"]
	var no := Under.station_of(p)
	if no >= 0:
		if Under.STATIONS[no].get("dead", false):
			return ["You're at %s" % called(no), "No train has stopped here in years"]
		for i in Under.stops.size():
			if Under.stops[i].no == no:
				return ["You're at %s" % called(no), "Trains from here go to %s" % called(Under.stops[(i + 1) % Under.stops.size()].no)]
	var s := Under.find(p).x
	var ahead := -1
	var back := -1
	var far := Vector2(1e9, 1e9)
	for q: Dictionary in Under.stops:
		var a := fposmod(float(q.s) - s, Under.LOOP)
		if a < far.x:
			far.x = a
			ahead = q.no
		if Under.LOOP - a < far.y:
			far.y = Under.LOOP - a
			back = q.no
	return ["You're in the tunnel", "%s %d m, %s %d m" % [called(ahead), roundi(maxf(0.0, far.x - UnderBuild.HALF)), called(back), roundi(maxf(0.0, far.y - UnderBuild.HALF))]]


## The station whose stairs are nearest to where the arrows in the street lead, or -1.
static func nearest(to: Vector3) -> int:
	var best := -1
	var far := 1e9
	for q: Dictionary in Under.stops:
		var d := (Under.spot(q.no, Vector3(-24.0, 0, 8.05)) - to).length()
		if d < far:
			far = d
			best = q.no
	return best


func _text(at: Vector2, s: String, high: int, tint: Color, side := 0, bold := true) -> void:
	var f := Style.font("BarlowCondBold" if bold else "BarlowCond")
	var wide := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, high).x
	var from := at - Vector2(0.0 if side > 0 else (wide if side < 0 else wide * 0.5), 0)
	said.append([Rect2(from + Vector2(0, -high * 0.75), Vector2(wide, high * 0.95)), s, high, tint])
	draw_string_outline(f, from, s, HORIZONTAL_ALIGNMENT_LEFT, -1, high, 8, CityMap.INK)
	draw_string(f, from, s, HORIZONTAL_ALIGNMENT_LEFT, -1, high, tint)


func _draw() -> void:
	var u := Under.me
	if not is_instance_valid(u) or Game.world == null or Game.world.player == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), CityMap.INK)
	said.clear()
	var p: Vector3 = Game.world.player.where()
	ring.clear()
	for i in 241:
		ring.append(put(Under.at(Under.LOOP * i / 240.0).origin))
	draw_polyline(ring, BED, 26.0, true)
	draw_polyline(ring, TINT, 12.0, true)
	for i in 24: # the way the trains go
		var s := Under.LOOP * (i + 0.5) / 24.0
		if Under.station_of(Under.at(s).origin) >= 0:
			continue
		var a := put(Under.at(s).origin)
		var d := (put(Under.at(s + 4.0).origin) - a).normalized()
		var o := Vector2(-d.y, d.x)
		draw_polyline(PackedVector2Array([a - d * 5.0 + o * 5.0, a + d * 3.0, a - d * 5.0 - o * 5.0]), CityMap.INK, 3.0, true)
	# the ladders that have been climbed, and the door to the garage
	for i: int in Under.own().get("ladders", []):
		var g: Dictionary = u.grates[i]
		_exit(g.s, "Ladder: %s" % g.way.name, Style.PALE)
	if Tunnel.built():
		_exit(Under.find(Tunnel.DOOR).x, "Your garage", Style.SODIUM)
	# stations
	var here := Under.station_of(p)
	var m: Mission = Game.world.mission
	var goal := Vector3.INF
	for q: Vector3 in [m.waypoint, m.aside, m.marker]:
		if goal == Vector3.INF:
			goal = q
	var off := nearest(goal) if goal != Vector3.INF else -1
	for i in Under.stops.size():
		var no: int = Under.stops[i].no
		var at := put(Under.at(Under.stops[i].s).origin)
		draw_circle(at, 23.0, CityMap.INK)
		draw_circle(at, 19.0, Style.PALE)
		draw_circle(at, 12.0, (Under.STATIONS[no].tint as Color).lightened(0.12))
		var left := int(Under.wait_at(i))
		var wait := "Next train %s" % ("%d:%02d" % [left / 60, left % 60] if left > 0 else "now")
		var o := _out(Under.stops[i].s)
		var side := int(signf(o.x)) if absf(o.x) > 0.5 else 0
		var t := at + (Vector2(38.0 * side, -2.0) if side != 0 else Vector2(0, -62.0 if o.y < 0.0 else 54.0))
		_text(t, called(no), 34, Style.PALE, side)
		_text(t + Vector2(0, 27), wait, 23, TINT, side, false)
		if no == off:
			_text(t + Vector2(0, 52) if o.y > -0.5 else t + Vector2(0, -36), "Get off here for your marker", 22, Style.COP_BLUE.lightened(0.25), side)
	if here >= 0 and Under.STATIONS[here].get("dead", false): # only to somebody who found it
		var at := put(Under.at(Under.STATIONS[here].s).origin)
		draw_circle(at, 15.0, CityMap.INK)
		draw_arc(at, 12.0, 0.0, TAU, 28, Style.DIM, 3.0, true)
		_text(at + Vector2(-38, 8), "%s, closed" % called(here), 28, Style.DIM, -1)
	# trains
	for t in u.trains:
		var a := put(Under.at(t.s).origin)
		var d := (put(Under.at(t.s + 4.0).origin) - a).normalized()
		draw_set_transform(a, d.angle())
		draw_rect(Rect2(-25, -10, 50, 20), CityMap.INK)
		draw_rect(Rect2(-22, -7, 44, 14), Color(0.80, 0.86, 0.92))
		if t.money and t.loose < 0.0:
			draw_rect(Rect2(-22, -7, 11, 14), Color(0.98, 0.80, 0.12))
		draw_colored_polygon(PackedVector2Array([Vector2(12, -7), Vector2(22, 0), Vector2(12, 7)]), CityMap.INK)
		draw_set_transform(Vector2.ZERO)
	if Net.me: # friends who are down here too
		for n: Nick in Net.me.nicks.values():
			if is_instance_valid(n) and Under.below(n.where()):
				var a := put(n.where())
				var c: Color = Net.me.cards.get(n.id, {}).get("color", Color.WHITE)
				draw_circle(a, 9.0, CityMap.INK)
				draw_circle(a, 6.5, c)
				_text(a + Vector2(14, 7), n.label.text + (", down" if n.down else ""), 21, c, 1)
	# the player: on the line, with an arrow the way they look
	var me := put(p)
	var yaw: float = Game.world.player.car.global_rotation.y if Game.world.player.car else Game.world.player.cam.yaw
	var d := Vector2(-sin(yaw), -cos(yaw))
	var o := Vector2(-d.y, d.x)
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
	draw_circle(me, 30.0 + beat * 6.0, Color(1, 1, 1, 0.16))
	draw_colored_polygon(PackedVector2Array([me + d * 25.0, me - d * 17.0 + o * 17.0, me - d * 8.0, me - d * 17.0 - o * 17.0]), CityMap.INK)
	draw_colored_polygon(PackedVector2Array([me + d * 20.0, me - d * 13.0 + o * 13.0, me - d * 5.0, me - d * 13.0 - o * 13.0]), Color.WHITE)
	# in the middle of the loop
	var mid := Vector2(size.x * 0.5, (size.y + TOP - LOW) * 0.5)
	var w := words(p)
	_text(mid + Vector2(0, -8), w[0], 44, Color.WHITE)
	_text(mid + Vector2(0, 32), w[1], 28, Style.PALE, 0, false)


## Away from the middle of the loop, on the sheet.
func _out(s: float) -> Vector2:
	var t := Under.at(s)
	return Vector2(-t.basis.z.x, -t.basis.z.z)


## A way out that is no station. On the long sides its name is outside the loop, along the top and bottom inside, clear of the stations'.
func _exit(s: float, text: String, tint: Color) -> void:
	var o := _out(s)
	var at := put(Under.at(s).origin)
	var side := int(signf(o.x)) if absf(o.x) > 0.5 else 0
	if side == 0:
		o = -o
		side = -1 if tint == Style.SODIUM else 1
	var long := 28.0 if absf(o.x) > 0.5 else 46.0 # below the dots of the stations
	draw_line(at + o * 8.0, at + o * long, tint, 4.0, true)
	draw_circle(at + o * long, 7.0, tint)
	_text(at + o * long + Vector2(16.0 * side, 7.0), text, 22, tint, side)
