class_name CrimeProtection extends Crime
## Protection money: five shops on a block. Most pay, some need a talk, some need a window. A paid-up block is yours and pays every night, until
## you push it too hard or a rival crew takes it. Options: cell, shops (list of {at, out, name, how, lines}), rivals, free (one Nick pays for).
const MOODS := ["pays", "pays", "short", "refuses", "begs", "brave", "pays"]
const SAY := {
	"pays": [["Here. Same as last week. Same as every week.", "Take it. Tell them we're good.", "I had it ready. See? In the envelope."]],
	"short": [["It's a little light. It's been raining since Tuesday.", "Half now. Half when the sun comes out."]],
	"refuses": [["No. Not this month. Not any month.", "I pay taxes. That's enough thieves."]],
	"begs": [["My wife's in the hospital. Please. Next week.", "I open at six, I close at two. There's nothing left."]],
	"brave": [["I got the precinct on the phone right now.", "Touch my window. Go ahead. I dare you."]],
}
const KEEPERS := [["worker", {}], ["brown", {}], ["woman2", {}], ["denim", {}], ["coat", {}]]
var shops: Array = []
var keeper: Npc
var here := -1
var push := 0                             # how hard this block has been leaned on
var took := 0
var rivals: Array = []
var came := false
var broke: Array = []                     # windows, for the others to see: [place, way]
var theirs := {}                          # shops one of the others is dealing with: number -> the man in the door


func start() -> void:
	var k: Vector2i = o.cell
	home = City.cell_pos(k)
	if o.has("shops"):
		shops = o.shops.duplicate(true)
	else:
		var list: Array = Crimes.fronts(k)
		list.shuffle()
		var side := []
		for f: Dictionary in list:
			if side.size() < 5 and not side.any(func(g: Dictionary) -> bool: return flat(g.at, f.at) < 9.0):
				side.append(f)
		var moods := MOODS.duplicate()
		moods.shuffle()
		for i in side.size():
			shops.append({"at": side[i].at, "out": side[i].out, "name": side[i].sign if side[i].sign != "" else ["the tailor", "the shoe repair", "the record shop", "the plumber", "the furrier"][i], "how": moods[i]})
	if shops.is_empty():
		fail("Nobody is open here")
		return
	for s: Dictionary in shops:
		s.done = false
		s.paid = 0
	go("round")


func _left() -> Array:
	return shops.filter(func(s: Dictionary) -> bool: return not s.done)


func work(dt: float) -> void:
	var me := p()
	rivals = rivals.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.state != Npc.S.DOWN)
	if not rivals.is_empty():
		goal("Another crew wants this block", rivals[0].global_position)
		for n: Npc in rivals:
			if n.dist_to_player() < 20.0 and me.car == null and n.state in [Npc.S.WALK, Npc.S.WAIT] and not n.ghost:
				n._start_fight()
				n.timer = 1e9
		spread(rivals)
		return
	if Joint.extra() > 0:
		_others()
	if stage == "talk":
		_talk_to(me, dt)
		return
	var left := _left()
	if left.is_empty():
		_settle()
		return
	if not came and left.size() == 2 and (o.has("rivals") or (not story and randf() < 0.45 + heat() * 0.3)):
		came = true
		var n: int = o.get("rivals", 2)
		var s: Dictionary = left[0]
		for i in n:
			var q := man(Crowd.THUGS[i % 2], "thug", (s.at as Vector3) + (s.out as Vector3) * 1.8 + (s.out as Vector3).cross(Vector3.UP) * (i * 1.8 - 1.5))
			q.hp = 58.0
			rivals.append(q)
		m._say([o.get("rival_line", ["RIVAL", "This side of the street changed hands. Nobody told you?"])])
		return
	came = came or left.size() < 2
	var near: Dictionary = left[0]
	for s: Dictionary in left:
		if flat(s.at, me.where()) < flat(near.at, me.where()):
			near = s
	goal("%s (%d of %d)" % [o.get("text", "Collect from the shops"), shops.size() - left.size(), shops.size()], near.at)
	var door: Vector3 = (near.at as Vector3) + (near.out as Vector3) * 1.0
	if me.car == null and me.haul.thing == null and me.haul.who == null and flat(me.global_position, door) < 2.4 and ask("Knock at %s" % str(near.name).capitalize()):
		here = shops.find(near)
		Sfx.at("block_1", near.at, -4.0, 0.7)
		keeper = man(near.get("look", KEEPERS[here % KEEPERS.size()]), "mate", door, atan2(-(near.out as Vector3).x, -(near.out as Vector3).z))
		var lines: Array = near.lines if near.has("lines") else SAY[near.how][0]
		Game.shout(keeper, lines[randi() % lines.size()], 3.4, near.get("who", "SHOPKEEPER"))
		go("talk")
		if near.how == "brave" and randf() < 0.6 and not near.has("lines"):
			alert(1)


func _pay(s: Dictionary, share: float) -> void:
	s.done = true
	s.paid = roundi(32.0 * share * (1.0 - heat() * 0.5))
	took += s.paid
	if s.paid > 0:
		Sfx.ui("ui", -8.0, 1.3)
		if not story:
			Game.notice.emit("$%d" % s.paid)
	if s.has("after"):
		m._say(s.after)
	if is_instance_valid(keeper):
		keeper.keep = false
		keeper.role = "ped"
		keeper.state = Npc.S.WALK
	keeper = null
	go("round")


func _talk_to(me: Player, dt: float) -> void:
	var s: Dictionary = shops[here]
	if not is_instance_valid(keeper) or keeper.state == Npc.S.DOWN:
		push += 3
		_pay(s, 0.0 if story else 0.5)
		if push >= 5 and not story:
			alert(2)
		return
	if keeper.state in [Npc.S.FLEE, Npc.S.WALK, Npc.S.REPORT]: # it's his shop: he stays in the door whatever goes on in the street
		keeper.state = Npc.S.WAIT
		keeper.timer = 1e9
		keeper.velocity = Vector3.ZERO
	face(keeper, me.global_position)
	goal("Deal with %s" % str(s.name).capitalize(), keeper.global_position)
	if flat(me.global_position, keeper.global_position) > 14.0 and t > 3.0:
		keeper.keep = false
		go("round")
		return
	if t < 1.2 or me.car or flat(me.global_position, keeper.global_position) > 3.4:
		return
	var window: Vector3 = (s.at as Vector3) + (s.out as Vector3).cross(Vector3.UP) * 2.0
	match s.how:
		"pays":
			if ask("Take the envelope"):
				_pay(s, 1.0)
		"short", "begs":
			me.prompt = "%s. %s: let it go" % ["Take what there is" if s.how == "short" else "Lean on him", Controls.label("interact")]
			me.prompt_action = "shove"
			prompted = true
			if Input.is_action_just_pressed("shove"):
				if s.how == "begs":
					push += 1
				Game.shout(keeper, "Fine. There. That's the lot.", 2.2, "SHOPKEEPER")
				_pay(s, 0.6)
			elif Input.is_action_just_pressed("interact"):
				Game.shout(keeper, "You're all right. Whatever they say.", 2.2, "SHOPKEEPER")
				push -= 1
				_pay(s, 0.0)
		"nick": # the one he pays for himself
			if ask(s.get("ask", "Pay for them")):
				_pay(s, 1.0)
		_:
			if not s.has("talked"):
				if keep_at("Hold to talk sense into him. Or break something", 1.6, dt):
					s.talked = true
					push += 1
					if Save.known > 0.35 and not story:
						Game.shout(keeper, "You're the tow truck. Okay. Okay. Take it.", 2.6, "SHOPKEEPER")
						_pay(s, 1.0)
					else:
						Game.shout(keeper, "Is that all you've got?", 2.0, "SHOPKEEPER")
			elif keep_at("Hold to put a brick through the window", 0.8, dt):
				_break(window, s.out)
				push += 1
				Game.crime(0.45, window)
				Game.shout(keeper, "All right! All right! Here!", 2.2, "SHOPKEEPER")
				if push > 4 and not story:
					alert(1)
				_pay(s, 1.0)


## Each of the others takes a shop of his own. It goes the same way, with fewer words.
func _others() -> void:
	for i in shops.size():
		var s: Dictionary = shops[i]
		if s.done or (stage == "talk" and i == here):
			continue
		var door: Vector3 = (s.at as Vector3) + (s.out as Vector3) * 1.0
		if not theirs.has(i):
			if lend("knock%d" % i, "Knock at %s" % str(s.name).capitalize(), door, 2.4):
				Sfx.at("block_1", s.at, -4.0, 0.7)
				theirs[i] = man(KEEPERS[i % KEEPERS.size()], "mate", door, atan2(-(s.out as Vector3).x, -(s.out as Vector3).z))
				Game.shout(theirs[i], SAY[s.how][0].pick_random(), 3.4, "SHOPKEEPER")
			continue
		var hard: bool = s.how in ["refuses", "brave"]
		if lend("deal%d" % i, "Hold to put a brick through the window" if hard else "Take the envelope" if s.how == "pays" else "Take what there is", door, 3.2, 2.2 if hard else 0.0):
			if hard:
				_break((s.at as Vector3) + (s.out as Vector3).cross(Vector3.UP) * 2.0, s.out)
				push += 1
			elif s.how == "begs":
				push += 1
			var was := stage
			var mine: Variant = keeper if is_instance_valid(keeper) else null
			var no := here
			keeper = theirs[i]
			theirs.erase(i)
			_pay(s, 0.6 if s.how in ["short", "begs"] else 1.0)
			keeper = mine
			here = no
			if was == "talk":
				stage = "talk"


func shown() -> Dictionary:
	return {"broke": broke} if not broke.is_empty() else {}


func mirror(d: Dictionary, _dt: float) -> void:
	while broke.size() < d.broke.size():
		_break(d.broke[broke.size()][0], d.broke[broke.size()][1])


## A pane with a hole in it, on this one shop only.
func _break(at: Vector3, out: Vector3) -> void:
	broke.append([at, out])
	Sfx.at(Sfx.rand("glass", 2), at, 0.0, 0.9, 10.0)
	var n := Node3D.new()
	var k := Kit.new()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.01, 0.01, 0.012)
	dark.roughness = 0.25
	k.box(dark, Vector3(-0.85, 0.75, 0.0), Vector3(1.7, 1.5, 0.05))
	var r := RandomNumberGenerator.new()
	r.randomize()
	var glass := Props.steel(Color(0.55, 0.62, 0.64))
	for i in 16: # what is left in the frame, and what fell out of it
		var a := i * TAU / 16.0
		var tip := Vector3(cos(a) * r.randf_range(0.25, 0.55), 1.5 + sin(a) * r.randf_range(0.2, 0.5), 0.056)
		var edge := Vector3(clampf(cos(a) * 1.3, -0.85, 0.85), 1.5 + clampf(sin(a) * 1.2, -0.75, 0.75), 0.056)
		var wide := Vector3(-sin(a), cos(a), 0) * r.randf_range(0.08, 0.2)
		k.quad(glass, edge - wide, edge + wide, tip, tip)
		k.rbox(glass, Vector3(r.randf_range(-1.0, 1.0), 0.0, r.randf_range(0.1, 1.0)), Vector3(r.randf_range(0.03, 0.10), 0.006, r.randf_range(0.03, 0.10)), 0.002)
	for q: Array in [[Vector3(-0.9, 0.70, 0.02), Vector3(1.8, 0.06, 0.06)], [Vector3(-0.9, 2.24, 0.02), Vector3(1.8, 0.06, 0.06)], [Vector3(-0.9, 0.70, 0.02), Vector3(0.06, 1.6, 0.06)], [Vector3(0.84, 0.70, 0.02), Vector3(0.06, 1.6, 0.06)]]:
		k.box(Props.steel(Color(0.2, 0.2, 0.2)), q[0], q[1])
	k.commit(n, "window", false, 120.0)
	Game.world.add_child(n)
	n.global_transform = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), at)
	Crimes.leave_mark(n)


func _settle() -> void:
	if story:
		win(0, "")
		return
	var key := "%d,%d" % [o.cell.x, o.cell.y]
	if push >= 6:
		Save.blocks.erase(key)
		win(took, "They paid, and they've had enough of you. You lost the block.")
		return
	Save.blocks[key] = {"rate": roundi(took * 0.25), "missed": 0}
	Save.keep()
	win(took, "The block is yours.")
