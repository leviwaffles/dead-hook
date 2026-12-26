class_name Kennel extends Node
## The dog with several about. One PC runs him: of whoever he is out with, else of somebody who is at home with him. The others see him do it.
## Whoever wants something of him takes him over first. He likes all of them, and one of them more than the rest.
const EVERY := 0.066
static var me: Kennel
var net: Net
var boss := 1                    # whose PC runs him
var with := 0                    # who he is out with; 0 is nobody
var beat := 0.0
var heard := -10.0               # when the last word about him came
var claimed := -10.0
var buf: Array = []
var barked := false
var slow := 0.0
var fav_far := true
var act := ""


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null
	if is_instance_valid(Mutt.me) and not mine(): # alone again: he is at home
		Mutt.me._begin()


func _ready() -> void:
	net.told.connect(_told)
	net.left.connect(_left)
	heard = Net.now() / 1000.0


func mine() -> bool:
	return boss == net.id


func claim() -> void:
	if mine():
		return
	boss = net.id
	with = 0
	claimed = Net.now() / 1000.0
	buf.clear()
	var d := Mutt.me
	d.out = false
	d.car = null
	d.hop = {}
	d.going.clear()
	d.prey = null
	d.last = d.global_position
	if d.mood not in ["eat", "nap"]:
		d.mood = "idle"
	d.t = 0.0
	net.tell(0, "dog mine", [])


func _physics_process(dt: float) -> void:
	var d := Mutt.me
	if d == null or not is_instance_valid(d.body) or Game.world == null or Game.world.player == null:
		return
	var now := Net.now() / 1000.0
	if not mine():
		if with == 0 and d.h.near and now - heard > 2.5 and now - claimed > 2.5: # nobody else is at home with him
			claim()
		return
	with = net.id if d.out else 0
	beat -= dt
	slow -= dt
	if slow <= 0.0:
		slow = 1.0
		_likes(d)
	if beat > 0.0 or not d.visible:
		return
	beat = EVERY
	var car := int(d.car.get_meta("ent", 0)) if is_instance_valid(d.car) else 0
	var b := d.body
	var far := true
	for n: Nick in net.nicks.values():
		if not n.buf.is_empty() and n.where().distance_to(d.global_position) < 120.0:
			far = false
	if far: # nobody to see it: now and then, so that they know who has him
		beat = 1.0
	net.fling(0, "dog", [now, d.global_position, d.facing, b.pose, b.act, b.wag, d.out, car, d.get_meta("at", Vector3.ZERO) if car else Vector3.ZERO, d.mood, b.over, b.look if b.look.is_finite() else Vector3.ZERO])
	if d.mood == "bite" and is_instance_valid(d.prey) and d.prey.ghost and d.prey.has_meta("ent"):
		net.tell(0, "dog bite", [d.prey.get_meta("ent")])


## The dog as somebody else has him, a moment ago.
func show(d: Mutt, dt: float) -> void:
	var now := Net.now() / 1000.0
	var here := now - heard < 3.0 and not buf.is_empty() and d.global_position.distance_to(Game.player_pos()) < 200.0
	d.visible = here or (buf.is_empty() and with == 0 and d.h.near and bool(Mutt.data().home))
	if buf.is_empty():
		return
	var s: Dictionary = buf[-1]
	var b := d.body
	b.collar(int(Mutt.data().collar) if Mutt.data().home else -1)
	b.pose = s.pose
	b.wag = s.wag
	b.over = s.over
	b.look = s.look if s.look != Vector3.ZERO else Vector3.INF
	d.mood = s.mood
	if s.act != act:
		act = s.act
		if act == "bark":
			b.do("bark", 0.36)
			Sfx.at("dog_bark_%d" % (randi() % 3), b.point("head"), -1.0, randf_range(0.94, 1.06), 11.0)
		elif act != "":
			b.do(act, 2.0)
	var v: Vehicle = net.share.vehicle(s.car) if s.car != 0 else null
	if v:
		d.global_transform = v.global_transform * Transform3D(Basis.IDENTITY, s.at)
		d.facing = v.global_rotation.y
		d.last = d.global_position
		b.speed = 0.0
		b.turning = 0.0
	else:
		if d.global_position.distance_to(s.pos) > 6.0:
			d.global_position = s.pos
			d.last = s.pos
			d.reset_physics_interpolation()
		# a little behind, between what was said last
		d.global_position = d.global_position.lerp(s.pos, 1.0 - exp(-dt * 11.0))
		d.facing = lerp_angle(d.facing, s.yaw, 1.0 - exp(-dt * 10.0))
	d.car = null
	d.hop = {}
	d._drive_body(dt)


## Out with somebody else: he may be petted all the same.
func offer(p: Player, d: Mutt) -> bool:
	p.prompt = "Pet %s. He is out with %s" % [Mutt.called(), Lobby.me.name_of(with)]
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		net.tell(boss, "dog pet", [])
		if p.has_method("reach_down"):
			p.call("reach_down")
		Game.notice.emit("He leans over for it, and looks back at %s" % Lobby.me.name_of(with))
		d.wait = 1.0
	return true


# ---------------------------------------------------------------- whom he likes

static func fond(who: String, n: float) -> void:
	if Net.me == null or who == "":
		return
	var d := Mutt.data()
	if not d.has("fond"):
		d.fond = {}
	d.fond[who] = snappedf(minf(9.0, float(d.fond.get(who, 0.0)) + n), 0.01)


static func best() -> String:
	var f: Dictionary = Mutt.data().get("fond", {})
	var out := ""
	for q: String in f:
		if out == "" or float(f[q]) > float(f[out]):
			out = q
	return out if out != "" and float(f[out]) >= 0.1 else ""


## Where the one he likes best is, if he is about. Else INF.
func pal() -> Vector3:
	var b := best()
	if b == "":
		return Vector3.INF
	if Lobby.me.name_of(net.id) == b:
		return Game.player_pos()
	for n: Nick in net.nicks.values():
		if not n.buf.is_empty() and Lobby.me.name_of(n.id) == b:
			return n.where()
	return Vector3.INF


func _likes(d: Mutt) -> void:
	if d.out:
		fond(Lobby.me.name_of(net.id), 0.004)
	var at := pal()
	if not at.is_finite():
		return
	var gap := at.distance_to(d.global_position)
	if gap > 32.0:
		fav_far = true
	elif fav_far and gap < 13.0 and not d.out and d.mood == "idle" and Mutt.home() and not Mutt.sulks() and absf(at.y - d.global_position.y) < 1.5: # home again
		fav_far = false
		d.bark(2)
		d.body.wag = 1.0
		d._walk_to(at + (d.global_position - at).normalized() * 1.5, 4.2, func() -> void: d._settle("sit", 8.0))


# ---------------------------------------------------------------- between the PCs

func _left(who: int) -> void:
	if who == boss:
		boss = 1
		with = 0
		buf.clear()
		heard = Net.now() / 1000.0
		if mine() and Mutt.me:
			Mutt.me.out = false
			Mutt.me._begin()


func _told(from: int, what: String, a: Array) -> void:
	var now := Net.now() / 1000.0
	match what:
		"dog":
			if from != boss:
				if mine(): # two at once: whoever asked for him last has him, and at the same moment the lower number
					return
				boss = from
				buf.clear()
			if not buf.is_empty() and a[0] <= buf[-1].t:
				return
			heard = now
			with = from if a[6] else 0
			buf = [{"t": a[0], "pos": a[1], "yaw": a[2], "pose": a[3], "act": a[4], "wag": a[5], "car": a[7], "at": a[8], "mood": a[9], "over": a[10], "look": a[11]}]
		"dog mine":
			if mine() and now - claimed < 1.0 and net.id < from or mine() and Mutt.me and Mutt.me.out:
				net.tell(0, "dog mine", [])
				return
			boss = from
			with = 0
			buf.clear()
			heard = now
			if Mutt.me:
				Mutt.me.out = false
				Mutt.me.car = null
		"dog pet":
			if mine() and Mutt.me:
				fond(Lobby.me.name_of(from), 0.05)
				Mutt.me.body.wag = 1.0
				if Mutt.me.mood == "idle" and Mutt.me.body.act == "":
					Mutt.me.body.do("lick", 2.2)
		"dog bite":
			var e: Ent = net.share.ents.get(a[0])
			if e and e.owner == net.id and is_instance_valid(e.node) and e.node is Npc:
				e.node.bitten = 0.35
