class_name Mates extends Node
## What four Nicks do to and for each other: going down and being helped up, carried and driven home, watching the others until then,
## blows that push but don't hurt unless the host says so, and what somebody in the passenger's seat can do.
const WAIT := 34.0               # until he wakes up at the garage
const HELP := 2.2                # how long the key is held
static var me: Mates
var net: Net
var down := false                # this one lies there
var jailed := false
var left := 0.0
var by := {}                     # who is carried -> who carries him
var watch := 0                   # whose back the camera is behind: 0 is where he lies
var help := 0.0
var swing := 0.0
var laid := false
var cd := 0.0


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 92
	net.told.connect(_told)
	net.left.connect(func(who: int) -> void:
		by.erase(who)
		for k: int in by.keys():
			if by[k] == who:
				by.erase(k))
	Game.mode_changed.connect(_mode)


func _mode(m: int) -> void:
	if m not in [Game.Mode.DEAD, Game.Mode.BUSTED] or down:
		return
	down = true
	jailed = m == Game.Mode.BUSTED
	left = 5.0 if jailed else WAIT if net.nicks.size() > 0 else 9.0
	watch = 0
	swing = 0.0
	laid = false
	Lobby.me.say("", "%s was arrested" % net.card.name if jailed else "%s is down. Hold %s beside them to help" % [net.card.name, Controls.label("interact")])


## For the line at the top of his screen.
func words() -> String:
	if not down:
		return ""
	if jailed:
		return "Arrested. You'll be back at the garage in a moment"
	var who := Lobby.me.name_of(by[net.id]) if by.has(net.id) else ""
	if who != "":
		return "%s has you over the shoulder" % who
	if Game.world.player.car:
		return "On the way. You're back on your feet at the garage"
	var t := "You're down. Up again at the garage in %d s, unless somebody helps you" % ceili(left)
	return t + (". Click to watch somebody else" if net.nicks.size() > 0 else "")


func _process(_dt: float) -> void:
	if Game.world and carrying():
		Game.world.player.haul._place_anchor()


func _physics_process(dt: float) -> void:
	if Game.world == null or Game.world.player == null:
		return
	cd = maxf(0.0, cd - dt)
	var p := Game.world.player
	if not down:
		return
	var with: Nick = net.nicks.get(by.get(net.id, 0))
	if with:
		p.global_position = with.where()
		p.reset_physics_interpolation()
	elif p.car:
		p.global_position = p.car.global_position
	if not with and (p.car == null or jailed):
		left -= dt
	if not jailed and (with or p.car) and (Garage.holds(p.where()) or Garage.in_yard(p.where(), 1.0)) and (p.car == null or p.car.linear_velocity.length() < 1.5):
		wake(60.0)
		Game.notice.emit("Home. You're on your feet again")
	elif left <= 0.0:
		_home()


## Nobody came, or the police did: at the garage, and it costs what it always costs.
func _home() -> void:
	var lost := roundi(Save.cash * (0.25 if jailed else 0.1))
	Save.earn(-lost, "Arrested" if jailed else "A doctor")
	var was := jailed
	_up()
	Lobby.me.back_home()
	Game.notice.emit(("They let you go for $%s" if was else "You wake up at the garage. It cost $%s") % Style.money(lost) if lost > 0 else "You wake up at the garage")


## Up again where he is.
func wake(hp: float) -> void:
	var p := Game.world.player
	var at := p.where()
	_up()
	if p.car:
		p._exit_car()
	else:
		p.place(at + Vector3(0.5, 0.1, 0.0), p.cam.yaw)
		p.state = Player.State.FOOT
	p.hp = hp
	p.arrest = 0.0
	p.since_hurt = 0.0
	Game.set_mode(Game.Mode.PLAY)


func _up() -> void:
	down = false
	jailed = false
	by.erase(net.id)
	var b := Game.world.player.body
	b.pose.frame = null
	b.pose.in_frame = {}
	b.on_feet()
	laid = false
	net.tell(0, "up", [])


## The picture while he lies there. True when it is taken care of.
func look(cam: PlayerCamera, dt: float) -> bool:
	if not down:
		return false
	swing += dt * 0.12
	if Input.is_action_just_pressed("punch") and not jailed:
		var all: Array = net.nicks.keys()
		all.sort()
		watch = ([0] + all)[(([0] + all).find(watch) + 1) % (all.size() + 1)]
	var n: Nick = net.nicks.get(watch)
	if n == null and watch != 0:
		watch = 0
	var p := Game.world.player
	var at := n.where() if n else p.where()
	var turn := swing
	var back := 3.6
	if n:
		turn = n.yaw
		if is_instance_valid(n.car):
			turn = n.car.global_rotation.y
			back = float(n.car.d.length) * 0.5 + 4.2
	elif p.car:
		turn = p.car.global_rotation.y
		back = float(p.car.d.length) * 0.5 + 4.2
	var sits: Vehicle = n.car if n and is_instance_valid(n.car) else p.car if n == null else null
	var from := at + Vector3.UP * (float(sits.d.height) + 0.4 if sits else 1.3)
	var to := from + Vector3(sin(turn), 0.42, cos(turn)) * back
	to = cam._clear(from, to)
	if from.distance_to(to) < 0.4:
		return true
	var goal := Transform3D(Basis.IDENTITY, to).looking_at(from + Vector3.DOWN * (0.1 if n else 0.8))
	cam.global_transform = goal if cam.global_position.distance_to(to) > 25.0 else cam.global_transform.orthonormalized().interpolate_with(goal, 1.0 - exp(-dt * 6.0))
	return true


static func _flat(h: Human) -> Dictionary:
	return Limp.build(h.sk, Limp.sided(h.sk, Limp.flat(Vector3(0, 0.12, 0), 0, false)))


## His own body, lying where he lies. True when it does.
func lies(p: Player) -> bool:
	if not down or jailed or p.car:
		return false
	var a := p.haul.anchor
	var on: Node3D = a
	var with: Nick = net.nicks.get(by.get(net.id, 0))
	p.body.pose.hide_head = false
	if with:
		on = with.anchor
		p.body.lie(on, Limp.build(p.body.sk, Limp.sided(p.body.sk, Limp.shoulder(Vector3(0.24, 1.50, 0.0), 0.0, 0.0))))
	else:
		a.global_transform = Transform3D(Basis(Vector3.UP, p.body_yaw), p.global_position)
		p.body.lie(a, _flat(p.body))
	return true


## The same for one of the others.
func show(n: Nick) -> bool:
	if not n.down or is_instance_valid(n.car):
		if n.laid:
			n.laid = false
			n.body.pose.frame = null
			n.body.pose.in_frame = {}
			n.body.on_feet()
		return false
	n.laid = true
	var who: int = by.get(n.id, 0)
	var on: Node3D = n.anchor
	if who == net.id:
		on = Game.world.player.haul.anchor
	elif net.nicks.has(who):
		on = net.nicks[who].anchor
	n.body.lie(on, _flat(n.body) if on == n.anchor else Limp.build(n.body.sk, Limp.sided(n.body.sk, Limp.shoulder(Vector3(0.24, 1.50, 0.0), 0.0, 0.0))))
	return true


# ---------------------------------------------------------------- helping

func carrying() -> Nick:
	for k: int in by:
		if by[k] == net.id:
			return net.nicks.get(k)
	return null


## Called while on foot, before the cars. True when it has the player's attention.
func run(p: Player, dt: float) -> bool:
	if not p.can_act() or p.haul.who or p.haul.thing or p.grab.stage != "":
		help = 0.0
		return false
	var on := carrying()
	if on:
		var c := _car_near(p)
		p.haul._place_anchor()
		p.draw_bar(false)
		p.prompt = "Put %s in the car" % on.label.text if c else "Put %s down" % on.label.text
		if Input.is_action_just_pressed("interact"):
			if c:
				net.tell(on.id, "seat", [net.share.ref_of(c), net.share.free_seat(c)])
			_carry(on.id, false)
			if not c:
				net.tell(on.id, "lie", [p.global_position + p.forward() * 0.9])
		return true
	var best: Nick = null
	var near := 2.0
	for n: Nick in net.nicks.values():
		if not n.down or n.jailed or by.has(n.id) or not Haul.same_floor(n.where(), p.global_position):
			continue
		var to := n.where() - p.global_position
		var gap := Vector2(to.x, to.z).length() - (1.2 if n.car else 0.0)
		if gap < near:
			near = gap
			best = n
	if best == null:
		help = 0.0
		return false
	p.prompt = "Hold to help %s up" % best.label.text + ("" if best.car else ". %s to carry them" % Controls.label("shove"))
	p.prompt_action = "interact"
	if Input.is_action_pressed("interact"):
		help += dt
		p.progress = help / HELP
		p.velocity = Vector3.ZERO
		if help >= HELP:
			help = 0.0
			p.progress = 0.0
			net.tell(best.id, "help", [])
	else:
		help = 0.0
		p.progress = 0.0
		if Input.is_action_just_pressed("shove") and best.car == null:
			_carry(best.id, true)
			Sfx.at(Sfx.rand("step", 6), p.global_position, -6.0, 0.7, 4.0)
	return true


func _carry(who: int, on: bool) -> void:
	if on:
		by[who] = net.id
	else:
		by.erase(who)
	net.tell(0, "carry", [who, on])


func _car_near(p: Player) -> Vehicle:
	for v: Variant in Game.world.traffic.cars:
		if is_instance_valid(v) and not v is Bike and v.linear_velocity.length() < 1.5 and v.driver == null and v.hp > 0.0 and Haul.same_floor(v.global_position, p.global_position) and minf(v.door_pos(1.0).distance_to(p.global_position), v.door_pos(-1.0).distance_to(p.global_position)) < 1.9 and net.share.free_seat(v) >= 0:
			return v
	return null


# ---------------------------------------------------------------- blows

func in_front(at: Vector3, way: Vector3, reach: float) -> Nick:
	var best: Nick = null
	for n: Nick in net.nicks.values():
		if n.car or n.down:
			continue
		var to := n.where() - at
		if absf(to.y) > 1.2:
			continue
		to.y = 0.0
		if to.length() < reach and to.normalized().dot(way) > 0.62:
			best = n
			reach = to.length()
	return best


## Another player stands where the blow goes. True when it was him that was hit.
func struck(p: Player, reach: float, target: Npc, amount: float) -> bool:
	var n := in_front(p.global_position, p.forward(), reach)
	if n == null or (target and target.global_position.distance_to(p.global_position) < n.where().distance_to(p.global_position)):
		return false
	net.tell(n.id, "hit nick", [amount if Lobby.me.hurting else 0.0, p.global_position, p.action == "shove"])
	Sfx.at(Sfx.rand("punch", 10), n.where() + Vector3.UP * 1.2, -7.0 if amount <= 0.0 or not Lobby.me.hurting else 0.0, 1.0, 4.0)
	p.cam.shake(0.15)
	return true


## The same for a shot: how far away the first of them stands in its way, and who.
func shot(from: Vector3, way: Vector3, stop: float, hurt: float) -> bool:
	var best: Nick = null
	for n: Nick in net.nicks.values():
		if n.down:
			continue
		var c := n.where() + Vector3.UP * 1.05
		var along := clampf((c - from).dot(way), 0.0, stop)
		if along > 0.3 and along < stop and (from + way * along - c).length() < 0.34 and n.car == null:
			best = n
			stop = along
	if best == null:
		return false
	if Lobby.me.hurting:
		net.tell(best.id, "hit nick", [hurt, from, false])
	return true


## A car with a friend at the wheel: it moves him out of the way, and that is all, unless the host wants it otherwise.
static func soft(v: Vehicle) -> bool:
	return me != null and v.driver is Nick and not Lobby.me.hurting


# ---------------------------------------------------------------- the passenger

## He looks round, shoots, throws what lies in the bed, and picks the station. Called with him in the car.
func ride(p: Player, dt: float) -> void:
	var v := p.car
	var aim := p.cam.global_basis
	p.cam.eye = Transform3D(aim, v.to_global(seat_at(v, p.rides) + Vector3(0, 0.72, 0)))
	if not p.can_act():
		return
	if v.driver == null and v.hp > 0.0 and not v.hitched:
		p.prompt = "Get out. %s to take the wheel" % Controls.label("shove")
		if Input.is_action_just_pressed("shove"):
			if net.share.want(v, "seat"):
				var w := p.weapon
				p._exit_car()
				p._enter(v)
				p.draw(w)
			return
	if not v is Bike and Input.is_action_just_pressed("radio"):
		tune((p.radio_i + 1) % 4)
	p.click_used = false
	p.had_f = v.driver == null
	p.arms.choose(dt)
	if p.arms.wheel:
		return
	p.arms.run(dt)
	if Arms.gun(p.weapon):
		pass
	elif p.haul.thing == null and p.rides >= 5 and Input.is_action_just_pressed("punch"):
		var all := p.haul._things(v, "bed")
		if not all.is_empty():
			p.haul.take(all.back())
			p.haul.lift = 1.0
			p.haul._throw()


## The gun in a passenger's hands points where he looks.
func hands(p: Player) -> void:
	if not Arms.gun(p.weapon):
		if p.body.pose.ik.has("R"):
			p.body.free_arm("L")
			p.body.free_arm("R")
		return
	var aim := p.cam.global_basis.orthonormalized()
	var inv := p.body.global_transform.basis.orthonormalized().inverse()
	var f := inv * (aim * Vector3.FORWARD)
	var at := p.body.to_local(p.cam.eye.origin + aim * Vector3(0.12, -0.16, -0.52))
	Arms.hold(p.body, p.weapon, at, inv * (aim * Vector3.UP), f, 1.0, true)


## The same station for everybody in the car.
func tune(i: int, tell := true) -> void:
	var p := Game.world.player
	p._tune_radio(i)
	Game.notice.emit(Radio.STATIONS[i].name if i < 3 else "Radio off")
	if tell and p.car:
		net.tell(0, "radio", [net.share.ref_of(p.car), i])


## Where the seats on the bed of a truck are; the others are the car's own.
static func seat_at(v: Vehicle, no: int) -> Vector3:
	if no >= 5 and v.d.has("bed"):
		var b: Array = v.d.bed
		return Vector3((float(b[2]) - 0.32) * (-1.0 if no == 5 else 1.0), float(b[3]) + 0.12, lerpf(float(b[0]), float(b[1]), 0.35))
	var s: Array = v.d.driver
	if no >= 2 and v.d.has("bench"):
		return Vector3([-0.36, 0.36, 0.0][no - 2], float(s[1]) + 0.05, float(v.d.bench[1]))
	return Vector3(absf(float(s[0])), float(s[1]), float(s[2]))


# ---------------------------------------------------------------- what the others say

func _told(from: int, what: String, a: Array) -> void:
	var p := Game.world.player if Game.world else null
	if p == null or net.ledger == null:
		return
	match what:
		"carry":
			if a[1]:
				if by.has(a[0]) and by[a[0]] < from: # two at once
					return
				by[a[0]] = from
			elif by.get(a[0], 0) == from or a[0] == from:
				by.erase(a[0])
		"up":
			by.erase(from)
		"help":
			if down and not jailed:
				wake(40.0)
				Game.notice.emit("%s helped you up" % Lobby.me.name_of(from))
		"lie":
			if down:
				by.erase(net.id)
				p.global_position = a[0]
				p.reset_physics_interpolation()
		"seat":
			by.erase(net.id)
			net.tell(0, "carry", [net.id, false])
			var v := net.share.vehicle(a[0])
			if down and v and a[1] >= 0:
				p.body.pose.frame = null
				p.body.pose.in_frame = {}
				p.body.on_feet()
				p.ride_along(v, a[1])
				p.state = Player.State.DOWN
		"hit nick":
			if down or p.state != Player.State.FOOT or cd > 0.0:
				return
			cd = 0.15
			var way: Vector3 = (p.global_position - (a[1] as Vector3)) * Vector3(1, 0, 1)
			if Lobby.me.hurting and a[0] > 0.0:
				p.take_hit(minf(a[0], 60.0), a[1])
			else:
				p.knock += way.normalized() * (3.4 if a[2] else 1.6)
				p.cam.shake(0.15)
		"radio":
			if p.car and net.share.ref_of(p.car) == a[0]:
				tune(a[1], false)
