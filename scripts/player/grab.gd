class_name Grab extends Node
## Taking somebody from behind: hold E, hang on while they struggle, keep holding to tie them. Also tying whoever is out cold already.
## Letting go of E once they are held keeps them there: a hostage, walked along in front. Whoever is armed or in uniform on that side holds back.
## Somebody tied is cargo like anybody out cold: Haul carries, throws and stows them. Only what they do when they wake is different (Sleepers).
const REACH := 1.25
const TIE := 3.0                          # seconds with the rope, which never runs out
var p: Player
var who: Npc                              # in the player's arms now
var part := 0.0                           # of this stage, 0 to 1
var stage := ""                           # hold, keep (a hostage), tie, and knot for somebody who lies there already
var need := 1.0
var age := 0.0
var shouted := false
var truce := 0.0                          # after a hostage walks free, nobody shoots or grabs for a moment
var tug := 0.0                            # they try to pull loose: this long is left to hold on
var calm := 0.0                           # until they try again
var watch := 0.0
var faced := 0                            # seconds an officer has been standing there
var behind := 0.0                         # how long somebody has been run up to


func _init(player: Player) -> void:
	p = player


## Only in Free Roam, and on the one night the rooms are lent: the other nights stay as they were.
static func allowed() -> bool:
	return Game.world.mission != null and (Game.world.mission.roaming() or Hideout.lent)


func _process(dt: float) -> void:
	truce = maxf(0.0, truce - dt)


## Would somebody standing there hit the hostage first? It covers the front, not the back.
func shields(from: Vector3) -> bool:
	if truce > 0.0:
		return true
	if stage not in ["keep", "tie"] or not is_instance_valid(who):
		return false
	var to := from - p.global_position
	to.y = 0.0
	return to.normalized().dot(p.forward()) > 0.1


## True when it has the player's attention. busy: E is meant for a door this time.
func run(dt: float, busy := false) -> bool:
	if stage == "keep":
		return _keep(dt, busy)
	if stage == "hold" or stage == "tie":
		return _wrestle(dt)
	if stage == "knot":
		return _knot(dt)
	part = 0.0
	if not allowed() or not p.can_act() or p.action != "" or p.blocking or p.haul.who or p.haul.thing:
		return false
	var n := _from_behind()
	if n == null:
		behind = 0.0
		return false
	if Vector3(p.velocity.x, 0, p.velocity.z).length() > 4.7: # running feet
		behind += dt
		if behind > 0.45 and randf() < dt * 2.0:
			n.say("heard")
			n.panic(0.0)
		return false
	if n.global_position.distance_to(p.global_position) > REACH:
		return false
	p.prompt = "Hold to grab them"
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		seize(n)
	return true


## Somebody in front of the player who looks the other way.
func _from_behind() -> Npc:
	var n := Game.world.crowd.nearest_in_front(p.global_position, p.forward(), 2.2, 0.82)
	if n == null or n.role not in ["ped", "owner"] or (n.keep and not n.has_meta("regular")) or n.state not in [Npc.S.WALK, Npc.S.WAIT, Npc.S.REPORT] or n.pinned or not n.visible or absf(n.global_position.y - p.global_position.y) > 0.8:
		return null
	var way := Vector3(-sin(n.rotation.y), 0, -cos(n.rotation.y))
	var to := n.global_position - p.global_position
	to.y = 0.0
	return n if to.normalized().dot(way) > 0.35 else null


func seize(n: Npc) -> void:
	who = n
	stage = "hold"
	part = 0.0
	age = 0.0
	shouted = false
	need = 0.75 + n.courage * 0.85 + (0.4 if p.stamina < 0.3 else 0.0)
	n.state = Npc.S.DRIVE # nobody asks anything of them, and they ask nothing
	n.car = null
	n.velocity = Vector3.ZERO
	n.collision_layer = 0
	n.collision_mask = 0
	if n.human.umbrella:
		n.human.umbrella.visible = false
	if n.moves == null:
		n.moves = Brawler.new(n.human)
	Sfx.at(Sfx.rand("block", 3), n.eye(), -10.0, 0.7)
	Sfx.voice("gasp", n.voice, n.eye(), -7.0)
	Game.crime(0.4, p.global_position)


func _wrestle(dt: float) -> bool:
	if not _still():
		return false
	age += dt
	var held := p.can_act() and Input.is_action_pressed("interact") and p.knock.length() < 1.5
	var f := p.forward()
	who.global_position = who.global_position.lerp(p.global_position + f * 0.46, 1.0 - exp(-dt * 18.0))
	who.facing = lerp_angle(who.facing, atan2(-f.x, -f.z), 1.0 - exp(-dt * 12.0))
	who.rotation.y = who.facing
	who.human.play("idle", 1.6)
	if randf() < dt * (9.0 if stage == "hold" else 2.5):
		who.moves.hit(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(), 0.35, ["hook", "body", "cross"].pick_random())
	who.moves.update(dt, false)
	for s: String in ["L", "R"]: # they pull at the arm round their neck
		var o := 1.0 if s == "R" else -1.0
		who.human.arm(s, Vector3(o * 0.10, 1.42 + sin(age * 17.0 + o) * 0.03, -0.20), 1.0, {"fist": 0.7, "dir": Vector3(-o * 0.4, 0.8, 0.3), "palm": Vector3(0, 0, 1), "pole": Vector3(o, -0.6, -0.2)})
	if not held:
		if stage == "tie" and p.can_act() and p.knock.length() < 1.5: # they stay where they are
			stage = "keep"
			part = 0.0
			if calm <= 0.0:
				calm = randf_range(8.0, 15.0) * (1.4 - who.courage * 0.7)
				who.spoke = 0.0
				who.say("hostage")
		else:
			_loose()
		return true
	p.stamina = maxf(0.0, p.stamina - dt * 0.10)
	p.prompt_action = "interact"
	if stage == "hold":
		part = minf(1.0, part + dt / need)
		p.prompt = "Hold on"
		if not shouted and age > minf(1.3, need * 0.8):
			shouted = true
			who.spoke = 0.0
			who.say("grab")
			Game.crime(0.6, p.global_position)
			Game.world.crowd.startle(p.global_position, 16.0)
			if Game.world.crowd.npcs.any(func(q: Npc) -> bool: return is_instance_valid(q) and q != who and q.role == "ped" and q.state != Npc.S.DOWN and q.dist_to_player() < 22.0):
				Closet.seen(0.15)
		if part >= 1.0:
			stage = "tie"
			part = 0.0
			age = 0.0
		return true
	var before := part
	part += dt / (TIE * (0.6 if Goods.has("ties") else 1.0))
	p.prompt = "Tying them up"
	if int(before * 7.0) != int(part * 7.0):
		Sfx.at("lock", who.eye() + Vector3.DOWN * 0.6, -13.0, randf_range(0.6, 0.8), 3.0)
	if Input.is_action_just_pressed("punch"):
		_knock_out()
		return true
	if part >= 1.0:
		var n := who
		_drop_hold()
		tie(n)
	return true


## The hostage: E held ties them, F lets them walk, a punch puts them out. Now and then they try to pull loose.
func _keep(dt: float, busy: bool) -> bool:
	if not _still():
		return false
	if not p.can_act():
		return true
	if p.knock.length() >= 1.5:
		_loose()
		return true
	age += dt
	var f := p.forward()
	var side := Vector3(f.z, 0, -f.x) # a little to the left, so there is something to see past them
	who.global_position = who.global_position.lerp(p.global_position + f * 0.44 + side * 0.17, 1.0 - exp(-dt * 18.0))
	who.facing = lerp_angle(who.facing, atan2(-f.x, -f.z), 1.0 - exp(-dt * 12.0))
	who.rotation.y = who.facing
	var pace := Vector3(p.velocity.x, 0, p.velocity.z).length()
	who.human.play("walk" if pace > 0.3 else "idle", 1.0)
	who.moves.update(dt, false)
	var jerk := sin(age * 21.0) * 0.05 if tug > 0.0 else sin(age * 3.0) * 0.008
	who.human.arm("L", Vector3(-0.08, 1.40 + jerk, -0.21), 1.0, {"fist": 0.7, "dir": Vector3(0.4, 0.8, 0.3), "palm": Vector3(0, 0, 1), "pole": Vector3(-1, -0.6, -0.2)})
	who.human.arm("R", Vector3(0.34, 1.52 + jerk, -0.16), 1.0, {"fist": 0.05, "dir": Vector3(0.1, 1.0, -0.1), "palm": Vector3(0, 0, -1), "pole": Vector3(1, -0.8, 0.1)})
	_seen(dt)
	if tug > 0.0:
		tug -= dt
		p.stamina = maxf(0.0, p.stamina - dt * 0.12)
		p.prompt = "They're pulling loose. Hold on"
		p.prompt_action = "interact"
		if randf() < dt * 8.0:
			who.moves.hit(Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(), 0.4, ["hook", "body"].pick_random())
		if Input.is_action_just_pressed("interact"):
			tug = 0.0
			calm = randf_range(8.0, 15.0) * (1.4 - who.courage * 0.7)
			Sfx.at(Sfx.rand("block", 3), who.eye(), -10.0, 0.7)
			p.cam.shake(0.15)
		elif tug <= 0.0:
			_loose()
		return true
	calm -= dt
	if calm <= 0.0:
		tug = 1.6
		who.spoke = 0.0
		who.say("grab")
		Sfx.voice("effort", who.voice, who.eye(), -8.0)
		return true
	if Input.is_action_just_pressed("shove"):
		_walk_free()
		return true
	if Input.is_action_just_pressed("punch"):
		_knock_out()
		return true
	if busy:
		return true
	p.prompt = "Hold to tie them.  %s: let go" % Controls.label("shove")
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		stage = "tie"
		part = 0.0
	return true


## Officers who see it come for you, and everybody else gets out of the way.
func _seen(dt: float) -> void:
	watch -= dt
	if watch > 0.0:
		return
	watch = 1.0
	if Game.quiet or Garage.inside(p.global_position) or Standoff.truce():
		return
	if Game.wanted > 0 and not is_instance_valid(Standoff.me): # they stop, and one of them starts talking
		var close := Game.world.police.officers().any(func(q: Npc) -> bool: return q.state != Npc.S.DRIVE and q.dist_to_player() < 22.0)
		faced = faced + 1 if close else 0
		if faced > 2:
			faced = 0
			Standoff.begin(Vector3.INF, Vector3.BACK)
	Game.world.crowd.startle(p.global_position, 11.0)
	if Game.wanted < 2:
		for n in Game.world.police.officers():
			var at := n.car.global_position if n.state == Npc.S.DRIVE and is_instance_valid(n.car) else n.global_position
			if Game.world.police._sees(at, 24.0):
				Game.world.mission._alert(2)
				return


## False when there is nobody to hold any more, or no way to: then they are free.
func _still() -> bool:
	if not is_instance_valid(who):
		who = null
		stage = ""
		return false
	if p.state != Player.State.FOOT:
		_loose()
		return false
	return true


## Let go on purpose. Whoever was aiming looks at them first, which is a head start.
func _walk_free() -> void:
	var n := who
	_drop_hold()
	_on_feet(n)
	n.spoke = 0.0
	Game.shout(n, Folks.ALL.loose.pick_random(), 2.2)
	n.panic(0.0)
	if Game.wanted > 0 and Game.world.police.officers().any(func(q: Npc) -> bool: return q.global_position.distance_to(p.global_position) < 25.0):
		truce = 5.0
		Game.notice.emit("They're busy with the hostage. Run")


func _knock_out() -> void:
	p.click_used = true
	var n := who
	_drop_hold()
	n.state = Npc.S.WAIT
	n.take_hit(200.0, p.global_position, false, true, false, "elbow")


func _on_feet(n: Npc) -> void:
	n.state = Npc.S.WAIT
	n.timer = 0.2
	n.collision_layer = 4
	n.collision_mask = 1 | 2 | 4 | 8


func _drop_hold() -> void:
	who.human.free_arm("L")
	who.human.free_arm("R")
	who.moves.rest()
	who = null
	stage = ""
	part = 0.0
	tug = 0.0
	calm = 0.0


## They tore free, and say so.
func _loose() -> void:
	var n := who
	_drop_hold()
	_on_feet(n)
	n.knock = p.forward() * 3.0
	n.stun = 0.35
	n.spoke = 0.0
	n.say("grab")
	if n.courage > 0.7:
		n._start_fight()
	else:
		n.panic(0.8)


## The rope is on. From here on they are carried like anybody out cold.
func tie(n: Npc) -> void:
	n.tied = true
	n.mine = true
	n.human.bind(true)
	if n.state != Npc.S.DOWN:
		n.go_limp(randf_range(5.0, 12.0))
	var g := Folks.file(n)
	if g not in Hideout.data().out and int(g.room) < 0:
		Hideout.data().out.append(g)
	Sfx.at("chain", n.lying_at(), -15.0, 1.3, 3.0)
	Game.crime(0.3, p.global_position)
	Game.stats.taken = int(Game.stats.get("taken", 0)) + 1
	Newspaper.snap("taken")
	Save.keep()


## Somebody who lies there: E carries them, holding it ties them first.
func start_knot(n: Npc) -> void:
	who = n
	stage = "knot"
	part = 0.0
	age = 0.0


func _knot(dt: float) -> bool:
	if not is_instance_valid(who) or who.state != Npc.S.DOWN or who.held and who.lies_in == null or p.state != Player.State.FOOT:
		stage = ""
		who = null
		return false
	age += dt
	p.prompt_action = "interact"
	p.prompt = "Tying them up" if age > 0.3 else "Pick up. Hold to tie"
	if not p.can_act() or not Input.is_action_pressed("interact"):
		var n := who
		var quick := age < 0.3
		stage = ""
		who = null
		part = 0.0
		if quick and p.can_act():
			p.haul.pick(n)
		return true
	if age > 0.3:
		part += dt / (TIE * (0.6 if Goods.has("ties") else 1.0))
		p.velocity = Vector3.ZERO
	if part >= 1.0:
		var n := who
		stage = ""
		who = null
		part = 0.0
		tie(n)
	return true


## The rope comes off, and they go.
static func let_go(n: Npc) -> void:
	n.tied = false
	n.human.bind(false)
	n.spoke = 0.0
	Game.shout(n, Folks.ALL.loose.pick_random(), 2.2)
	if n.has_meta("file"):
		Guests.let_go(n.get_meta("file"), n.lying_at())
	else:
		Game.notice.emit("You let them go")
	n.awake = false
	n.lies_in = null
	n.rise(Game.world.sleepers._floor(n.lying_at()), "flee")
