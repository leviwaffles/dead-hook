class_name Antenna extends Node3D
## A mast on top of the stair house, and a receiver in the office. The computer gets a page for it: what the police say, with street and time, as it
## is said. Whoever listens for a while hears who is on the desk tonight and what the word is. A false call sends them somewhere else, once.
const FOOT := Vector3(19.0, 10.74, 3.1)    # on the roof of the stair house
const TALL := 7.4
const SET := Vector2(2.42, 5.45)           # the receiver, on the filing cabinet
const REACH := 420.0                       # without the scanner
const LISTEN := [35.0, 80.0]               # until the sergeant's name falls, and the word of the night
const WEARS := 480.0                       # seconds until a false call is forgotten
const ODDS := [0.94, 0.62, 0.34, 0.14]
const REASONS := [["Shots fired", "shots"], ["A robbery, right now", "robbery"], ["A big fight, bottles and all", "fight"], ["A man on a ledge", "ledge"]]
const TOWNS := [["The Blue Comet", Vector3(-45.2, 0, 34.0)], ["South Pier", Vector3(Waterfront.GATE, 0, Waterfront.WALL - 10.0)], ["Uptown, as far as it goes", Vector3(0, 0, -520.0)]]
static var me: Antenna
static var calls: Array[Dictionary] = []   # the newest first: {text, at, clock, sort, mark, t}
static var watching := false
static var listened := 0.0
var h: Hideout
var set_: RoofSet
var red: Array[MeshInstance3D] = []
var next := 8.0
var beat := 0.0
var was_wanted := 0
var warned := false
var page: Page


static func built() -> bool:
	return is_instance_valid(me)


static func book() -> Dictionary:
	var d := Hideout.data()
	if not d.has("antenna"):
		d["antenna"] = {"lies": 0.0, "last": ""}
	return d["antenna"]


func _init(house: Hideout) -> void:
	h = house
	me = self
	calls.clear()
	watching = false
	listened = 0.0


func _exit_tree() -> void:
	if watching:
		leave()
	if me == self:
		me = null


func _ready() -> void:
	set_ = RoofSet.new(h.w)
	add_child(set_)
	set_.global_transform = h.w.global_transform
	_mast()
	_cable()
	_receiver()
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	page = Page.new()
	layer.add_child(page)
	was_wanted = Game.wanted


func _mast() -> void:
	var k := Kit.new()
	var st := Mat.surf("paintedMetal", 1.6, Color(0.42, 0.41, 0.39), {"desat": 0.7})
	var orange := Mat.surf("paintedMetal", 1.6, Color(0.50, 0.12, 0.04))
	k.rbox(Mat.surf("concrete", 1.2, Color(0.4, 0.4, 0.4)), FOOT + Vector3(-0.35, 0, -0.35), Vector3(0.7, 0.10, 0.7), 0.02)
	var legs: Array[Vector3] = []
	for i in 3:
		legs.append(Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0)) * 0.19)
	var n := 12
	for i in n:
		var y0 := 0.08 + TALL * i / n
		var y1 := 0.08 + TALL * (i + 1) / n
		var m: Material = orange if (i / 2) % 2 == 0 else st
		for j in 3:
			var a := legs[j]
			var b := legs[(j + 1) % 3]
			k.tube(m, PackedVector3Array([FOOT + a + Vector3.UP * y0, FOOT + a + Vector3.UP * y1]), 0.020, 5)
			k.tube(m, PackedVector3Array([FOOT + a + Vector3.UP * y0, FOOT + b + Vector3.UP * y1]), 0.008, 4)
			k.tube(m, PackedVector3Array([FOOT + a + Vector3.UP * y1, FOOT + b + Vector3.UP * y1]), 0.008, 4)
	var top := FOOT + Vector3.UP * (TALL + 0.08)
	k.tube(st, PackedVector3Array([top, top + Vector3.UP * 1.7]), 0.018, 6)
	for q: Array in [[0.35, 0.95], [0.62, 0.80], [0.89, 0.68], [1.16, 0.58]]: # one that points uptown
		k.tube(st, PackedVector3Array([top + Vector3(-q[1] * 0.5, 0.30, -q[0]), top + Vector3(q[1] * 0.5, 0.30, -q[0])]), 0.007, 5)
	k.tube(st, PackedVector3Array([top + Vector3(0, 0.30, 0.25), top + Vector3(0, 0.30, -1.25)]), 0.011, 5)
	k.lathe(Mat.surf("plaster", 1.0, Color(0.62, 0.62, 0.60)), top + Vector3(0.0, -1.35, 0.32), PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.10, 0.02), Vector2(0.22, 0.09), Vector2(0.30, 0.18), Vector2(0.28, 0.18), Vector2(0.0, 0.05)]), 18)
	# guy wires to the corners of the hut
	var steel := Furnish.iron(Color(0.30, 0.31, 0.32))
	for q: Vector3 in [Vector3(14.6, 10.78, 2.35), Vector3(19.9, 10.78, 2.35), Vector3(14.6, 10.78, 3.85), Vector3(19.9, 10.78, 3.85)]:
		k.tube(steel, PackedVector3Array([FOOT + Vector3.UP * (TALL * 0.72), q]), 0.005, 4)
		k.cbox(steel, q, Vector3(0.08, 0.06, 0.08))
	k.commit(self, "mast", false, 0.0)
	for q: float in [TALL * 0.5, TALL + 1.75]:
		var g := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.075
		s.height = 0.15
		g.mesh = s
		g.material_override = Mat.emissive(Color(1.0, 0.06, 0.03), 9.0)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)
		g.position = FOOT + Vector3(0.0 if q > TALL else 0.24, q, 0)
		red.append(g)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.10, 0.05)
	l.omni_range = 7.0
	l.light_energy = 1.4
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 20.0
	red[0].add_child(l)
	l.position = Vector3(0.25, 0, 0)


## Down the side of the hut, along the roof to the front edge, and in over the office window.
func _cable() -> void:
	var s := set_
	s.open("cable")
	var m := Mat.surf("leather", 2.0, Color(0.04, 0.04, 0.045))
	var pts := [Vector3(23.2, 6.55, 2.66), Vector3(23.2, 6.12, 2.60), Vector3(23.2, 6.12, 0.03), Vector3(21.8, 5.95, 0.03), Vector3(8.0, 5.95, 0.03), Vector3(3.2, 5.6, 0.03), Vector3(2.55, 5.5, 0.03)]
	for i in pts.size() - 1:
		s.rod(m, pts[i], pts[i + 1], 0.013, 6)
	s.rod(Furnish.iron(), Vector3(2.55, 5.5, 0.0), Vector3(2.55, 5.5, 0.16), 0.05, 10)
	s.done()


## The receiver in the office: a gray box with a dial, a big knob and a microphone.
func _receiver() -> void:
	var s := set_
	s._open("receiver", true)
	var body := Furnish.iron(Color(0.24, 0.26, 0.24))
	var dark := Furnish.iron(Color(0.05, 0.05, 0.055))
	s.b(body, 2.20, 5.12, 0.38, 0.66, 1.32, 0.27, false, 0.015)
	s.b(Mat.emissive(Color(1.0, 0.62, 0.24), 1.5), 2.582, 5.20, 0.004, 0.30, 1.47, 0.07)
	for i in 7:
		s.b(dark, 2.586, 5.22 + i * 0.042, 0.002, 0.003, 1.475, 0.045 if i % 2 == 0 else 0.03)
	for q: Array in [[5.66, 1.50, 0.045], [5.60, 1.385, 0.02], [5.68, 1.385, 0.02], [5.24, 1.385, 0.02]]:
		s.rod(dark, Vector3(2.58, q[0], q[1]), Vector3(2.62, q[0], q[1]), q[2], 14)
	for i in 5:
		s.b(dark, 2.583, 5.32 + i * 0.035, 0.003, 0.018, 1.36, 0.05)
	s.b(dark, 2.44, 5.86, 0.13, 0.13, 1.32, 0.025)
	s.rod(dark, Vector3(2.50, 5.92, 1.34), Vector3(2.50, 5.92, 1.49), 0.008)
	s.b(body, 2.47, 5.89, 0.06, 0.06, 1.48, 0.08, false, 0.02)
	s.rod(dark, Vector3(2.30, 5.45, 1.59), Vector3(2.30, 5.45, 3.6), 0.010)
	s.light(2.9, 5.35, 1.55, Color(1.0, 0.62, 0.26), 0.35, 1.8)
	s.done()


# ---------------------------------------------------------------- what is said

static func far_() -> float:
	return 1e9 if Garage.level("scanner") > 0 else REACH


## Only one PC makes them up. The others are told.
func _physics_process(dt: float) -> void:
	if not is_instance_valid(Game.world) or not h.m.roaming():
		return
	var pp := Game.player_pos()
	beat += dt
	var lit := fmod(beat, 2.0) < 1.0
	visible = pp.y > -3.0 and pp.distance_to(FOOT) < 220.0
	for g in red:
		g.visible = lit
	if watching:
		listened += dt
		for i in 2:
			var what: String = ["sergeant", "code"][i]
			if listened > LISTEN[i] and not Badge.heard().has(what):
				Badge.learn(what)
				add("Sergeant %s has the desk tonight. Bring him nothing." % Badge.sergeant() if i == 0 else "For everybody who forgot it again: the word tonight is %s." % Badge.code(), Vector3.INF, "word")
		_watch()
	if was_wanted > 0 and Game.wanted == 0 and Game.player().hp > 0.0 and Game.mode == Game.Mode.PLAY:
		about("gone")
	was_wanted = Game.wanted
	if not Homes.keeper():
		return
	var b := book()
	if float(b.lies) > 0.0:
		b.lies = maxf(0.0, float(b.lies) - dt / WEARS)
	_early()
	next -= dt
	if next > 0.0:
		return
	next = randf_range(16.0, 34.0) if watching or (Net.me and not calls.is_empty()) else randf_range(40.0, 80.0)
	var real: Array = Game.world.police.checks.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.spent)
	if randf() < 0.22 and not real.is_empty():
		var c: Checkpoint = real.pick_random()
		send("Checkpoint is up. Everybody who drives past gets a look in the trunk.", c.global_position, "check")
	elif randf() < 0.14:
		send(RoofTalk.pick(RoofTalk.ABOUT.quiet), Mission.YARD, "about")
	else:
		var a := randf() * TAU
		var o := pp + Vector3(cos(a), 0, sin(a)) * randf_range(120.0, 900.0)
		send(RoofTalk.pick(RoofTalk.RADIO), Vector3(City.avenue_x(o.x), 0, clampf(o.z, -City.EZ, City.EZ)), "call")


static func send(text: String, at: Vector3, sort: String) -> void:
	add(text, at, sort)
	if Net.me:
		Net.me.tell(0, "call", [text, at, sort])


static func add(text: String, at: Vector3, sort: String) -> void:
	if not built() or at.is_finite() and at.distance_to(RoofSet.at(20, 9)) > far_():
		return
	calls.push_front({"text": text, "at": at, "clock": Regulars.clock(Regulars.hour()), "sort": sort, "mark": false, "t": Time.get_ticks_msec() * 0.001})
	while calls.size() > 24:
		calls.pop_back()
	if watching:
		Sfx.ui("ui", -20.0, 0.5)
		if Sfx.line_stream("RADIO", text) != null:
			Sfx.speak("RADIO", text, true)


## Something the players have just done. A sentence or two about it, a little later.
static func about(what: String) -> void:
	if not built() or not RoofTalk.ABOUT.has(what) or Net.guest() and what not in ["gone", "tow"] or randf() > 0.7:
		return
	var at := Game.player_pos()
	at = Vector3(City.avenue_x(at.x), 0, at.z)
	var me_ := me
	me_.get_tree().create_timer(randf_range(4.0, 11.0)).timeout.connect(func() -> void:
		if is_instance_valid(me_):
			send(RoofTalk.pick(RoofTalk.ABOUT[what]), at, "about"))


## They talk about the garage before they come. The dog hears it at the same time, so he barks.
func _early() -> void:
	var t := float(Hideout.data().trouble)
	if t < Guests.WARNING - 0.35:
		warned = false
	elif not warned and t >= Guests.WARNING - 0.24 and not Guests.list().is_empty() and h.guests.raid <= 0.0:
		warned = true
		send("Somebody wants a look inside the tow yard on Mercer. Not yet. Soon.", Mission.YARD, "raid")
		var note := "On the police radio: they want a look inside the garage soon"
		Game.notice.emit(note)
		Homes.tell(note)


# ---------------------------------------------------------------- sending them somewhere else

static func odds(reason: String) -> float:
	var n := float(book().lies)
	return clampf(lerpf(ODDS[mini(int(n), 3)], ODDS[mini(int(n) + 1, 3)], n - floorf(n)) - (0.22 if reason == book().last and n > 0.0 else 0.0), 0.04, 0.96)


static func lie(at: Vector3, reason: String) -> void:
	if Homes.ask("false call", [at, reason]):
		return
	var b := book()
	var works := randf() < odds(reason)
	b.lies = minf(4.0, float(b.lies) + 1.0)
	b.last = reason
	Save.keep()
	var text := ""
	if works:
		var sent := 0
		for v: Variant in Game.world.traffic.cars:
			if is_instance_valid(v) and v.is_police and v.ai is PoliceDriver and not v.ghost and not v.ai.post and (Game.wanted == 0 or not Game.world.police.sees_player):
				(v.ai as PoliceDriver).beat = at
				(v.ai as PoliceDriver).curious = 0.0
				sent += 1
		if is_instance_valid(Hideout.me.guests):
			Hideout.me.guests.patrol_cd = 260.0
		Hideout.data().trouble = maxf(0.0, float(Hideout.data().trouble) - 0.10)
		if Game.wanted == 1 and not Game.world.police.sees_player:
			Game.set_wanted(0)
		text = "They believe it. Everybody free is on the way to %s" % Jobs.where(at)
		send(RoofTalk.pick(RoofTalk.ABOUT.sent), at, "about")
	else:
		Hideout.data().trouble = minf(0.98, float(Hideout.data().trouble) + 0.18)
		text = "They know that voice by now. Somebody writes down where it comes from"
		send("That voice again. Find out where that voice is.", Mission.YARD, "about")
	Game.notice.emit(text)
	Homes.tell(text)


# ---------------------------------------------------------------- the page

func watch() -> void:
	if not built() or watching:
		return
	watching = true
	Game.set_mode(Game.Mode.PLAY)
	var p := Game.world.player
	p.locked_input = true
	page.open()


func leave() -> void:
	watching = false
	var free_ := func() -> void: # a moment later, or the same key press opens the next thing
		if not watching and is_instance_valid(Game.world) and Game.world.player:
			Game.world.player.locked_input = false
	if is_inside_tree():
		get_tree().create_timer(0.15).timeout.connect(free_)
	else:
		free_.call()
	Sfx.ui("ui", -14.0, 0.7)


func _watch() -> void:
	var p := Game.world.player
	if Game.mode != Game.Mode.PLAY or p.state != Player.State.FOOT or p.hp < page.hp - 0.5 or p.arrest > 0.05 or not Warehouse.upstairs(p.global_position):
		leave()


static func marks() -> Array:
	return calls.filter(func(c: Dictionary) -> bool: return c.mark) if built() else []


## Over the picture, which goes on behind it. Up and down, the usual key, and the other one goes back.
class Page extends Control:
	var hp := 100.0
	var part := ""                             # "", where, why
	var place := Vector3.INF
	var row := 0
	var top := 0
	var since := 0.0

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func open() -> void:
		hp = Game.world.player.hp
		part = ""
		row = 0
		top = 0
		since = 0.0
		visible = true
		Sfx.ui("ui", -10.0, 0.8)

	func rows() -> Array:
		var out := []
		if part == "where":
			out.append(["Back", func() -> void: go("")])
			var w := Game.world.mission.waypoint
			if w != Vector3.INF:
				out.append(["The place marked on your map, %s" % Jobs.where(w), go.bind("why", w)])
			for q: Array in Antenna.TOWNS:
				out.append([q[0], go.bind("why", q[1])])
			for c: Dictionary in Antenna.calls.slice(0, 3):
				if (c.at as Vector3).is_finite():
					out.append([Jobs.where(c.at), go.bind("why", c.at)])
			return out
		if part == "why":
			out.append(["Back", go.bind("where")])
			for q: Array in Antenna.REASONS:
				out.append([q[0], func() -> void:
					var at := place
					go("")
					Antenna.lie(at, q[1])])
			return out
		out.append(["Turn it off", func() -> void: Antenna.me.leave()])
		out.append(["Call in something somewhere else", go.bind("where")])
		for c: Dictionary in Antenna.calls:
			out.append([c, func() -> void: _mark(c)])
		return out

	func go(what: String, at := Vector3.INF) -> void:
		part = what
		place = at
		row = 0
		top = 0

	func _mark(c: Dictionary) -> void:
		if not (c.at as Vector3).is_finite():
			return
		c.mark = not c.mark
		var m := Game.world.mission
		if c.mark:
			m.waypoint = c.at + Vector3.UP * 1.6
		elif m.waypoint != Vector3.INF and m.waypoint.distance_to(c.at) < 3.0:
			m.waypoint = Vector3.INF

	func _input(e: InputEvent) -> void:
		if not Antenna.watching or since < 0.2 or Game.mode != Game.Mode.PLAY:
			return
		var n := rows().size()
		var used := true
		if e.is_action_pressed("fwd", true) or e.is_action_pressed("ui_up", true) or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			row = maxi(0, row - 1)
			Sfx.ui("ui", -20.0, 1.0)
		elif e.is_action_pressed("back", true) or e.is_action_pressed("ui_down", true) or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			row = mini(n - 1, row + 1)
			Sfx.ui("ui", -20.0, 1.0)
		elif e.is_action_pressed("interact") or e.is_action_pressed("ui_accept") or e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			Sfx.ui("ui", -12.0, 0.8)
			(rows()[mini(row, n - 1)][1] as Callable).call()
		elif e.is_action_pressed("shove") or e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
			if part == "":
				Antenna.me.leave()
			else:
				go("" if part == "where" else "where")
		else:
			used = false
		if used:
			get_viewport().set_input_as_handled()

	func _process(dt: float) -> void:
		visible = Antenna.watching and Antenna.built() and Game.mode in [Game.Mode.PLAY, Game.Mode.PAUSE]
		if visible:
			since += dt
			queue_redraw()

	func _draw() -> void:
		var bold := Style.font("BarlowCondBold")
		var thin := Style.font("BarlowCond")
		var w := minf(size.x * 0.60, 980.0)
		var box := Rect2(64, 96, w, size.y - 192)
		draw_rect(box, Color(0.012, 0.016, 0.020, 0.86))
		draw_rect(Rect2(box.position, Vector2(4, box.size.y)), Style.SODIUM)
		var x := box.position.x + 34.0
		var y := box.position.y + 58.0
		draw_string(Style.font("Oswald"), Vector2(x, y), {"": "Police band", "where": "Where should they go?", "why": "What did you see?"}[part], HORIZONTAL_ALIGNMENT_LEFT, w - 60.0, 42, Style.PALE)
		var full := Garage.level("scanner") > 0
		var sub := "It hears this part of town. With the scanner it would hear all of it" if not full else "%d checkpoints, %d cars about. Everything they say, all over town" % [Game.world.police.checks.size(), Game.world.traffic.cars.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.is_police).size()]
		if part == "why":
			sub = "They'd %s" % ("believe it" if Antenna.odds("") > 0.8 else "probably believe it" if Antenna.odds("") > 0.5 else "ask twice" if Antenna.odds("") > 0.25 else "know that voice")
		draw_string(thin, Vector2(x, y + 32), sub, HORIZONTAL_ALIGNMENT_LEFT, w - 60.0, 23, Style.DIM)
		if part == "":
			var know := []
			know.append("Sergeant %s is on the desk" % Badge.sergeant() if Badge.heard().has("sergeant") else "Keep listening: who has the desk tonight?")
			know.append("the word is %s" % Badge.code() if Badge.heard().has("code") else "and what is the word?")
			draw_string(thin, Vector2(x, y + 60), ", ".join(know) if Badge.heard().has("sergeant") else " ".join(know), HORIZONTAL_ALIGNMENT_LEFT, w - 60.0, 23, Style.SODIUM.lightened(0.2))
			var live := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
			for i in 26: # what the set shows
				var v := absf(sin(i * 1.7 + Time.get_ticks_msec() * 0.006) * sin(i * 0.6 - Time.get_ticks_msec() * 0.0023)) * (24.0 if Sfx.talking() else 6.0 + 3.0 * live)
				draw_rect(Rect2(box.end.x - 200 + i * 6, y - 6 - v, 3, v * 2.0 + 1.0), Color(Style.SODIUM, 0.75))
		y += 100.0
		var list := rows()
		row = clampi(row, 0, list.size() - 1)
		top = clampi(top, maxi(0, row - 7), row)
		var i := top
		while i < list.size() and y < box.end.y - 44.0:
			var on := i == row
			var q: Variant = list[i][0]
			if q is String:
				draw_string(bold, Vector2(x + (12 if on else 0), y + 24), q, HORIZONTAL_ALIGNMENT_LEFT, w - 90.0, 30, Style.SODIUM if on else Style.PALE)
				y += 44.0
			else:
				var c: Dictionary = q
				var tint: Color = Style.SODIUM if on else Style.BLOOD.lightened(0.45) if c.sort == "raid" else Style.PALE
				var place_ := "%s   %s%s" % [c.clock, Jobs.where(c.at) if (c.at as Vector3).is_finite() else "the station", "   ON YOUR MAP" if c.mark else ""]
				draw_string(bold, Vector2(x + (12 if on else 0), y + 18), place_, HORIZONTAL_ALIGNMENT_LEFT, w - 90.0, 21, Color(tint, 0.75))
				var tall := thin.get_multiline_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, w - 100.0, 26).y
				draw_multiline_string(thin, Vector2(x + (12 if on else 0), y + 45), c.text, HORIZONTAL_ALIGNMENT_LEFT, w - 100.0, 26, -1, tint)
				y += 36.0 + tall
			i += 1
		if Antenna.calls.is_empty() and part == "":
			draw_string(thin, Vector2(x, y + 24), "Static. Somebody will say something soon", HORIZONTAL_ALIGNMENT_LEFT, w - 90.0, 26, Style.DIM)
		draw_string(thin, Vector2(x, box.end.y - 14), "%s, %s: up and down    %s: %s    %s: back" % [Controls.label("fwd"), Controls.label("back"), Controls.label("interact"), "choose" if part != "" else "mark it on the map", Controls.label("shove")], HORIZONTAL_ALIGNMENT_LEFT, w - 60.0, 21, Style.DIM)
