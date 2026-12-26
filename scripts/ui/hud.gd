class_name Hud extends Control
## In-game overlay: health, wanted shields, objective and marker, prompts, subtitles.
var objective: Label
var prompt_key: Label
var prompt_text: Label
var speaker: Label
var line: Label
var note: Label
var speed: Label
var line_time := 0.0
var note_time := 0.0
var objective_glow := 0.0
var pulse := 0.0
var shown_hp := 100.0
var big: Label
var small: Label
var card_time := -1.0
var clock: Label
var last_car: Vehicle
var car_time := 0.0
var shown_condition := -1.0
var aim_gap := 9.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game.mode_changed.connect(func(_m: int) -> void:
		big.visible = Game.mode != Game.Mode.PAUSE
		small.visible = big.visible)
	objective = _put(Style.label("", 30, "BarlowCondBold"), Vector2(0, 0), Vector2(64, 52), Vector2(900, 44))
	note = _put(Style.label("", 26, "BarlowCond", Style.SODIUM), Vector2(0, 0), Vector2(64, 96), Vector2(900, 40))
	prompt_key = _put(Style.label("", 26, "BarlowCondBold", Color(0.03, 0.03, 0.03)), Vector2(0.5, 1), Vector2(-60, -258), Vector2(60, 40))
	prompt_text = _put(Style.label("", 28, "BarlowCond"), Vector2(0.5, 1), Vector2(0, -260), Vector2(600, 40))
	speaker = _put(Style.label("", 24, "BarlowCondBold", Style.SODIUM), Vector2(0.5, 1), Vector2(-600, -172), Vector2(1200, 34))
	line = _put(Style.label("", 32, "BarlowCond"), Vector2(0.5, 1), Vector2(-600, -142), Vector2(1200, 90))
	speed = _put(Style.label("", 44, "BarlowCondBold"), Vector2(1, 1), Vector2(-264, -104), Vector2(200, 60))
	clock = _put(Style.label("", 46, "BarlowCondBold"), Vector2(0.5, 0), Vector2(-150, 46), Vector2(300, 60))
	big = _put(Style.label("", 118, "Oswald", Style.SODIUM), Vector2(0, 0.5), Vector2(128, -150), Vector2(1400, 170))
	small = _put(Style.label("", 34, "BarlowCond"), Vector2(0, 0.5), Vector2(134, 28), Vector2(1200, 50))
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for l: Label in [speaker, line]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
	speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prompt_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_key.add_theme_constant_override("shadow_outline_size", 0)
	prompt_key.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	add_child(Hints.new())
	add_child(WeaponWheel.new())
	add_child(Cameras.Wall.new())
	Game.subtitle.connect(_on_subtitle)
	Game.notice.connect(_on_notice)
	Game.wanted_changed.connect(func(_l: int) -> void: pulse = 1.0)


func _put(l: Label, anchor: Vector2, at: Vector2, box: Vector2) -> Label:
	add_child(l)
	l.anchor_left = anchor.x
	l.anchor_right = anchor.x
	l.anchor_top = anchor.y
	l.anchor_bottom = anchor.y
	l.offset_left = at.x
	l.offset_top = at.y
	l.offset_right = at.x + box.x
	l.offset_bottom = at.y + box.y
	return l


func attach(m: Mission) -> void:
	m.objective_changed.connect(_on_objective)
	_on_objective(m.objective)


## The name of the night, for the first few seconds.
func card() -> void:
	if Game.night == 0:
		big.text = "Free Roam"
		small.text = "%s. $%s in your pocket." % [Weather.KINDS[Game.world.weather.kind].name, Style.money(Save.cash)]
	else:
		big.text = "Night %d: %s" % [Game.night, Nights.LIST[Game.night - 1].title]
		small.text = Nights.LIST[Game.night - 1].card
	card_time = 5.5


func _on_objective(t: String) -> void:
	objective.text = t
	objective_glow = 1.0


func _on_subtitle(who: String, text: String, seconds: float) -> void:
	speaker.text = who
	line.text = text if Settings.subtitles else ""
	speaker.visible = Settings.subtitles
	line_time = seconds


func _on_notice(text: String) -> void:
	note.text = text
	note_time = 5.0


func _process(dt: float) -> void:
	visible = Game.playing() and (Net.me == null or Game.mode in [Game.Mode.PLAY, Game.Mode.CUTSCENE])
	if not visible:
		return
	line_time -= dt
	note_time -= dt
	pulse = maxf(0.0, pulse - dt * 0.8)
	objective_glow = maxf(0.0, objective_glow - dt * 0.4)
	if line_time <= 0.0:
		line.text = ""
		speaker.text = ""
	note.modulate.a = clampf(note_time, 0.0, 1.0)
	card_time -= dt
	car_time -= dt
	var pl := Game.player()
	if pl and pl.car != last_car:
		last_car = pl.car
		car_time = 5.0 if last_car else 0.0
	var show_card := clampf(minf(card_time, (5.5 - card_time) * 1.5), 0.0, 1.0)
	big.modulate.a = show_card
	small.modulate.a = show_card
	objective.modulate.a = 1.0 - show_card
	var left := Game.world.mission.clock
	clock.visible = left > 0.0
	if clock.visible:
		clock.text = "%d:%02d" % [int(left) / 60, int(left) % 60]
		clock.add_theme_color_override("font_color", Style.BLOOD if left < 20.0 and fmod(left, 1.0) > 0.5 else Style.PALE)
	objective.add_theme_color_override("font_color", Style.PALE.lerp(Style.SODIUM, objective_glow))
	var p := Game.player()
	if p:
		shown_hp = lerpf(shown_hp, p.hp, 1.0 - exp(-dt * 8.0))
		var has := p.prompt != "" and Game.mode == Game.Mode.PLAY
		var action := "gas" if p.prompt.begins_with("The engine") else p.prompt_action
		prompt_key.text = Controls.label(action if Controls.LABELS.has(action) else "interact")
		prompt_key.visible = has and action != ""
		prompt_text.text = p.prompt
		prompt_text.visible = has
		var w := prompt_text.get_theme_font("font").get_string_size(p.prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + (60.0 if action != "" else 0.0)
		prompt_key.offset_left = -w * 0.5
		prompt_key.offset_right = -w * 0.5 + 44.0
		prompt_text.offset_left = -w * 0.5 + (58.0 if action != "" else 0.0)
		speed.visible = p.car != null and Game.mode != Game.Mode.CUTSCENE and p.cam.view != PlayerCamera.View.DASH
		if p.car:
			speed.text = "%d MPH" % roundi(absf(p.car.speed) * 2.237)
	queue_redraw()


func _draw() -> void:
	var p := Game.player()
	if p == null or Game.mode == Game.Mode.CUTSCENE:
		return
	_draw_health(p)
	_draw_condition()
	_draw_wanted()
	if car_time > 0.0 and p.car:
		_draw_car(p.car)
	_draw_prompt(p)
	_draw_arms(p)
	_draw_choices()
	_draw_standoff()
	_draw_return()
	if Game.world.mission.waypoint != Vector3.INF and p.where().distance_to(Game.world.mission.waypoint) < 14.0:
		Game.world.mission.waypoint = Vector3.INF
	_draw_marker(p, Game.world.mission.waypoint, Style.COP_BLUE)
	for e: Dictionary in Finder.marks(): # close to a car that was marked: that one
		if p.where().distance_squared_to(e.at) < 4900.0:
			_draw_marker(p, e.at + Vector3.UP * 1.9, Finder.TINT)
	for e: Dictionary in Lookout.moving:
		_draw_marker(p, e.at + Vector3.UP * 1.9, Style.COP_BLUE.lightened(0.25) if e.police else Lookout.TINT)
	_draw_marker(p, Game.world.mission.aside, Style.PALE)
	_draw_marker(p, Game.world.mission.marker, Style.SODIUM)
	if p.arrest > 0.02:
		var c := Vector2(size.x * 0.5, size.y * 0.62)
		var flash := Style.COP_BLUE if fmod(Time.get_ticks_msec() * 0.004, 1.0) < 0.5 else Style.BLOOD
		draw_rect(Rect2(c - Vector2(130, 3), Vector2(260, 6)), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(c - Vector2(130, 3), Vector2(260 * minf(1.0, p.arrest), 6)), flash)
		draw_string(Style.font("BarlowCondBold"), c + Vector2(-130, -12), "THEY'VE GOT YOU. FIGHT LOOSE", HORIZONTAL_ALIGNMENT_CENTER, 260, 20, Style.PALE)


## Somebody is being given back: who, for how much, and where. Stays until it is over.
func _draw_return() -> void:
	var y := 162.0
	var f := Style.font("BarlowCond")
	for t: String in Helper.status():
		Hints.faint(self, f, Vector2(size.x - 48.0 - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, Hints.SMALL).x, y), t, 0.85)
		y += 24.0


## What is in his hand, right over his health, and where a gun points.
func _draw_arms(p: Player) -> void:
	var a := p.arms
	if p.car and p.rides <= 0 or a == null:
		return
	var id := p.weapon
	if Arms.gun(id):
		if p.car or p.state == Player.State.FOOT and p.cam.view == PlayerCamera.View.FOOT:
			var per := size.y * 0.5 / tan(deg_to_rad(p.cam.fov) * 0.5)
			var c := size * 0.5
			var gap := (3.0 + float(Arms.LIST[id].get("wide", 0.004)) * per) * (1.25 - 0.25 * a.steady)
			for w: Array in [[Color(0, 0, 0, 0.45), 4.0, 1.0], [Style.PALE, 2.0, 0.0]]:
				for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					draw_line(c + d * (gap - w[2]), c + d * (gap + 8.0 + w[2]), w[0], w[1])
		var at := Vector2(64, size.y - 100)
		var t := "Loading" if a.loading > 0.0 else "%d in it, %d on you" % [Arms.loaded(id), int(Arms.own().shots.get(id, 0)) - Arms.loaded(id)]
		draw_string_outline(Style.font("BarlowCondBold"), at, "%s   %s" % [Arms.LIST[id].name, t], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 5, Color(0, 0, 0, 0.55))
		draw_string(Style.font("BarlowCondBold"), at, "%s   %s" % [Arms.LIST[id].name, t], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Style.PALE)
	elif a.show_for > 0.0:
		var at := Vector2(64, size.y - 100)
		var k := clampf(a.show_for * 2.0, 0.0, 1.0)
		draw_string_outline(Style.font("BarlowCondBold"), at, a.shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 5, Color(0, 0, 0, 0.55 * k))
		draw_string(Style.font("BarlowCondBold"), at, a.shown, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(Style.PALE, k))


## What can be said to somebody on the chair: the numbers pick, so do up, down and the usual key.
func _draw_choices() -> void:
	var m := Game.world.mission
	var c: Crime = m.crimes.active if m.crimes and m.crimes.active else m.tasks.crime if m.tasks else null
	var rows: Array = Badge.me.choices() if is_instance_valid(Badge.me) else []
	if rows.is_empty() and c is CrimeShakedown:
		rows = (c as CrimeShakedown).choices()
	if rows.is_empty():
		return
	var f := Style.font("BarlowCondBold")
	var at := Vector2(size.x * 0.62, size.y * 0.42)
	var i := 0
	for q: Array in rows:
		var t := "%s%s" % ["%d   " % (i + 1) if i < 6 else "%s   " % Controls.label("interact") if q[2] else "     ", q[0]]
		var col := Style.SODIUM if q[2] else Style.PALE if q[1] else Color(Style.PALE, 0.35)
		draw_string_outline(f, at + Vector2(0, i * 34), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, 6, Color(0, 0, 0, 0.6))
		draw_string(f, at + Vector2(0, i * 34), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, col)
		i += 1


## The police outside: how long they wait, and what can be asked for.
func _draw_standoff() -> void:
	if not is_instance_valid(Standoff.me):
		return
	var s := Standoff.me
	var b := Style.font("BarlowCondBold")
	var x := size.x * 0.5
	if s.deal == "road":
		var t := "The road is clear. %d s to let them go" % ceili(s.wait) if s.hostage() else "Head start: %d s" % ceili(s.wait)
		draw_string_outline(b, Vector2(0, 152), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, 6, Color(0, 0, 0, 0.6))
		draw_string(b, Vector2(0, 152), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, Style.SODIUM)
		return
	if s.in_store() and is_instance_valid(s.man) and not s.storm:
		var low := s.clock < 15.0
		var t := "The police come in: %d s" % ceili(s.clock)
		draw_string_outline(b, Vector2(0, 152), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, 6, Color(0, 0, 0, 0.6))
		draw_string(b, Vector2(0, 152), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, Style.BLOOD.lightened(0.35) if low else Style.PALE)
		draw_rect(Rect2(x - 130, 166, 260, 5), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(x - 130, 166, 260.0 * clampf(s.clock / 60.0, 0.0, 1.0), 5), Style.BLOOD if low else Style.PALE)
	if not s.hostage() or not is_instance_valid(s.man) or s.storm:
		return
	var rows := [["shove", "Let them walk out"]]
	if s.deal == "ask":
		rows.push_front(["", "He's asking for the road"])
	else:
		if s.given < Standoff.TIMES:
			rows.push_front(["ask2", "Ask for time"])
		rows.push_front(["ask1", "Ask for a clear road"])
	var at := Vector2(size.x - 380.0, size.y * 0.5 - 40.0)
	for r: Array in rows:
		var key := Hints.key(r[0])
		var gap := 0.0
		if key != "":
			gap = maxf(38.0, b.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 18.0)
			draw_rect(Rect2(at.x, at.y - 25.0, gap, 34.0), Style.PALE)
			draw_string(b, Vector2(at.x, at.y + 1.0), key, HORIZONTAL_ALIGNMENT_CENTER, gap, 24, Color(0.03, 0.03, 0.03))
			gap += 14.0
		draw_string_outline(b, Vector2(at.x + gap, at.y), r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, 0.65))
		draw_string(b, Vector2(at.x + gap, at.y), r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Style.PALE)
		at.y += 44.0


## What you just got into, and what it's good at.
func _draw_car(v: Vehicle) -> void:
	var a := clampf(minf(car_time, (5.0 - car_time) * 3.0), 0.0, 1.0)
	var at := Vector2(size.x - 364, size.y - 316)
	draw_string_outline(Style.font("BarlowCondBold"), at, v.spec.name, HORIZONTAL_ALIGNMENT_RIGHT, 300, 32, 6, Color(0, 0, 0, a * 0.55))
	draw_string(Style.font("BarlowCondBold"), at, v.spec.name, HORIZONTAL_ALIGNMENT_RIGHT, 300, 32, Color(Style.PALE, a))
	draw_string(Style.font("BarlowCond"), at + Vector2(0, 28), v.spec.type, HORIZONTAL_ALIGNMENT_RIGHT, 300, 22, Color(Style.SODIUM, a))
	var y := at.y + 58.0
	for b: Array in CarSpecs.bars(v.kind):
		draw_string(Style.font("BarlowCond"), Vector2(at.x + 40, y), b[0], HORIZONTAL_ALIGNMENT_LEFT, 100, 20, Color(Style.PALE, a * 0.85))
		draw_rect(Rect2(at.x + 140, y - 9, 160, 6), Color(0, 0, 0, a * 0.5))
		draw_rect(Rect2(at.x + 140, y - 9, 160.0 * b[1], 6), Color(Style.PALE, a))
		y += 26.0


## What the car you have to deliver can still take, above your own health.
func _draw_condition() -> void:
	var left := Game.world.mission.condition()
	var what := "Car condition"
	var other: Array = Game.world.mission.tasks.bar() if left < 0.0 else []
	if other.is_empty() and left < 0.0 and Joint.me and Joint.me.with != 0:
		other = Joint.me.jobs.get(Joint.me.with, {}).get("bar", [])
	if not other.is_empty():
		left = other[0]
		what = other[1]
	shown_condition = left if shown_condition < 0.0 or left < 0.0 else lerpf(shown_condition, left, 0.12)
	if left < 0.0:
		_draw_suspicion()
		return
	var at := Vector2(64, size.y - 122)
	var bad := left < 0.35
	draw_string_outline(Style.font("BarlowCond"), at + Vector2(0, -9), what, HORIZONTAL_ALIGNMENT_LEFT, 250, 20, 5, Color(0, 0, 0, 0.5))
	draw_string(Style.font("BarlowCond"), at + Vector2(0, -9), what, HORIZONTAL_ALIGNMENT_LEFT, 250, 20, Style.PALE)
	draw_rect(Rect2(at, Vector2(250, 7)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(at, Vector2(250.0 * shown_condition, 7)), Style.BLOOD if bad else Style.SODIUM)


## How sure real officers are that he isn't one. It fills, and then it is over.
func _draw_suspicion() -> void:
	var s := Badge.me.bar() if is_instance_valid(Badge.me) else -1.0
	if s < 0.0:
		return
	var at := Vector2(64, size.y - 134)
	draw_string_outline(Style.font("BarlowCond"), at + Vector2(0, -9), "Suspicion", HORIZONTAL_ALIGNMENT_LEFT, 250, 20, 5, Color(0, 0, 0, 0.5))
	draw_string(Style.font("BarlowCond"), at + Vector2(0, -9), "Suspicion", HORIZONTAL_ALIGNMENT_LEFT, 250, 20, Style.PALE)
	draw_rect(Rect2(at, Vector2(250, 7)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(at, Vector2(250.0 * s, 7)), Style.BLOOD.lightened(0.15) if s > 0.65 else Style.SODIUM)


func _draw_health(p: Player) -> void:
	var at := Vector2(64, size.y - 76)
	var full := 250.0
	var hurt := p.hp < 35.0
	draw_rect(Rect2(at, Vector2(full, 7)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(at, Vector2(full * p.hp / 100.0, 7)), Style.BLOOD if hurt else Style.PALE)
	if shown_hp > p.hp + 0.5:
		draw_rect(Rect2(at + Vector2(full * p.hp / 100.0, 0), Vector2(full * (shown_hp - p.hp) / 100.0, 7)), Style.BLOOD)
	if p.car == null and p.stamina < 0.98:
		draw_rect(Rect2(at + Vector2(0, 11), Vector2(full * p.stamina, 2)), Style.DIM)
	if p.car:
		draw_rect(Rect2(at + Vector2(0, 11), Vector2(full * maxf(0.0, p.car.hp) / 100.0, 2)), Style.SODIUM)


func _draw_wanted() -> void:
	if Game.wanted == 0 and pulse <= 0.0:
		return
	var hidden := Game.unseen > 1.5
	for i in 3:
		var c := Vector2(size.x - 84 - (2 - i) * 46, 74)
		var on := i < Game.wanted
		var s := 1.0 + (pulse * 0.35 if i == Game.wanted - 1 else 0.0)
		var pts := PackedVector2Array()
		for q: Vector2 in [Vector2(-13, -15), Vector2(0, -18), Vector2(13, -15), Vector2(14, 2), Vector2(8, 13), Vector2(0, 19), Vector2(-8, 13), Vector2(-14, 2)]:
			pts.append(c + q * s)
		var col := Color(0, 0, 0, 0.45)
		if on:
			var beat := fmod(Time.get_ticks_msec() * 0.0024 + i * 0.5, 1.0) < 0.5
			col = Color(Style.PALE, 0.5) if hidden else (Style.COP_BLUE if beat else Color(0.95, 0.18, 0.14))
		draw_colored_polygon(pts, col)
	if Game.wanted > 0 and hidden:
		draw_string(Style.font("BarlowCond"), Vector2(size.x - 364, 118), _cover_text(), HORIZONTAL_ALIGNMENT_RIGHT, 300, 22, Style.DIM)


func _cover_text() -> String:
	var u := Game.world.police
	if u.hidden():
		return "Hidden"
	if u.fooled():
		return "They want another car"
	return "Out of sight"


func _draw_prompt(p: Player) -> void:
	if not prompt_key.visible:
		return
	var r := Rect2(prompt_key.position + Vector2(-2, 2), Vector2(48, 36))
	draw_rect(r, Style.PALE)
	if p.progress > 0.0:
		draw_rect(Rect2(r.position + Vector2(0, 42), Vector2(r.size.x + 14 + prompt_text.get_minimum_size().x, 3)), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(r.position + Vector2(0, 42), Vector2((r.size.x + 14 + prompt_text.get_minimum_size().x) * p.progress, 3)), Style.SODIUM)


func _draw_marker(p: Player, m: Vector3, tint: Color) -> void:
	if m == Vector3.INF:
		return
	var cam := p.cam
	var gap := p.where().distance_to(m)
	var at := cam.unproject_position(m)
	var behind := cam.is_position_behind(m)
	var c := size * 0.5
	var edge := Rect2(Vector2(70, 150), size - Vector2(140, 330))
	if behind or not edge.has_point(at):
		var d := (at - c) * (-1.0 if behind else 1.0)
		if d.length() < 1.0:
			d = Vector2.DOWN
		var k := minf(absf((edge.size.x * 0.5) / d.x) if d.x != 0.0 else 1e9, absf((edge.size.y * 0.5) / d.y) if d.y != 0.0 else 1e9)
		at = edge.get_center() + d * k
	var a := clampf((gap - 2.0) / 6.0, 0.0, 0.9)
	var pts := PackedVector2Array([at + Vector2(0, -9), at + Vector2(8, 0), at + Vector2(0, 9), at + Vector2(-8, 0)])
	draw_colored_polygon(pts, Color(tint, a))
	draw_string_outline(Style.font("BarlowCondBold"), at + Vector2(-60, 32), "%d m" % roundi(gap), HORIZONTAL_ALIGNMENT_CENTER, 120, 20, 5, Color(0, 0, 0, a * 0.6))
	draw_string(Style.font("BarlowCondBold"), at + Vector2(-60, 32), "%d m" % roundi(gap), HORIZONTAL_ALIGNMENT_CENTER, 120, 20, Color(Style.PALE, a))
