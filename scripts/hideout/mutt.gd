class_name Mutt extends CharacterBody3D
## The stray from the yard gate, and what becomes of him. Fed on three different nights he moves in: he barks before anybody else has noticed
## anything, holds on to trousers, goes along when asked, and doesn't care for motorcycles. Nothing hurts him; he jumps clear.
const NAMES := ["Bolt", "Diesel", "Clutch", "Rusty", "Gasket", "Lugnut", "Meatball", "Sergeant", "Pickles", "Mayor", "Biscuit", "Fender", "Nobody"]
const GATE := Vector3(14.6, 0.05, -34.2)   # where he sits as a stray, by the yard gate
const BED := Vector3(28.7, 0.03, -1.5)
const BOWL := Vector3(27.7, 0.03, -1.9)
const KENNEL := Vector3(9.1, 0.02, -7.9)
const SHOP := {"bowl": ["A bowl", 15], "bed": ["A bed", 80], "kennel": ["A doghouse for the yard", 160], "collar": ["A collar", 25]}
const FRESH := {"home": false, "fed": 0, "last": -1, "cared": 0, "since": 0, "name": "", "collar": -1, "trust": 0.0, "at": [], "own": [], "scraps": 0, "naps": -9}
const DANNY := {
	"meet": ["I don't like dogs. Just so we said it.", "It's looking at me. Why is it looking at me?", "That's not a dog. That's a wet carpet with opinions.", "My cousin had a dog. Now he has a hand less. No, wait. A hat less."],
	"near": ["Go. Shoo. Go be a dog over there.", "He breathes on my shoes. On purpose.", "I'm not petting him. I'm wiping my hand.", "He smells like a wet phone book.", "Why does he sit on the wrench I need?", "I told him to move. He told me nothing.", "He snores. I don't snore. That was him."],
	"lunch": ["Where's my sandwich? Where is my sandwich?", "It had mustard. He doesn't even like mustard!", "Paper and all. He ate the paper.", "That's the third lunch. I'm getting thin."],
	"nap": ["I wasn't asleep. He was asleep.", "My legs are dead. Don't move him. I mean, I don't care.", "He was cold. I was a blanket. It's nothing."],
	"ride": ["He drools on the seat. My side.", "Tell him the window is for everybody."],
	"good": ["He got the guy. By the pants. Good... whatever.", "Okay. That was useful. Once.", "Don't tell him I said that. He listens."]}
static var me: Mutt
var h: Hideout
var body: DogBody
var ways := Wayfinder.new()
var out := false                           # on the street with the player
var car: Vehicle
var seat := ""
var hop := {}                              # {from, to, t, long, high}: in the air
var trail: Array[Vector3] = []
var going: Array = []                      # points on the way somewhere at home
var fast := 1.4
var then := Callable()                     # what he does when he gets there
var mood := "idle"                         # idle, eat, fetch, bite, chase, seek, dig, growl, sleep, bark, nap
var t := 0.0
var wait := 2.0
var prey: Npc
var toy: Node3D                            # the shoe or the tire
var vel := Vector3.ZERO                    # of the shoe in the air
var goal := Vector3.INF
var seek := {}
var nose: Array = []                       # who and what he has smelled before: {name, node, at}
var bark_t := 0.0
var facing := 0.0
var stuck := 0.0
var ghost := 0.0
var told := {}
var seen := {}
var dig_cd := 90.0
var chase_cd := 0.0
var danny_cd := 25.0
var said := {}
var growled := false
var warned := -1
var shaken := 0.0
var dry := 0.0
var last := Vector3.ZERO
var things: Node3D
var pant_snd: AudioStreamPlayer3D
var growl_snd: AudioStreamPlayer3D


func _init(house: Hideout) -> void:
	h = house
	me = self
	collision_layer = 0
	collision_mask = 1 | 2
	var c := CollisionShape3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.19
	c.shape = s
	c.position.y = 0.36
	add_child(c)


func _ready() -> void:
	top_level = true
	body = DogBody.new()
	add_child(body)
	body.collar(int(data().collar))
	pant_snd = Sfx.loop3d("dog_pant", self, -80.0, 2.0, 14.0)
	growl_snd = Sfx.loop3d("dog_growl", self, -80.0, 4.0, 30.0)
	furnish()
	Game.slept.connect(_night)
	Game.mode_changed.connect(_over)
	_begin()


func _exit_tree() -> void:
	if me == self:
		me = null
	if is_instance_valid(things):
		things.queue_free()
	if is_instance_valid(toy) and not toy is Junk:
		toy.queue_free()


static func data() -> Dictionary:
	var d := Hideout.data()
	if not d.has("dog"):
		d.dog = {}
	d.dog.merge(FRESH.duplicate(true))
	return d.dog


static func home() -> bool:
	return me != null and bool(data().home)


static func called() -> String:
	return str(data().name) if data().name != "" else "The dog"


static func sulks() -> bool:
	return home() and int(Hideout.data().night_no) - int(data().cared) >= 3


static func has(what: String) -> bool:
	return what in data().own


## Something for a dog to eat: a plate from the kitchen, a hot dog to go, or meat out of the pocket.
static func food() -> String:
	if int(data().scraps) > 0:
		return "hot dog"
	for q: String in ["jerky", "sub"]:
		if int(Goods.own().pocket.get(q, 0)) > 0:
			return {"jerky": "beef jerky", "sub": "sandwich"}[q]
	return "plate of food" if int(Hideout.data().food) > 0 else ""


static func _spend() -> void:
	if int(data().scraps) > 0:
		data().scraps = int(data().scraps) - 1
		return
	for q: String in ["jerky", "sub"]:
		var pocket: Dictionary = Goods.own().pocket
		if int(pocket.get(q, 0)) > 0:
			pocket[q] = int(pocket[q]) - 1
			if int(pocket[q]) <= 0:
				pocket.erase(q)
			return
	Hideout.data().food = maxi(0, int(Hideout.data().food) - 1)


# ---------------------------------------------------------------- where he is when the evening begins

## Not every night, until he has been fed once.
func strays() -> bool:
	return Hideout.owned() and not bool(data().home) and (int(data().fed) > 0 or int(Hideout.data().night_no) % 3 != 0)


func _begin() -> void:
	out = false
	car = null
	mood = "idle"
	going.clear()
	body.over = {}
	var d := data()
	if d.home:
		var a: Array = d.at
		var p := Vector3(a[0], a[1], a[2]) if a.size() == 3 else bed()
		if not (Garage.holds(p) or Garage.in_yard(p, 0.0)):
			p = bed()
		put(p, randf() * TAU)
		_settle("rest" if randf() < 0.5 else "lie", 12.0)
	else:
		put(GATE, 0.4)
		_settle("sit", 1e9)


func put(p: Vector3, yaw: float) -> void:
	global_position = p
	facing = yaw
	rotation = Vector3(0, yaw, 0)
	last = p
	velocity = Vector3.ZERO
	reset_physics_interpolation()


func bed() -> Vector3:
	return BED


func _night() -> void:
	if Kennel.me and not Kennel.me.mine():
		return
	if out:
		out = false
	var d := data()
	if d.home:
		var n := int(Hideout.data().night_no)
		if Helper.hired() and n - int(d.since) >= 7 and n - int(d.naps) >= 5:
			d.naps = n
			_begin()
			mood = "nap"
			return
		if Helper.hired() and n % 3 == 0:
			told.lunch = true
	_begin()


func _over(mode: int) -> void:
	if mode in [Game.Mode.BUSTED, Game.Mode.DEAD] and out:
		_begin()


# ---------------------------------------------------------------- every tick

func _physics_process(dt: float) -> void:
	if not Game.playing() or Game.world == null or Game.world.player == null:
		return
	var p := Game.world.player
	if Kennel.me and not Kennel.me.mine():
		Kennel.me.show(self, dt)
		return
	var here := (bool(data().home) or strays()) and (out or h.near)
	visible = here
	if not here:
		pant_snd.volume_db = -80.0
		growl_snd.volume_db = -80.0
		return
	t += dt
	wait -= dt
	chase_cd -= dt
	dig_cd -= dt
	danny_cd -= dt
	ghost = maxf(0.0, ghost - dt)
	_weather(dt)
	_shoe(dt)
	if bark_t > 0.0:
		bark_t -= dt
	if not hop.is_empty():
		_fly(dt)
	elif is_instance_valid(car):
		_ride(p, dt)
	elif not data().home:
		_stray(p, dt)
	else:
		_clear(p)
		if hop.is_empty():
			_live(p, dt)
	_drive_body(dt)


func _drive_body(dt: float) -> void:
	var made := (global_position - last) / maxf(dt, 0.0001)
	last = global_position
	var moved := 0.0
	if is_instance_valid(car) or not hop.is_empty():
		body.speed = 0.0
		body.turning = 0.0
	else:
		var flat := Vector2(made.x, made.z).length()
		var on := flat if flat < 14.0 else 0.0
		moved = on
		body.speed = lerpf(body.speed, on, 1.0 - exp(-dt * 12.0))
		var yaw := wrapf(facing - rotation.y, -PI, PI) / maxf(dt, 0.0001)
		body.turning = lerpf(body.turning, clampf(yaw, -5.0, 5.0), 1.0 - exp(-dt * 8.0))
		var up := clampf(made.y / maxf(flat, 0.5), -0.75, 0.75) if flat > 0.3 else 0.0
		body.slope = lerpf(body.slope, atan(up) if absf(made.y) < 6.0 else 0.0, 1.0 - exp(-dt * 8.0))
		rotation.y = facing
	if body.speed > 0.5 and moved > 0.3 and body.pose in ["sit", "lie", "rest", "back", "beg"]:
		body.pose = "stand"
	body.rate = 9.0 if body.pose in ["stand", "alert", "hold", "growl"] else 4.5
	body.pant = move_toward(body.pant, 1.0 if shaken > 6.0 else 0.0, dt * 0.5)
	shaken = clampf(shaken + (dt if body.speed > 4.0 else -dt * 0.7), 0.0, 14.0)
	pant_snd.volume_db = linear_to_db(maxf(body.pant * 0.35, 0.0001))
	growl_snd.volume_db = move_toward(growl_snd.volume_db, -5.0 if body.pose in ["growl", "hold"] else -80.0, dt * (300.0 if body.pose in ["growl", "hold"] else 160.0))


## Wet outside, and shaken off once he is in.
func _weather(dt: float) -> void:
	var roof := Garage.inside(global_position) or Warehouse.inside(global_position) or (is_instance_valid(car) and seat != "bed")
	if not roof:
		body.wet = move_toward(body.wet, clampf(Weather.wet + 0.15, 0.0, 1.0), dt * 0.03)
		dry = 0.0
	else:
		dry += dt
		if dry - dt < 1.2 and dry >= 1.2 and body.wet > 0.55 and not is_instance_valid(car) and body.act == "":
			shake()
		body.wet = move_toward(body.wet, 0.12, dt * 0.012)
	for i in 2:
		(DogBody.shared[i] as ShaderMaterial).set_shader_parameter("wet", body.wet)
	if body.fur_on:
		var m: ShaderMaterial = DogBody.shared[0].next_pass
		while m:
			m.set_shader_parameter("wet", body.wet)
			m = m.next_pass


func shake() -> void:
	body.do("shake", 1.3)
	Sfx.at("dog_shake", global_position, -8.0, randf_range(0.95, 1.05), 3.0)
	body.wet = maxf(0.2, body.wet - 0.35)


## One bark, or several. Whoever sleeps near it wakes sooner.
func bark(n := 1) -> void:
	for i in n:
		if i > 0:
			await get_tree().create_timer(randf_range(0.38, 0.62), false, true).timeout
			if not is_instance_valid(body):
				return
		body.do("bark", 0.36)
		Sfx.at("dog_bark_%d" % (randi() % 3), body.point("head"), -1.0, randf_range(0.94, 1.06), 11.0)
		for o: Variant in Game.world.crowd.npcs:
			if is_instance_valid(o) and o.state == Npc.S.DOWN and not o.awake and not o.pinned and o.lying_at().distance_to(global_position) < 11.0:
				o.out_for -= 5.0
	bark_t = 1.0


func whine() -> void:
	Sfx.at("dog_whine", body.point("head"), -9.0, randf_range(0.95, 1.1), 4.0)


# ---------------------------------------------------------------- getting about

func turn_to(p: Vector3, dt: float, how := 7.0) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		facing = lerp_angle(facing, atan2(-d.x, -d.z), 1.0 - exp(-dt * how))


func _ground(dt: float) -> void:
	var from := global_position + Vector3.UP * 0.7
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.6, 1, [get_rid()]))
	if hit:
		global_position.y = lerpf(global_position.y, hit.position.y, 1.0 - exp(-dt * 16.0))


## Straight there, the way a door or a stair wants it. True once he is there.
func march(to_: Vector3, speed: float, dt: float) -> bool:
	var to := (to_ - global_position) * Vector3(1, 0, 1)
	_ground(dt)
	Helper.doors(self, to_)
	if to.length() < maxf(speed * dt, 0.06):
		return true
	global_position += to.normalized() * speed * dt
	turn_to(to_, dt, 10.0)
	return false


## Round whatever is in between. Under a fence, if there is no way round.
func go(to: Vector3, speed: float, dt: float, near := 0.4) -> bool:
	var flat := (to - global_position) * Vector3(1, 0, 1)
	if flat.length() < near:
		_ground(dt)
		return true
	if ghost > 0.0 or Garage.inside(global_position) or Warehouse.inside(global_position):
		var by := to
		if ghost <= 0.0 and flat.length() > 2.0 and Helper._part(global_position) != Helper._part(to): # out by the door, not at the wall
			var list := Helper._between(global_position, to)
			while list.size() > 1 and (((list[0] - global_position) * Vector3(1, 0, 1)).length() < 0.5 or global_position.distance_to(list[1]) < (list[0] as Vector3).distance_to(list[1])):
				list.pop_front()
			by = list[0]
		march(by, speed, dt)
		return false
	var via := ways.next(self, to, dt)
	Helper.doors(self, via)
	if ways.state == "none":
		ghost = 0.9
		ways.reset()
	var dir := ((via - global_position) * Vector3(1, 0, 1)).normalized()
	velocity = velocity.lerp(dir * speed, 1.0 - exp(-dt * 8.0))
	var before := global_position
	move_and_slide()
	var made := (global_position - before).length()
	stuck = stuck + dt if made < speed * dt * 0.3 else maxf(0.0, stuck - dt)
	if stuck > 1.2:
		stuck = 0.0
		ghost = 0.8
		ways.reset()
	turn_to(via, dt, 9.0)
	_ground(dt)
	return false


## Through the air: into a car, over a bumper, out of the way.
func jump(to: Vector3, high := 0.45, long := 0.42) -> void:
	hop = {"from": global_position, "to": to, "t": 0.0, "long": long, "high": high}
	velocity = Vector3.ZERO
	ways.reset()


func _fly(dt: float) -> void:
	hop.t += dt
	var k: float = clampf(hop.t / hop.long, 0.0, 1.0)
	var to: Vector3 = hop.to
	if is_instance_valid(car):
		to = car.global_transform * (hop.at as Vector3)
	global_position = (hop.from as Vector3).lerp(to, k) + Vector3.UP * sin(k * PI) * float(hop.high)
	turn_to(to, dt, 12.0)
	rotation.y = facing
	body.over = {"fz": -0.12, "hz": 0.12, "fy": 0.10, "hy": 0.08, "ears": -0.6}
	if k >= 1.0:
		hop = {}
		body.over = {}


## No car gets him. He is up on his feet and gone before it is there.
func _clear(_p: Player) -> void:
	if Engine.get_physics_frames() % 4 != 0:
		return
	for v: Variant in Game.world.traffic.cars:
		if not is_instance_valid(v) or v.global_position.distance_squared_to(global_position) > 90.0 or v.linear_velocity.length() < 2.0:
			continue
		var l: Vector3 = v.to_local(global_position)
		var on: Vector3 = v.global_basis.inverse() * v.linear_velocity
		var far := absf(l.z) - float(v.d.length) * 0.5
		if absf(l.x) < float(v.d.half_width) + 0.35 and far < absf(on.z) * 0.55 + 0.4 and l.z * on.z > 0.0 and absf(l.y) < 1.5:
			var side := 1.0 if l.x >= 0.0 else -1.0
			var to: Vector3 = v.global_transform * Vector3(side * (float(v.d.half_width) + 1.0), 0, l.z)
			jump(Vector3(to.x, global_position.y, to.z), 0.35, 0.30)
			if randf() < 0.4 and bark_t <= 0.0:
				bark()
			return


# ---------------------------------------------------------------- by the gate, before he belongs to anybody

func _stray(p: Player, dt: float) -> void:
	body.collar(-1)
	var gap := global_position.distance_to(p.global_position)
	body.look = p.cam.eye.origin if gap < 9.0 else Vector3.INF
	if mood == "eat":
		body.pose = "eat"
		if body.act == "":
			body.do("chew", 3.0)
		if t > 4.5:
			mood = "idle"
			if int(data().fed) >= 3:
				_moves_in()
			else:
				_settle("sit", 1e9)
		return
	body.pose = "beg" if gap < 3.2 and food() != "" else "sit" if gap < 14.0 else "lie"
	body.wag = move_toward(body.wag, 0.8 if gap < 4.0 and int(data().fed) > 0 else 0.15 if gap < 4.0 else 0.0, dt)
	if gap < 7.0:
		turn_to(p.global_position, dt, 3.0)
	_fidget()
	_ground(dt)


func _feed_stray() -> void:
	var d := data()
	_spend()
	d.fed = int(d.fed) + 1
	d.last = int(Hideout.data().night_no)
	mood = "eat"
	t = 0.0
	Sfx.at("dog_eat", global_position, -8.0, 1.0, 3.0)
	Game.notice.emit(["He eats it in one go, and looks for the plate", "He takes it from your hand this time", "He eats, and then he gets up"][mini(int(d.fed) - 1, 2)])
	Save.keep()


func _moves_in() -> void:
	var d := data()
	var n := int(Hideout.data().night_no)
	d.home = true
	d.since = n
	d.cared = n
	d.trust = 0.3
	Save.keep()
	body.wag = 1.0
	bark(2)
	mood = "idle"
	_walk_to(BED, 2.4, func() -> void: _settle("lie", 20.0))
	name_page(true)


# ---------------------------------------------------------------- his life here

func _settle(pose: String, long: float) -> void:
	mood = "idle"
	body.pose = pose
	wait = long
	going.clear()


func _walk_to(at: Vector3, speed: float, what := Callable()) -> void:
	going = _over_stairs(at)
	fast = speed
	then = what
	stuck = 0.0


## The roof has its own stairs.
func _over_stairs(at: Vector3) -> Array:
	var up := at.y > Warehouse.ROOF - 1.2
	var foot := Warehouse.at(Aloft.FOOT.x, Aloft.FOOT.y, Warehouse.HIGH)
	var steps := Aloft.UP.map(func(q: Vector2) -> Vector3: return Warehouse.at(q.x, q.y, Warehouse.ROOF))
	if global_position.y > Warehouse.ROOF - 1.2:
		if up:
			return Aloft.over(global_position, at)
		var down := Aloft.over(global_position, steps[-1])
		steps.reverse()
		return down + steps.slice(1) + [foot] + Helper._between(foot, at)
	return Helper._between(global_position, foot) + steps + Aloft.over(steps[-1], at) if up else Helper._between(global_position, at)


## True while he is on his way.
func _on_the_way(dt: float) -> bool:
	if going.is_empty():
		return false
	var at: Vector3 = going[0]
	body.pose = "stand" if not sulks() else "sad"
	var there := go(at, fast, dt, 0.35) if going.size() == 1 and Helper._part(global_position) == 1 else march(at, fast, dt)
	if there:
		going.pop_front()
		if going.is_empty() and then.is_valid():
			var what := then
			then = Callable()
			what.call()
	return true


## Small things in between, whatever he is doing.
func _fidget() -> void:
	if body.act != "" or randf() > 0.004:
		return
	match body.pose:
		"sit": body.do("scratch", randf_range(1.6, 2.8)) if randf() < 0.5 else body.do("yawn", 1.7)
		"lie":
			body.do("yawn", 1.8)
			if randf() < 0.3:
				Sfx.at("dog_whine", body.point("head"), -20.0, 0.8, 2.0)
		"stand": body.do("sniffing", 1.5)


func _live(p: Player, dt: float) -> void:
	body.collar(int(data().collar))
	var gap := global_position.distance_to(p.global_position)
	body.wag = move_toward(body.wag, 0.0 if sulks() else 0.9 if gap < 4.0 and mood == "idle" else 0.35 if out else 0.08, dt * 0.8)
	_smell(p)
	match mood:
		"eat":
			body.pose = "eat"
			if body.act == "":
				body.do("chew", 3.0)
			if t > 5.0:
				_settle("stand", 1.5)
			return
		"pet":
			body.look = p.cam.eye.origin
			body.wag = 1.0
			if t > 2.4:
				_settle("sit", 4.0)
			return
		"bite":
			_bite(dt)
			return
		"chase":
			_chase(dt)
			return
		"fetch":
			_fetch(p, dt)
			return
		"seek":
			_seek(p, dt)
			return
		"dig":
			_dig(dt)
			return
		"growl":
			_growl(dt)
			return
		"nap":
			_nap(p, dt)
			return
	if _trouble(p):
		return
	if out:
		_along(p, dt)
	else:
		_at_home(p, dt)


func _at_home(p: Player, dt: float) -> void:
	_watch()
	_danny()
	if _on_the_way(dt):
		body.look = Vector3.INF
		return
	_ground(dt)
	var gap := global_position.distance_to(p.global_position)
	body.look = p.cam.eye.origin if gap < 5.0 and body.pose not in ["rest", "back"] else Vector3.INF
	_fidget()
	if wait > 0.0:
		return
	if sulks():
		body.pose = "rest"
		wait = 20.0
		if randf() < 0.4:
			whine()
		return
	var r := randf()
	if Hangout.built() and RoofSet.up_here(p.global_position) or Hangout.built() and r > 0.93: # the best place in the house
		var spot := RoofSet.at(Hangout.RUG.x, Hangout.RUG.y)
		if global_position.distance_to(spot) < 0.8:
			_settle(["rest", "lie", "lie"].pick_random(), randf_range(14, 30))
			body.wet = maxf(0.0, body.wet - 0.35)
		else:
			_walk_to(spot, 1.8, func() -> void: _settle("lie", randf_range(20, 45)))
		return
	if r < 0.16:
		_settle("sit", randf_range(6, 16))
	elif r < 0.30:
		_settle("lie", randf_range(10, 25))
	elif r < 0.38 and Garage.holds(global_position):
		_settle("back", randf_range(12, 30))
	elif r < 0.52 and (has("bed") or r < 0.44):
		_walk_to(BED, 1.2, func() -> void: _settle("rest", randf_range(20, 50)))
	elif r < 0.60 and has("kennel"):
		_walk_to(KENNEL + Vector3(0, 0, -1.0), 1.4, func() -> void: _settle("lie", randf_range(15, 30)))
	elif r < 0.74 and Helper.hired() and is_instance_valid(Helper.me.man) and Garage.inside(Helper.me.man.global_position):
		_walk_to(Helper.me.man.global_position + Vector3(0.9, 0, 0.7), 1.6, func() -> void: _settle("sit", 10.0))
	elif r < 0.84 and Garage.holds(_friend(p)):
		_walk_to(_friend(p) + (global_position - _friend(p)).normalized() * 1.6, 2.2, func() -> void: _settle("sit", 9.0))
	else:
		var spots: Array = [Vector3(20.0, 0.03, 6.0), Vector3(12.0, 0.03, 4.0), Vector3(24.0, 0.03, 12.0), Vector3(17.0, 0.03, -9.0), Vector3(21.0, 0.03, -14.0), Warehouse.at(-4.0, 8.0), Warehouse.at(11.4, 12.0, Warehouse.HIGH), Warehouse.at(9.0, 2.4, Warehouse.HIGH)]
		_walk_to(spots.pick_random(), 1.3, func() -> void:
			body.pose = "sniff"
			body.do("sniffing", 3.0)
			Sfx.at("dog_sniff", global_position, -14.0, 1.0, 2.0)
			wait = 3.2
			data().at = [global_position.x, global_position.y, global_position.z])


## Who he goes to sit with: the player, or with several about the one he likes best.
func _friend(p: Player) -> Vector3:
	var at: Vector3 = Kennel.me.pal() if Kennel.me else Vector3.INF
	return at if at.is_finite() and Garage.holds(at) else p.global_position


## What he hears and smells before anybody else does.
func _watch() -> void:
	if Engine.get_physics_frames() % 30 != 0:
		return
	var tr := float(Hideout.data().trouble)
	var n := int(Hideout.data().night_no)
	if tr < 0.45:
		warned = -1
	if tr >= Guests.WARNING - (0.24 if Antenna.built() else 0.12) and warned < 0 and not Guests.list().is_empty(): # well before the message about it
		warned = n
		_walk_to(Vector3(Garage.SIDE, 0.03, -2.4), 4.0, func() -> void:
			_settle("alert", 8.0)
			bark(4))
		Game.notice.emit("%s barks at the yard door. Somebody out there is taking too much interest" % called())
	elif tr >= 0.93 and warned == n and not Guests.list().is_empty() and h.guests.raid <= 0.0:
		warned = n + 100000
		bark(6)
		Game.notice.emit("%s won't stop. They are nearly here" % called())
	for o: Variant in Game.world.crowd.npcs:
		if not is_instance_valid(o) or seen.has(o.get_instance_id()) or o.guest or o.tied or o.state in [Npc.S.DOWN, Npc.S.DRIVE] or Sidekick.is_him(o) or o.led and o.role == "mate":
			continue
		if Garage.in_yard(o.global_position, 0.5) and (o.role in ["thug", "cop", "owner", "ped", "mate"]):
			seen[o.get_instance_id()] = true
			body.look = o.global_position + Vector3.UP * 1.4
			if Garage.in_yard(global_position, 1.0) or Garage.inside(global_position):
				if body.pose in ["rest", "back", "lie", "sit"]:
					body.pose = "alert"
					wait = 4.0
				bark(3)
			return


## Somebody at the door, or in the yard with bad intentions: he takes one of them by the trousers.
func _trouble(p: Player) -> bool:
	if Engine.get_physics_frames() % 10 != 0:
		return false
	var best: Npc = null
	var near := 11.0 if out else 14.0
	for o: Variant in Game.world.crowd.npcs:
		if not is_instance_valid(o) or o.guest or o.tied or Sidekick.is_him(o) or not o.is_inside_tree() or not Haul.same_floor(o.global_position, global_position):
			continue
		var d: float = o.global_position.distance_to(global_position)
		if o.state in [Npc.S.FIGHT, Npc.S.PURSUE] and d < near and (o.foe == null or Sidekick.is_him(o.foe)) and o.dist_to_player() < 14.0 and p.car == null:
			near = d
			best = o
		elif out and best == null and chase_cd <= 0.0 and o.state == Npc.S.FLEE and d < 24.0 and (o.mine or o.hp < 40.0 or o.role in ["thug", "owner"]) and p.car == null:
			prey = o
			mood = "chase"
			t = 0.0
			bark()
			return true
	if best == null:
		return false
	prey = best
	mood = "chase"
	t = 0.0
	going.clear()
	return true


func _chase(dt: float) -> void:
	if not is_instance_valid(prey) or prey.state in [Npc.S.DOWN, Npc.S.DRIVE] or t > 14.0 or prey.tied:
		_done()
		return
	body.pose = "stand"
	body.look = prey.global_position + Vector3.UP * 0.6
	if randf() < 0.012 and bark_t <= 0.0:
		bark()
	if go(prey.global_position, 7.4, dt, 0.95) or global_position.distance_to(prey.global_position) < 1.0:
		mood = "bite"
		t = 0.0


## A good hold of one trouser leg. He pulls, they hop.
func _bite(dt: float) -> void:
	if not is_instance_valid(prey) or prey.state in [Npc.S.DOWN, Npc.S.DRIVE] or prey.tied or t > 22.0:
		if is_instance_valid(prey) and prey.state == Npc.S.DOWN and danny_cd < 20.0 and Helper.me and Helper.me.side.out:
			_says("good")
		_done()
		return
	prey.bitten = 0.3
	var back := prey.global_transform.basis * Vector3(0.16, 0, 0.80)
	var to := prey.global_position + back
	var off := (to - global_position) * Vector3(1, 0, 1)
	global_position += off * (1.0 - exp(-dt * 9.0))
	_ground(dt)
	turn_to(prey.global_position + prey.global_transform.basis * Vector3(0.11, 0, 0), dt, 12.0)
	body.pose = "hold"
	body.look = Vector3.INF
	if body.act == "":
		body.do("pull", 1.4)
	if prey.state == Npc.S.FLEE and t > 1.5 and prey.spoke <= 0.0:
		prey.spoke = 6.0
		Game.shout(prey, ["Get it off! Get it off me!", "My leg! These are good pants!", "Okay! Okay! Nice dog!"].pick_random(), 1.8)


func _done() -> void:
	if is_instance_valid(prey):
		prey.bitten = 0.0
	prey = null
	chase_cd = 12.0
	trail.clear()
	_settle("stand", 1.5)


# ---------------------------------------------------------------- in the shakedown room

## He stands by the chair and shows his teeth. Some of them talk to make it stop; others can't get a word out.
static func growl_at(c: CrimeShakedown) -> void:
	if not home() or me.out or sulks() or me.mood not in ["idle", "eat"] or not Garage.holds(me.global_position):
		return
	if Kennel.me and not Kennel.me.mine():
		if Kennel.me.with != 0:
			return
		Kennel.me.claim()
	me.mood = "growl"
	me.t = 0.0
	me.growled = false
	me.going.clear()
	me.set_meta("crime", c)
	var at := Warehouse.at(Furnish.CHAIR.x - 1.25, Furnish.CHAIR.y - 0.85, Warehouse.HIGH)
	me.put(at, 0.0)
	me.turn_to(Warehouse.at(Furnish.CHAIR.x, Furnish.CHAIR.y, Warehouse.HIGH), 10.0)
	if float(c.g.nerve) < 0.34:
		c.trust = maxf(0.0, c.trust - 0.10)
		c.pressure += 0.02
		c.next_line.append("%s growls. They pull their feet up and forget what they were going to say" % called())
	else:
		c.pressure += 0.12
		c.next_line.append("%s growls at them, low, without moving. They would like to get this over with" % called())


func _growl(dt: float) -> void:
	var c: Variant = get_meta("crime") if has_meta("crime") else null
	if not is_instance_valid(c) or c.over or c.done or c.failed != "":
		_settle("sit", 6.0)
		return
	turn_to(Warehouse.at(Furnish.CHAIR.x, Furnish.CHAIR.y, Warehouse.HIGH), dt)
	body.look = Warehouse.at(Furnish.CHAIR.x, Furnish.CHAIR.y, Warehouse.HIGH) + Vector3.UP * 0.9
	body.pose = "growl" if fmod(t, 14.0) < 5.0 else "alert"


# ---------------------------------------------------------------- Danny

func _says(what: String) -> void:
	if not Helper.me or not is_instance_valid(Helper.me.man):
		return
	var fresh: Array = DANNY[what].filter(func(q: String) -> bool: return not said.has(q))
	if fresh.is_empty():
		for q: String in DANNY[what]:
			said.erase(q)
		fresh = DANNY[what]
	var line: String = fresh.pick_random()
	said[line] = true
	danny_cd = randf_range(60.0, 110.0)
	Game.shout(Helper.me.man, line, 2.8)


func _danny() -> void:
	if danny_cd > 0.0 or not Helper.hired() or not is_instance_valid(Helper.me.man) or Helper.me.man.state != Npc.S.WAIT or Helper.busy() or Helper.me.man.dist_to_player() > 8.0:
		return
	var gap := Helper.me.man.global_position.distance_to(global_position)
	if told.has("lunch"):
		told.erase("lunch")
		_says("lunch")
		_settle("lie", 12.0)
		body.do("lick", 3.0)
	elif gap < 5.0:
		_says("meet" if int(Hideout.data().night_no) - int(data().since) < 2 else "near")


## After a week the two of them are found on the floor by the small door, and nobody admits to anything.
func _nap(p: Player, dt: float) -> void:
	if not Helper.hired() or not is_instance_valid(Helper.me.man):
		if t > 12.0:
			_settle("rest", 20.0)
		return
	var man := Helper.me.man
	var on := Helper.me.stage == "nap"
	if not on:
		if Helper.busy() or Helper.me.stage != "" or not Helper.me.work.now.is_empty() or man.global_position.distance_to(Helper.POST) > 2.0:
			if t > 8.0:
				_settle("rest", 20.0)
			return
		Helper.me.stage = "nap"
		man.human.play("sit", 0.6, 0.0)
		man.human.ap.advance(0.0)
		man.human.pose.sit = 1.0
		man.human.position.y = -0.36
		man.facing = 0.0
		man.rotation.y = 0.0
	man.human.pose.lean = Vector3(0.30 + sin(t * 1.4) * 0.03, 0, 0.12)
	man.human.pose.head_look = Vector2(-0.5, 0.2)
	put(man.global_position + Vector3(0.42, 0.10, -0.62), PI * 0.5)
	body.pose = "rest"
	body.look = Vector3.INF
	_ground(dt)
	if p.global_position.distance_to(man.global_position) < 2.8 and Haul.same_floor(p.global_position, man.global_position) or h.guests.raid > 0.0:
		wake_danny()
		_says("nap")
		_settle("sit", 8.0)


func wake_danny() -> void:
	if Helper.me and Helper.me.stage == "nap" and is_instance_valid(Helper.me.man):
		var u := Helper.me.man.human
		u.position = Vector3.ZERO
		u.pose.sit = 0.0
		u.pose.lean = Vector3.ZERO
		u.pose.head_look = Vector2.ZERO
		u.play("idle")
		Helper.me.stage = ""


# ---------------------------------------------------------------- out with the player

func come() -> void:
	if sulks():
		whine()
		Game.notice.emit("%s looks at the wall. Somebody forgot about him for a few nights" % called())
		return
	wake_danny()
	out = true
	mood = "idle"
	going.clear()
	trail.clear()
	body.pose = "stand"
	bark()


func stay() -> void:
	out = false
	trail.clear()
	if is_instance_valid(car):
		_hop_out()
	if Garage.holds(global_position) or Garage.in_yard(global_position, 1.0):
		_settle("sit", 6.0)
	else:
		Game.notice.emit("%s knows the way home" % called())
		put(bed(), 0.0)
		_settle("lie", 20.0)


## Where he fits: beside the driver, behind him, or in the open.
func _seat(v: Vehicle) -> Array:
	var haul := Game.world.player.haul
	if v is Bike:
		return []
	var side: Sidekick = Helper.me.side if Helper.me else null
	var danny := side != null and side.out
	if v.d.has("bed") and v.kind != "tow" and not Tarp.on(v) and haul._aboard(v, "bed").size() < 3:
		var b := Haul.box_of(v, "bed")
		return ["bed", Vector3(0.18, b[1] + 0.02, lerpf(b[2], b[3], 0.36))]
	if not danny and v.d.has("passenger") and haul._aboard(v, "front").is_empty() and haul._things(v, "front").is_empty() and not Game.world.crowd.npcs.any(func(n: Variant) -> bool: return is_instance_valid(n) and n.car == v and n.seat == 1.0 and n.state == Npc.S.DRIVE):
		var q: Array = v.d.passenger
		return ["front", Vector3(float(q[0]), float(q[1]) - 0.10, float(q[2]) - 0.12)]
	if v.d.has("bench") and haul._aboard(v, "seat").is_empty():
		return ["seat", Vector3(-0.05 if not danny else -0.30, float(v.d.bench[0]) + 0.02, float(v.d.bench[1]) - 0.16)]
	if v.d.has("bed") and not Tarp.on(v):
		var b := Haul.box_of(v, "bed")
		return ["bed", Vector3(0.18, b[1] + 0.02, lerpf(b[2], b[3], 0.30))]
	return []


func _along(p: Player, dt: float) -> void:
	if p.car:
		_board(p, dt)
		return
	if trail.is_empty() or trail[-1].distance_to(p.global_position) > 0.8:
		trail.append(p.global_position)
		if trail.size() > 90:
			trail.pop_front()
	if dig_cd <= 0.0 and Game.wanted == 0 and not Garage.in_yard(global_position, 4.0) and _find_trash():
		return
	if Under.below(p.global_position):
		var ride := Under.me.riding()
		if ride:
			trail.clear()
			if ride.holds(global_position) < 0 and (ride.stop < 0 or ride.into > Train.DWELL - 3.6):
				put(p.global_position - p.forward() * 1.1, p.rotation.y)
				return
	var gap := global_position.distance_to(p.global_position)
	body.look = p.cam.eye.origin if gap < 4.0 and body.speed < 0.5 else Vector3.INF
	if gap > 48.0 or (absf(p.global_position.y - global_position.y) > 2.5 and gap > 9.0 and stuck > 0.4) or (gap > 22.0 and t > 14.0):
		if not Game.world.crowd._visible(global_position) or gap > 60.0:
			put(p.global_position - p.forward() * 1.8, p.rotation.y)
			trail.clear()
			t = 0.0
			return
	if gap < (2.3 if body.speed < 0.4 else 1.7):
		t = 0.0
		_ground(dt)
		velocity = Vector3.ZERO
		if wait < 0.0 and body.pose == "stand":
			body.pose = "sit"
			wait = 1e9
		_fidget()
		if gap < 0.7: # out from under his feet
			global_position += ((global_position - p.global_position) * Vector3(1, 0, 1)).normalized() * dt
		return
	if wait > 100.0 or body.pose != "stand":
		body.pose = "stand"
		wait = 5.0
	var to := p.global_position
	if gap > 3.0:
		var best := 0
		for i in trail.size():
			if absf(trail[i].y - global_position.y) < 1.2 and _off(trail[i]) <= _off(trail[best]):
				best = i
		if best < trail.size() and trail[best].distance_to(global_position) < 0.9:
			best += 1
		trail = trail.slice(mini(best, trail.size()))
		if not trail.is_empty():
			to = trail[0]
	go(to, 7.2 if gap > 8.0 else 4.2 if gap > 4.0 else 2.0, dt, 0.3)


## How far off a crumb of the trail is. One higher up counts as farther, or he would cut under a stairway instead of going to its foot.
func _off(q: Vector3) -> float:
	return q.distance_to(global_position) + absf(q.y - global_position.y) * 3.0


func _board(p: Player, dt: float) -> void:
	var v := p.car
	if v is Bike:
		out = false
		trail.clear()
		body.pose = "sit"
		whine()
		Game.notice.emit("%s takes one look at the motorcycle and stays" % called())
		if not (Garage.holds(global_position) or Garage.in_yard(global_position, 1.0)):
			await get_tree().create_timer(6.0, false, true).timeout
			if not out and is_instance_valid(car) == false and not Garage.holds(global_position):
				put(bed(), 0.0)
				_settle("lie", 20.0)
		return
	var q := _seat(v)
	var gap := global_position.distance_to(v.global_position)
	if q.is_empty():
		if told.get("seat") != v:
			told.seat = v
			whine()
			Game.notice.emit("There's no room for %s in there" % called())
		if gap > 60.0:
			stay()
		return
	body.pose = "stand"
	var door := v.door_pos(1.0) if q[0] != "bed" else v.global_transform * Vector3(0, 0, float(v.d.length) * 0.5 + 0.5)
	if global_position.distance_to(door) < 1.3 or gap > 26.0 or (Haul.pace(v) > 3.0 and t > 3.0):
		car = v
		seat = q[0]
		jump(v.global_transform * (q[1] as Vector3), 0.55, 0.40)
		hop.at = q[1]
		set_meta("at", q[1])
		trail.clear()
		if Helper.me and Helper.me.side.out and danny_cd < 30.0:
			_says("ride")
		return
	if Haul.pace(v) < 1.0:
		t = 0.0
	go(door, 7.0, dt, 0.3)


func _ride(p: Player, dt: float) -> void:
	if p.car != car:
		_hop_out()
		return
	if Engine.get_physics_frames() % 20 == 0: # the seat was given to somebody else
		var q := _seat(car)
		if not q.is_empty() and q[0] != seat and seat != "bed":
			seat = q[0]
			set_meta("at", q[1])
	var at: Vector3 = get_meta("at")
	var on := car.global_transform
	if not car.freeze:
		on.origin += car.linear_velocity * dt
	global_transform = on * Transform3D(Basis(Vector3.UP, 0.0 if seat != "seat" else 0.0), at)
	facing = car.global_rotation.y
	var quick := clampf(absf(car.speed) / 14.0, 0.0, 1.0)
	if seat == "bed":
		body.pose = "wind" if quick > 0.25 else "sit" if quick < 0.05 else "stand"
	else:
		body.pose = "sit"
		body.over = {"jaw": 0.18 * quick, "neck": -0.10, "y": -0.02}
	body.over["ears"] = -0.8 * quick if seat == "bed" else 0.0
	body.over["roll"] = clampf(car.angular_velocity.y * 0.10, -0.14, 0.14)
	body.over["turn"] = (0.55 if seat == "bed" else -0.35) * sin(t * 0.23) * quick
	body.wag = 0.4 * quick
	body.look = Vector3.INF
	if randf() < 0.0012 and bark_t <= 0.0 and quick > 0.2:
		bark()


func _hop_out() -> void:
	var v := car
	car = null
	body.over = {}
	if not is_instance_valid(v):
		return
	var l := Vector3(float(v.d.half_width) + 0.8, 0.0, (get_meta("at") as Vector3).z) if seat != "bed" else Vector3(0.2, 0.0, float(v.d.length) * 0.5 + 0.7)
	var to := v.global_transform * l
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 1.2, to + Vector3.DOWN * 1.5, 1))
	to.y = hit.position.y if hit else v.global_position.y
	rotation = Vector3(0, facing, 0)
	jump(to, 0.35, 0.40)
	body.pose = "stand"
	wait = 4.0
	t = 0.0


# ---------------------------------------------------------------- his nose

## Remembers whoever was hit, talked to or driven, as long as they are around.
func _smell(p: Player) -> void:
	if Engine.get_physics_frames() % 40 != 0:
		return
	if p.car and not p.car is Bike and p.car.kind != "tow":
		_note("the %s" % str(p.car.spec.name), p.car)
	for o: Variant in Game.world.crowd.npcs:
		if is_instance_valid(o) and not o.guest and not Sidekick.is_him(o) and (o.mine or o.hp < 40.0) and o.global_position.distance_to(global_position) < 8.0:
			_note(Folks.first(o.get_meta("file")) if o.has_meta("file") else "somebody you hit", o)


func _note(what: String, node: Node3D) -> void:
	for e: Dictionary in nose:
		if is_instance_valid(e.node) and e.node == node:
			return
	nose = nose.filter(func(e: Dictionary) -> bool: return is_instance_valid(e.node))
	nose.append({"name": what, "node": node})
	if nose.size() > 7:
		nose.pop_front()


func trails() -> Array:
	return nose.filter(func(e: Dictionary) -> bool: return is_instance_valid(e.node) and e.node.is_inside_tree() and e.node != Game.player().car and not (e.node is Npc and (e.node.guest or e.node.held)) and e.node.global_position.distance_to(global_position) > 5.0 and e.node.global_position.distance_to(global_position) < 260.0)


func find(e: Dictionary) -> void:
	come() if not out else null
	if not out:
		return
	mood = "seek"
	seek = e
	t = 0.0
	Sfx.at("dog_sniff", global_position, -8.0, 1.0, 3.0)
	Game.set_mode(Game.Mode.PLAY)


func _seek(p: Player, dt: float) -> void:
	var n: Variant = seek.get("node")
	if not is_instance_valid(n) or t > 240.0 or p.car != null:
		_settle("stand", 2.0)
		return
	var at: Vector3 = n.lying_at() if n is Npc and n.state == Npc.S.DOWN else n.global_position
	var gap := global_position.distance_to(p.global_position)
	if global_position.distance_to(at) < 2.6:
		body.pose = "alert"
		bark(3)
		Game.notice.emit("%s has found %s" % [called(), seek.name])
		_settle("alert", 5.0)
		return
	if gap > 12.0: # come on, then
		_ground(dt)
		body.pose = "alert"
		turn_to(p.global_position, dt)
		if bark_t <= -2.0 or randf() < 0.008 and bark_t <= 0.0:
			bark()
		return
	body.pose = "stand"
	body.over = {"neck": -0.85, "nod": 0.35} if fmod(t, 5.0) < 3.2 else {}
	go(at, 3.2 if gap < 7.0 else 2.2, dt, 1.0)
	if mood != "seek":
		body.over = {}


## Now and then there is something behind a dumpster that somebody else was going to come back for.
func _find_trash() -> bool:
	dig_cd = 8.0
	for d: Node in get_tree().get_nodes_in_group("dumpsters"):
		if d is Node3D and d.is_inside_tree() and d.global_position.distance_to(global_position) < 11.0 and Haul.same_floor(d.global_position, global_position) and not d.has_meta("dug"):
			d.set_meta("dug", true)
			goal = d.global_position + (d as Node3D).global_basis * Vector3(1.25, 0, 0.3)
			mood = "dig"
			seek = {"d": d}
			t = 0.0
			dig_cd = randf_range(200.0, 340.0)
			return true
	return false


func _dig(dt: float) -> void:
	if t > 14.0 and goal != Vector3.INF:
		_settle("stand", 1.0)
		return
	if goal != Vector3.INF:
		if go(goal, 3.4, dt, 0.5):
			goal = Vector3.INF
			t = 0.0
		return
	var d: Variant = seek.get("d")
	if is_instance_valid(d):
		turn_to(d.global_position, dt)
	body.pose = "dig"
	if body.act != "dig":
		body.do("dig", 2.6)
		Sfx.at("bodyfall_1", global_position, -14.0, 1.6, 3.0)
	if t > 2.6:
		var n := randi_range(3, 16) * 5
		Save.earn(n, "The dog found it")
		Game.notice.emit(["%s digs out a paper bag with $%d in it", "%s has found an envelope. $%d, and a tooth mark now", "%s pulls a sock out of the trash. There's $%d in it"].pick_random() % [called(), n])
		bark()
		_settle("stand", 2.0)


# ---------------------------------------------------------------- the shoe and the tire

func throw_shoe() -> void:
	var p := Game.world.player
	if is_instance_valid(toy) and not toy is Junk:
		toy.queue_free()
	var k := Kit.new()
	var m := Mat.surf("leather", 0.5, Color(0.16, 0.08, 0.04), {"expose": 0.0})
	k.rbox(m, Vector3(-0.045, 0.0, -0.14), Vector3(0.09, 0.05, 0.28), 0.02)
	k.rbox(m, Vector3(-0.042, 0.03, -0.01), Vector3(0.084, 0.07, 0.15), 0.025)
	toy = Node3D.new()
	k.commit(toy, "shoe", false, 40.0)
	Game.world.add_child(toy)
	toy.global_position = p.cam.eye.origin + p.forward() * 0.5
	vel = p.forward() * 9.5 + Vector3.UP * 3.6
	p.toss()
	mood = "fetch"
	seek = {}
	t = 0.0
	body.pose = "stand"
	Game.set_mode(Game.Mode.PLAY)


## Something the player threw himself.
func thrown(j: Junk) -> void:
	if data().home and j.id == "old_tyre" and mood == "idle" and not sulks() and hop.is_empty() and not is_instance_valid(car) and global_position.distance_to(j.global_position) < 14.0 and Haul.same_floor(global_position, Game.player_pos()):
		toy = j
		mood = "fetch"
		seek = {}
		t = 0.0
		going.clear()


func _shoe(dt: float) -> void:
	if not is_instance_valid(toy) or toy is Junk or vel == Vector3.ZERO:
		return
	vel.y -= 9.8 * dt
	var to := toy.global_position + vel * dt
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(toy.global_position, to + vel.normalized() * 0.04, 1))
	if hit:
		vel = vel.bounce(hit.normal) * 0.35
		toy.global_position = hit.position + hit.normal * 0.04
		if vel.length() > 1.0:
			Sfx.at("step_%d" % (randi() % 6), toy.global_position, -8.0, 1.3, 3.0)
		if vel.length() < 0.8 and hit.normal.y > 0.7:
			vel = Vector3.ZERO
			toy.rotation = Vector3(0, toy.rotation.y, 0)
			toy.global_position = hit.position
			return
	else:
		toy.global_position = to
	toy.rotate_object_local(Vector3.RIGHT, -dt * 9.0)


func _fetch(p: Player, dt: float) -> void:
	if not is_instance_valid(toy) or t > 40.0:
		_let_go()
		return
	body.wag = 0.8
	if not seek.has("got"):
		body.look = toy.global_position
		if toy is Junk and (p.haul.thing == toy or toy.lies_in != null):
			_settle("sit", 3.0)
			return
		var near := 0.75 if toy is Junk else 0.45
		if go(toy.global_position, 6.4, dt, near) and (toy is Junk or vel == Vector3.ZERO):
			seek.got = true
			t = 10.0
			Sfx.at("dog_growl_short", global_position, -12.0, 1.2, 3.0)
			if toy is Junk:
				(toy as Junk).hold(self)
			else:
				toy.reparent(self)
		return
	var pull := toy is Junk # a tire is dragged backwards, which takes a dog's whole attention
	if pull:
		toy.position = Vector3(0, 0.12 + sin(t * 9.0) * 0.02, -0.72)
		toy.rotation = Vector3(PI * 0.5 - 0.25, 0, 0)
	else:
		toy.global_transform = Transform3D(body.sk.global_transform.basis.orthonormalized() * Basis(Vector3.UP, PI * 0.5), body.point("jaw") + global_basis * Vector3(0, -0.01, -0.10))
	body.over = {"neck": -0.35, "jaw": 0.22, "nod": 0.10} if pull else {"jaw": 0.20}
	body.look = Vector3.INF
	if go(p.global_position, 2.3 if pull else 4.6, dt, 1.6):
		_let_go()
		body.pose = "sit"
		wait = 8.0
		_care(0.02)


func _let_go() -> void:
	body.over = {}
	if is_instance_valid(toy):
		if toy is Junk and toy.get_parent() == self:
			(toy as Junk).release(Vector3.ZERO, Vector3.ZERO, false)
		elif not toy is Junk and toy.get_parent() == self:
			toy.reparent(Game.world)
			vel = Vector3(0, -0.5, 0)
			var s := toy
			get_tree().create_timer(25.0).timeout.connect(func() -> void:
				if is_instance_valid(s) and s.get_parent() != self:
					s.queue_free())
	toy = null
	_settle("stand", 3.0)


# ---------------------------------------------------------------- looking after him

func _care(n: float) -> void:
	data().cared = int(Hideout.data().night_no)
	data().trust = minf(1.0, float(data().trust) + n)
	Kennel.fond(Homes.name_(), n)


func pet() -> void:
	_care(0.05)
	mood = "pet"
	t = 0.0
	going.clear()
	body.pose = "sit" if randf() < 0.7 else "back"
	body.do("lick", 2.2)
	Game.set_mode(Game.Mode.PLAY)
	Game.world.player.reach_down() if Game.world.player.has_method("reach_down") else null
	Game.notice.emit(["Wet, warm, and glad about it", "He leans his whole weight against your leg", "He smells like the river. So do you", "One back leg starts scratching the air"].pick_random())


func feed() -> void:
	var what := food()
	if what == "":
		return
	_spend()
	_care(0.08)
	mood = "eat"
	t = 0.0
	going.clear()
	Sfx.at("dog_eat", global_position, -8.0, 1.0, 3.0)
	Game.set_mode(Game.Mode.PLAY)
	Game.notice.emit("The %s is gone. He checks the floor, in case" % what)
	Save.keep()


## The key at the dog. True when he has the player's attention.
func run(p: Player) -> bool:
	if not visible or not hop.is_empty() or is_instance_valid(car) or p.car or p.haul.who or p.haul.thing or not p.can_act() or p.prompt != "":
		return false
	if mood in ["chase", "bite", "growl", "nap", "fetch", "eat"]:
		return false
	var to := global_position - p.global_position
	if absf(to.y) > 1.0:
		return false
	to.y = 0.0
	if to.length() > 1.9 or (to.length() > 0.5 and to.normalized().dot(p.forward()) < 0.55):
		return false
	if Kennel.me and not Kennel.me.mine():
		if Kennel.me.with != 0:
			return Kennel.me.offer(p, self)
		if Input.is_action_just_pressed("interact"):
			Kennel.me.claim()
	p.prompt_action = "interact"
	if not data().home:
		if int(data().last) == int(Hideout.data().night_no):
			p.prompt = "He has eaten. He looks like he'd come back"
			p.prompt_action = ""
		elif food() == "":
			p.prompt = "He's hungry. A food cart or the kitchen has something"
			p.prompt_action = ""
		else:
			p.prompt = "Give him the %s" % food()
			if Input.is_action_just_pressed("interact"):
				_feed_stray()
		return true
	p.prompt = called()
	if Input.is_action_just_pressed("interact"):
		page()
	return true


func page() -> void:
	var rows := []
	rows.append(["Stay here", func() -> void: stay(); Game.set_mode(Game.Mode.PLAY)] if out else ["Come on", func() -> void: come(); Game.set_mode(Game.Mode.PLAY)])
	rows.append(["Pet him", pet])
	rows.append(["Give him the %s" % food(), feed] if food() != "" else ["Nothing to feed him. Cook something, or buy a hot dog to go", null])
	rows.append(["Throw a shoe", throw_shoe])
	for e: Dictionary in trails():
		rows.append(["Find %s" % e.name, find.bind(e)])
	for q: String in SHOP:
		if q == "collar" or not has(q):
			rows.append(["%s, $%d" % [SHOP[q][0] if q != "collar" or int(data().collar) < 0 else "Another collar", SHOP[q][1]], collar_page if q == "collar" else buy.bind(q)])
	rows.append(["Call him something else", name_page.bind(false)])
	Hideout.page(called(), about(), rows)


static func about() -> String:
	var tr := float(data().trust)
	if sulks():
		return "He isn't looking at you. Feed him, or sit with him for a minute"
	return "Medium size, one bent ear, wet. %s" % ("He is still deciding about you" if tr < 0.4 else "He follows you with his eyes" if tr < 0.75 else "He would go anywhere with you. Not on a motorcycle") + (". He likes %s best" % ("you" if Kennel.best() == Homes.name_() else Kennel.best()) if Net.me and Kennel.best() != "" else "")


## For Danny's page and the board upstairs.
static func line() -> String:
	if not home():
		return ""
	return "%s: %s" % [called(), "with you" if me.out else "out with %s" % Lobby.me.name_of(Kennel.me.with) if Kennel.me and Kennel.me.with not in [0, Net.me.id] else "sulking. Nobody has looked after him" if sulks() else "asleep by the small door" if me.body.pose in ["rest", "back"] else "around here somewhere"]


func buy(what: String) -> void:
	var cost: int = SHOP[what][1]
	if Save.cash < cost:
		Game.notice.emit("You need $%d" % cost)
		return
	Save.earn(-cost, "For the dog: %s" % str(SHOP[what][0]).to_lower())
	data().own.append(what)
	furnish()
	Save.keep()
	page()


func collar_page() -> void:
	var rows := []
	for i in DogBody.COLLARS.size():
		rows.append(["%s%s" % [DogBody.COLLARS[i][0], ". He wears it" if int(data().collar) == i else ", $25"], null if int(data().collar) == i else _wear.bind(i)])
	rows.append(["Back", page])
	Hideout.page("A collar", "With a tag. The tag says %s, and the number of the yard" % called(), rows)


func _wear(i: int) -> void:
	if Save.cash < 25:
		Game.notice.emit("You need $25")
		return
	Save.earn(-25, "A collar for the dog")
	data().collar = i
	body.collar(i)
	Save.keep()
	page()


func name_page(first: bool) -> void:
	var rows := [["type", func(q: String) -> void: _call(q, first), "type"]]
	for q: String in NAMES:
		rows.append([q, func() -> void: _call(q, first)])
	Hideout.page("He has moved in" if first else "Another name", "Nobody asked him to. What is he called? Pick one, or type it" if first else "He'll answer to it by Thursday", rows)


func _call(what: String, first: bool) -> void:
	what = what.strip_edges().left(16)
	if what == "":
		return
	data().name = what
	Save.keep()
	Game.set_mode(Game.Mode.PLAY)
	Game.notice.emit("%s. He lives here now" % what if first else "%s, then" % what)


# ---------------------------------------------------------------- what is his

func furnish() -> void:
	if is_instance_valid(things):
		things.queue_free()
	things = Node3D.new()
	Game.world.add_child(things)
	if not data().home:
		return
	var k := Kit.new()
	var cl := Mat.surf("leather", 0.8, Color(0.22, 0.09, 0.07), {"expose": 0.0})
	if has("bed"):
		k.rbox(cl, BED + Vector3(-0.46, 0, -0.36), Vector3(0.92, 0.07, 0.72), 0.03)
		k.tube(cl, PackedVector3Array([BED + Vector3(-0.30, 0.10, -0.34), BED + Vector3(-0.44, 0.10, -0.20), BED + Vector3(-0.44, 0.10, 0.22), BED + Vector3(-0.30, 0.10, 0.34), BED + Vector3(0.30, 0.10, 0.34), BED + Vector3(0.44, 0.10, 0.22), BED + Vector3(0.44, 0.10, -0.20), BED + Vector3(0.30, 0.10, -0.34)]), 0.075, 10)
	if has("bowl"):
		k.lathe(Props.steel(Color(0.5, 0.5, 0.5)), BOWL, PackedVector2Array([Vector2(0.13, 0.0), Vector2(0.10, 0.055), Vector2(0.095, 0.055), Vector2(0.08, 0.02), Vector2(0.0, 0.02)]), 24)
	if has("kennel"):
		var wd := Mat.surf("wood", 1.0, Color(0.34, 0.14, 0.09), {"expose": 0.0})
		var roof := Mat.surf("paintedMetal", 1.0, Color(0.10, 0.11, 0.12))
		var a := KENNEL
		k.box(wd, a + Vector3(-0.45, 0, 0.40), Vector3(0.90, 0.70, 0.04))
		for s: float in [-0.45, 0.41]:
			k.box(wd, a + Vector3(s, 0, -0.40), Vector3(0.04, 0.70, 0.80))
			k.box(wd, a + Vector3(-0.45 if s < 0.0 else 0.22, 0, -0.42), Vector3(0.23, 0.70, 0.04))
		k.box(wd, a + Vector3(-0.22, 0.56, -0.42), Vector3(0.44, 0.14, 0.04))
		k.box(wd, a + Vector3(-0.45, 0, -0.40), Vector3(0.90, 0.05, 0.80))
		for s: float in [-1.0, 1.0]:
			k.quad(roof, a + Vector3(s * 0.56, 0.66, -0.52), a + Vector3(0, 0.98, -0.52), a + Vector3(0, 0.98, 0.52), a + Vector3(s * 0.56, 0.66, 0.52))
			k.quad(roof, a + Vector3(s * 0.56, 0.65, 0.52), a + Vector3(0, 0.97, 0.52), a + Vector3(0, 0.97, -0.52), a + Vector3(s * 0.56, 0.65, -0.52))
		for z: float in [-0.42, 0.42]:
			k.quad(wd, a + Vector3(-0.45, 0.70, z), a + Vector3(0.45, 0.70, z), a + Vector3(0.01, 0.965, z), a + Vector3(-0.01, 0.965, z))
			k.quad(wd, a + Vector3(0.45, 0.70, z), a + Vector3(-0.45, 0.70, z), a + Vector3(-0.01, 0.965, z), a + Vector3(0.01, 0.965, z))
	k.commit(things, "dog", false, 40.0)
