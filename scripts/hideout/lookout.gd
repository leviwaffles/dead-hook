class_name Lookout extends Node3D
## The corner of the roof over the yard and the alley: a stool, a tin roof, and big binoculars on a stand. Whatever is looked at gets its name,
## and one key puts it on the map. A parked car is marked like one the computer found; whoever moves is lost once nobody has seen him for a while.
const STAND := Vector2(36.35, 1.25)
const STOOL := Vector2(35.9, 2.35)
const DANNY := Vector2(35.3, 2.2)
const EYE := 1.62
const NEARLY := 4.2                         # fields of view, in degrees
const WIDE := 24.0
const FAR := 185.0
const LOSE := 40.0                         # seconds out of sight until a mark is gone
const AWAKE := 260.0                       # how long Danny lasts
const TINT := Color(0.95, 0.80, 0.45)
static var me: Lookout
static var watching := false
static var moving: Array[Dictionary] = []  # what was marked and can move: {node, name, police, at, lost}
var h: Hideout
var set_: RoofSet
var glass: Glass
var yaw := 0.0
var pitch := -0.12
var fov := 14.0
var hp := 0.0
var since := 0.0
var seen: Node3D                           # what stands in the middle of the picture
var seen_as := ""
var seen_at := Vector3.INF
var beat := 0.0
var turn_: Node3D                          # the binoculars themselves
var called := {}                           # patrols Danny has called out: when


static func built() -> bool:
	return is_instance_valid(me)


static func book() -> Dictionary:
	var d := Hideout.data()
	if not d.has("lookout"):
		d["lookout"] = {"danny": false, "awake": 0.0}
	return d["lookout"]


func _init(house: Hideout) -> void:
	h = house
	me = self
	watching = false
	moving.clear()


func _exit_tree() -> void:
	if watching:
		leave()
	if me == self:
		me = null
		moving.clear()


func _ready() -> void:
	set_ = RoofSet.new(h.w)
	add_child(set_)
	set_.global_transform = h.w.global_transform
	_build()
	glass = Glass.new()
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	layer.add_child(glass)


func _build() -> void:
	var s := set_
	s.open("lookout")
	var wd := Furnish.wood(Color(0.34, 0.27, 0.20))
	var st := Furnish.iron(Color(0.17, 0.18, 0.18))
	for i in 9: # boards to stand on
		s.b(Furnish.wood([Color(0.34, 0.27, 0.20), Color(0.29, 0.24, 0.18), Color(0.38, 0.30, 0.22)][i % 3]), 34.0 + i * 0.41, 0.42, 0.39, 3.1, 0.0, 0.035)
	for q: Vector2 in [Vector2(34.05, 0.45), Vector2(37.6, 0.45), Vector2(34.05, 3.4), Vector2(37.6, 3.4)]:
		s.b(wd, q.x, q.y, 0.09, 0.09, 0.0, 2.36 if q.y < 1.0 else 2.62, true)
	# the roof, a little lower in front, where the water runs off
	var tin := Mat.surf("paintedMetal", 1.2, Color(0.30, 0.31, 0.30), {"desat": 0.7})
	for i in 13:
		var u := 33.85 + i * 0.31
		s.rod(tin, Vector3(u + 0.08, 0.15, 2.40), Vector3(u + 0.08, 3.75, 2.70), 0.045, 6)
	s.k.quad(tin, Warehouse.loc(33.85, 0.15, s.y + 2.40), Warehouse.loc(33.85, 3.75, s.y + 2.70), Warehouse.loc(37.85, 3.75, s.y + 2.70), Warehouse.loc(37.85, 0.15, s.y + 2.40))
	s.k.quad(tin, Warehouse.loc(37.85, 0.15, s.y + 2.39), Warehouse.loc(37.85, 3.75, s.y + 2.69), Warehouse.loc(33.85, 3.75, s.y + 2.69), Warehouse.loc(33.85, 0.15, s.y + 2.39))
	s.block(33.85, 0.15, 4.0, 3.6, 2.45, 0.2)
	for v: float in [0.45, 3.4]:
		s.b(wd, 33.95, v, 3.8, 0.08, 2.28 if v < 1.0 else 2.54, 0.08)
	# a rail on the open side
	for z: float in [0.52, 1.02]:
		s.rod(st, Vector3(34.1, 0.5, z), Vector3(34.1, 2.1, z), 0.02)
	s.rod(st, Vector3(34.1, 2.1, 0.0), Vector3(34.1, 2.1, 1.02), 0.02)
	s.block(34.05, 0.5, 0.08, 1.65, 0.0, 1.05)
	# stool
	var c := Vector3(STOOL.x, STOOL.y, 0.0)
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		s.rod(st, c + Vector3(cos(a) * 0.2, sin(a) * 0.2, 0.0), c + Vector3(cos(a) * 0.12, sin(a) * 0.12, 0.66), 0.013)
	s.b(Furnish.cloth(Color(0.22, 0.07, 0.05)), STOOL.x - 0.17, STOOL.y - 0.17, 0.34, 0.34, 0.66, 0.07, false, 0.03)
	# a thermos, a cup and an ashtray on a crate
	s.b(wd, 36.95, 2.55, 0.45, 0.40, 0.0, 0.48, true)
	s.rod(Furnish.iron(Color(0.10, 0.22, 0.14)), Vector3(37.05, 2.7, 0.48), Vector3(37.05, 2.7, 0.76), 0.045, 12)
	s.rod(Furnish.paper(), Vector3(37.25, 2.8, 0.48), Vector3(37.25, 2.8, 0.57), 0.035, 10)
	# the stand
	var g := Vector3(STAND.x, STAND.y - 0.45, 0.0)
	for i in 3:
		var a := i * TAU / 3.0 + 0.5
		s.rod(st, g + Vector3(cos(a) * 0.32, sin(a) * 0.32, 0.0), g + Vector3(0, 0, 1.05), 0.017)
	s.rod(st, g + Vector3(0, 0, 0.95), g + Vector3(0, 0, 1.36), 0.026)
	s.small_lamp(35.8, 3.0, 2.25, Color(1.0, 0.70, 0.38), 1.6, 5.0)
	s.done()
	turn_ = Node3D.new()
	s.root.add_child(turn_)
	turn_.position = Warehouse.loc(g.x, g.y, s.y + 1.44)
	var k := Kit.new()
	var dark := Furnish.iron(Color(0.09, 0.10, 0.09))
	var green := Furnish.iron(Color(0.16, 0.20, 0.14))
	for x: float in [-0.075, 0.075]:
		k.tube(green, PackedVector3Array([Vector3(x, 0, -0.30), Vector3(x, 0, 0.06)]), 0.062, 14, Color.WHITE, -1.0, true)
		k.tube(dark, PackedVector3Array([Vector3(x, 0, -0.36), Vector3(x, 0, -0.29)]), 0.072, 14, Color.WHITE, -1.0, true)
		k.tube(dark, PackedVector3Array([Vector3(x * 0.6, 0.0, 0.05), Vector3(x * 0.6, 0.0, 0.20)]), 0.026, 12, Color.WHITE, -1.0, true)
	k.cbox(dark, Vector3(0, -0.045, -0.1), Vector3(0.16, 0.05, 0.1))
	k.commit(turn_, "glasses", false, 0.0)


# ---------------------------------------------------------------- who is there

func run(p: Player) -> bool:
	if watching or not p.can_act() or p.action != "" or p.haul.who or p.haul.thing or not RoofSet.up_here(p.global_position):
		return false
	if RoofSet.near(p, RoofSet.at(STAND.x, STAND.y - 0.45), 1.45):
		if RoofSet.offer(p, RoofSet.at(STAND.x, STAND.y - 0.45), 1.45, "Look through the binoculars"):
			watch()
		return true
	var man: Npc = Helper.me.man if Helper.me else null
	if Helper.hired() and asleep() and is_instance_valid(man) and RoofSet.near(p, man.global_position, 1.8):
		if RoofSet.offer(p, man.global_position, 1.8, "Wake %s" % Helper.NAME):
			post(true)
		return true
	return false


## Sends Danny up to keep watch, or calls him down.
static func post(on: bool) -> void:
	if Homes.ask("watch", [on]):
		return
	var b := book()
	var woke: bool = on and b.danny and float(b.awake) >= AWAKE
	b.danny = on
	b.awake = 0.0
	if woke and Helper.me:
		RoofTalk.danny(Helper.me.man, "wake")


static func asleep() -> bool:
	return built() and book().danny and float(book().awake) >= AWAKE


## The row on Danny's page.
static func row() -> Array:
	if not built():
		return []
	if asleep():
		return ["Asleep on the roof. Wake him", func() -> void: post(true); Helper.me.page()]
	return ["Come down from the lookout", func() -> void: post(false); Helper.me.page()] if book().danny else ["Keep watch on the roof, and call out patrols", func() -> void: post(true); Helper.me.page()]


# ---------------------------------------------------------------- looking

func watch() -> void:
	var p := Game.world.player
	watching = true
	since = 0.0
	hp = p.hp
	yaw = p.cam.yaw
	pitch = clampf(p.cam.pitch, -0.6, 0.3)
	fov = 14.0
	p.locked_input = true
	p.velocity = Vector3.ZERO
	Sfx.ui("ui", -10.0, 0.8)


func leave() -> void:
	watching = false
	seen = null
	var p := Game.world.player if is_instance_valid(Game.world) else null
	if p:
		p.locked_input = false
		p.cam.yaw = yaw
		p.cam.pitch = pitch
	Sfx.ui("ui", -14.0, 0.7)


static func eye() -> Vector3:
	return RoofSet.at(STAND.x + 0.05, STAND.y - 0.95, EYE)


## The picture while he looks through. True when it is taken care of. See PlayerCamera.
func look(cam: PlayerCamera, dt: float) -> bool:
	if not watching:
		return false
	var by := Vector2(cam.yaw - yaw, cam.pitch - pitch) # what the mouse or the stick has moved since the last picture
	if since > 0.0:
		var slow := fov / 60.0
		yaw = wrapf(yaw + wrapf(by.x, -PI, PI) * slow, -PI, PI)
		pitch = clampf(pitch + by.y * slow, -0.7, 0.45)
	cam.yaw = yaw
	cam.pitch = pitch
	since += dt
	var sway := Vector2(sin(since * 0.9) + sin(since * 2.3) * 0.4, cos(since * 0.7) + sin(since * 1.9) * 0.4) * 0.0011
	var b := Basis.from_euler(Vector3(pitch + sway.y, yaw + sway.x, 0))
	cam.steady = b
	cam.global_transform = Transform3D(b, eye())
	cam.fov = lerpf(cam.fov, fov, 1.0 - exp(-dt * 9.0)) if since > 0.05 else fov
	turn_.global_basis = b
	return true


func _process(dt: float) -> void:
	if not watching:
		return
	var p := Game.world.player
	if Game.mode == Game.Mode.PAUSE:
		return
	if Game.mode != Game.Mode.PLAY or p.state != Player.State.FOOT or p.hp < hp - 0.5 or p.arrest > 0.05:
		leave()
		return
	hp = p.hp
	fov = clampf(fov * exp((Input.get_action_strength("back") - Input.get_action_strength("fwd")) * dt * 1.6), NEARLY, WIDE)


func _unhandled_input(e: InputEvent) -> void:
	if watching and e is InputEventMouseButton and e.pressed and Game.playing():
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			fov = clampf(fov * (0.86 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.16), NEARLY, WIDE)
			get_viewport().set_input_as_handled()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(Game.world):
		return
	beat -= dt
	if beat <= 0.0:
		beat = 0.12
		if watching:
			_name()
		_follow(0.12)
		_danny(0.12)
		set_.visible = Game.player_pos().distance_to(RoofSet.at(STAND.x, STAND.y)) < 130.0 and Game.player_pos().y > -2.0
	if not watching or since < 0.25 or Game.mode != Game.Mode.PLAY:
		return
	if Input.is_action_just_pressed("interact"):
		leave()
	elif Input.is_action_just_pressed("shove") and is_instance_valid(seen):
		_mark()


## What is nearest to the middle of the picture and can be seen from here.
func _name() -> void:
	var from := eye()
	var ahead := -Basis.from_euler(Vector3(pitch, yaw, 0)).z
	var best := 1e9
	seen = null
	seen_as = ""
	for o: Variant in Game.world.traffic.cars + Game.world.crowd.npcs:
		if not is_instance_valid(o) or not o.is_inside_tree() or not o.visible:
			continue
		var man: bool = o is Npc
		if man and (o.state == Npc.S.DRIVE or o.guest or not o.is_visible_in_tree()):
			continue
		var at: Vector3 = o.global_position + Vector3.UP * (0.9 if man else 0.7)
		var to := at - from
		var gap := to.length()
		if gap > FAR or gap < 3.0:
			continue
		var off := ahead.angle_to(to)
		var room := deg_to_rad(fov) * 0.10 + atan((0.5 if man else 2.0) / gap)
		if off > room:
			continue
		var score := off / room + (0.0 if man else 0.25)
		if score < best and _clear(from, at, o):
			best = score
			seen = o
			seen_at = at
	if seen:
		seen_as = call_it(seen)


func _clear(from: Vector3, at: Vector3, o: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, at, 1)
	if o is CollisionObject3D:
		q.exclude = [o.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


static func call_it(o: Node3D) -> String:
	if o is Vehicle:
		var v: Vehicle = o
		if v.is_police:
			return "Police car" + (", parked" if absf(v.speed) < 0.6 else ", on patrol" if Game.wanted == 0 else ", in a hurry")
		var n := str(CarSpecs.of(v.kind).name) if CarSpecs.knows(v.kind) else "Car"
		if v.driver is Npc and v.driver.has_meta("regular"):
			return "%s in a %s" % [Regulars.card(int(v.driver.get_meta("regular"))).name, n]
		return n + ("" if v.driver else ", parked")
	var m: Npc = o
	if m.has_meta("regular"):
		var c := Regulars.card(int(m.get_meta("regular")))
		return "%s, %s" % [c.name, c.does] if m.state == Npc.S.WALK else str(c.name)
	if Sidekick.is_him(m):
		return Helper.NAME
	var what := "Police officer" if m.role == "cop" else "Woman" if m.voice >= 4 else "Man"
	return what + (", lying down" if m.state == Npc.S.DOWN else ", running" if m.state == Npc.S.FLEE else "")


# ---------------------------------------------------------------- marks

static func many() -> int:
	return Finder.marks().size() + moving.size()


static func _of(o: Node3D) -> int:
	for i in moving.size():
		if moving[i].node == o:
			return i
	return -1


func _mark() -> void:
	var o := seen
	var i := _of(o)
	if i >= 0:
		moving.remove_at(i)
		Sfx.ui("ui", -10.0, 0.8)
		return
	if o is Vehicle and o.has_meta("spot") and o.get_meta("spot") is Array and not o.is_police and o.driver == null and not o.stolen:
		var spot: Array = o.get_meta("spot")
		var list := Finder._spots(spot[0])
		if int(spot[1]) < list.size():
			var e := Finder._book(spot[0], spot[1], o.kind, list[spot[1]])
			if Finder.mark(e, not e.mark):
				Sfx.ui("ui", -10.0, 1.3 if e.mark else 0.8)
			return
	if many() >= Finder.MOST:
		Game.notice.emit("The map has room for %d marks" % Finder.MOST)
		return
	moving.append({"node": o, "name": call_it(o).get_slice(",", 0), "police": o is Vehicle and o.is_police or o is Npc and o.role == "cop", "at": o.global_position, "lost": 0.0})
	Sfx.ui("ui", -10.0, 1.3)


func _follow(dt: float) -> void:
	for e: Dictionary in moving.duplicate():
		var o: Variant = e.node
		if not is_instance_valid(o) or not o.is_inside_tree():
			moving.erase(e)
			Game.notice.emit("Lost sight of the mark: %s" % e.name)
			continue
		var at: Vector3 = o.global_position + Vector3.UP
		var from := eye() if watching else Game.world.player.cam.global_position
		if from.distance_to(at) < FAR and _clear(from, at, o) or Helper.hired() and book().danny and not asleep() and eye().distance_to(at) < 120.0 and _clear(eye(), at, o):
			e.at = o.global_position
			e.lost = 0.0
			continue
		e.lost += dt
		if e.lost > LOSE:
			moving.erase(e)
			Game.notice.emit("Lost sight of the mark: %s" % e.name)


## A regular who is in the glasses is being followed.
static func eyes_on(n: Npc) -> bool:
	return watching and built() and is_instance_valid(me.seen) and (me.seen == n or me.seen is Vehicle and me.seen.driver == n)


# ---------------------------------------------------------------- Danny on watch

func _danny(dt: float) -> void:
	if not Homes.keeper() or not Helper.hired() or not book().danny or Helper.me == null or Helper.me.stage != "roof" or not Aloft.me.there:
		return
	var b := book()
	if float(b.awake) >= AWAKE:
		return
	b.awake = float(b.awake) + dt
	var man := Helper.me.man
	if not is_instance_valid(man):
		return
	if float(b.awake) >= AWAKE:
		Game.notice.emit("It's quiet up at the lookout. Too quiet for %s" % Helper.NAME)
		Homes.tell("It's quiet up at the lookout. Too quiet for %s" % Helper.NAME)
		return
	var now := Time.get_ticks_msec() * 0.001
	for v: Variant in Game.world.traffic.cars:
		if not is_instance_valid(v) or not v.is_police or v.keep and absf(v.speed) < 1.0:
			continue
		var at: Vector3 = v.global_position + Vector3.UP
		if eye().distance_to(at) > 115.0 or now - float(called.get(v.get_instance_id(), -99.0)) < 45.0 or not _clear(eye(), at, v):
			continue
		called[v.get_instance_id()] = now
		RoofTalk.danny(man, "patrol")
		var side := at - RoofSet.at(20.0, 9.0)
		var note := "%s sees a police car to the %s, %d m away" % [Helper.NAME, ("east" if side.x > 0.0 else "west") if absf(side.x) > absf(side.z) else ("south" if side.z > 0.0 else "north"), roundi(side.length())]
		Game.notice.emit(note)
		Homes.tell(note)
		if many() < Finder.MOST and _of(v) < 0:
			moving.append({"node": v, "name": "Police car", "police": true, "at": v.global_position, "lost": 0.0})
		break


## The round picture, drops on the glass, and the name of what is in the middle.
class Glass extends Control:
	var pane := ColorRect.new()

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pane.show_behind_parent = true
		pane.material = ShaderMaterial.new()
		pane.material.shader = load("res://shaders/binoculars.gdshader")
		add_child(pane)

	func _process(_dt: float) -> void:
		visible = Lookout.watching and Lookout.built() and Game.mode in [Game.Mode.PLAY, Game.Mode.PAUSE]
		if visible:
			pane.material.set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
			pane.material.set_shader_parameter("rain", Weather.rain)
			queue_redraw()

	func _draw() -> void:
		var o := Lookout.me
		var f := Style.font("BarlowCondBold")
		var c := size * 0.5
		for q: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_line(c + q * 14.0, c + q * 26.0, Color(Style.PALE, 0.55), 1.5)
		if is_instance_valid(o.seen):
			var cam := Game.world.player.cam
			var at := cam.unproject_position(o.seen_at)
			var on := Lookout._of(o.seen) >= 0
			if o.seen is Vehicle and o.seen.has_meta("spot"):
				on = on or Finder.marks().any(func(e: Dictionary) -> bool: return Vector2(e.at.x - o.seen.global_position.x, e.at.z - o.seen.global_position.z).length() < 1.5)
			var tint := Style.COP_BLUE.lightened(0.35) if o.seen_as.begins_with("Police") else Lookout.TINT if on else Style.PALE
			for k in 4:
				var d := Vector2(-1 if k % 2 == 0 else 1, -1 if k < 2 else 1) * 26.0
				draw_line(at + d, at + d - Vector2(d.x * 0.45, 0), tint, 2.0)
				draw_line(at + d, at + d - Vector2(0, d.y * 0.45), tint, 2.0)
			var t := "%s   %d m" % [o.seen_as, roundi(Lookout.eye().distance_to(o.seen_at))]
			draw_string_outline(f, Vector2(0, c.y + size.y * 0.30), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, 7, Color(0, 0, 0, 0.8))
			draw_string(f, Vector2(0, c.y + size.y * 0.30), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, tint)
			var w := "%s: %s" % [Controls.label("shove"), "take the mark off" if on else "mark it on the map"]
			draw_string_outline(Style.font("BarlowCond"), Vector2(0, c.y + size.y * 0.30 + 30.0), w, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, 6, Color(0, 0, 0, 0.8))
			draw_string(Style.font("BarlowCond"), Vector2(0, c.y + size.y * 0.30 + 30.0), w, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Style.PALE)
		var words := "%s, %s or the wheel: closer and wider    %s: stop looking" % [Controls.label("fwd"), Controls.label("back"), Controls.label("interact")]
		draw_string(Style.font("BarlowCond"), Vector2(0, size.y - 22.0), words, HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, Style.PALE)
