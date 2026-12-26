class_name Crime extends Node
## One crime from start to finish. The story and Free Roam run the same code: a night hands over its own people, place and twist in opts, Free Roam
## leaves opts empty and gets one of the variations. Whatever a crime puts in the street it takes away again in quit().
const KINDS := {
	"scam": {"name": "Tow scam", "tint": Color(0.98, 0.72, 0.36), "about": "Tow legally parked cars, then name a price"},
	"protection": {"name": "Protection", "tint": Color(0.72, 0.60, 0.42), "about": "Collect from the shops on a block"},
	"insurance": {"name": "Insurance job", "tint": Color(0.60, 0.86, 0.70), "about": "Lose a car, by accident"},
	"chop": {"name": "Chop shop", "tint": Color(0.56, 0.74, 0.92), "about": "Take a stolen car apart"},
	"rip": {"name": "Rip and run", "tint": Color(0.95, 0.52, 0.12), "about": "Tear it out of the wall"},
	"getaway": {"name": "Getaway driver", "tint": Color(0.96, 0.86, 0.45), "about": "Three passengers and the police"},
	"hijack": {"name": "Truck hijacking", "tint": Color(0.85, 0.38, 0.30), "about": "Take a truck, find out what it carries"},
	"armored": {"name": "Armored car", "tint": Color(0.88, 0.22, 0.42), "about": "The heaviest thing there is to tow"},
	"smuggle": {"name": "Smuggling run", "tint": Color(0.52, 0.56, 0.95), "about": "Marked goods across town"},
	"money": {"name": "The money train", "tint": Color(0.98, 0.80, 0.16), "about": "A yellow car on the end of a train, once in a while"},
	"bank": {"name": "The Mercer Savings Bank", "tint": Color(0.92, 0.80, 0.30), "about": "Twelve bags, three ways in, one truck. Plan it here first"},
	"shakedown": {"name": "Shakedown", "tint": Color(0.90, 0.88, 0.80), "about": "A chair, a lamp and a question"},
}
static var key_at := -9                    # when one of these last wanted the key for itself
var own_key := false                       # nothing else may use the key while this asks for it: nobody is picked up instead of a bag
var m: Mission
var o := {}                               # settings from the story, or from the place in Free Roam
var kind := ""
var story := false
var done := false
var failed := ""                          # the fail line
var pay := 0
var note := ""                            # what to say when it paid off
var stage := ""
var t := 0.0                              # seconds in this stage
var age := 0.0
var away := 0.0                           # seconds spent far from where it happens
var home := Vector3.INF                   # where that is
var people: Array = []
var cars: Array = []
var bits: Array = []                      # goods, props and sounds that go when it is over
var prompted := false
var held := 0.0                           # how long the key has been down
var over := false
var copy := 0                              # whose crime this only shows: a copy decides nothing, see Joint


static func of(kind_: String, mission: Mission, opts: Dictionary) -> Crime:
	var c: Crime
	match kind_:
		"rip": c = CrimeRip.new()
		"scam": c = CrimeScam.new()
		"hijack": c = CrimeHijack.new()
		"armored": c = CrimeArmored.new()
		"money": c = CrimeMoney.new()
		"chop": c = CrimeChop.new()
		"insurance": c = CrimeInsurance.new()
		"protection": c = CrimeProtection.new()
		"bank": c = CrimeBank.new()
		"plan": c = CrimePrep.Plan.new()
		"phone": c = CrimePhone.new()
		"scout": c = CrimePrep.Scout.new()
		"blue": c = CrimePrep.Blue.new()
		"high": c = CrimePrep.High.new()
		"boat": c = CrimePrep.Boat.new()
		"getaway": c = CrimeGetaway.new()
		"shakedown": c = CrimeShakedown.new()
		_: c = CrimeSmuggle.new()
	c.kind = kind_
	c.m = mission
	c.o = opts
	c.story = opts.get("story", false)
	return c


func start() -> void:
	pass


## The part that differs. Called every tick while playing.
func work(_dt: float) -> void:
	pass


func run(dt: float) -> void:
	prompted = false
	if done or failed != "" or over:
		return
	t += dt
	age += dt
	if Joint.me:
		Joint.me.hands.clear()
	if not Input.is_action_pressed("shove"):
		held = 0.0
	if not story and home != Vector3.INF:
		away = away + dt if Game.player_pos().distance_to(home) > 330.0 and gap(home) > 330.0 else 0.0
		if away > 25.0:
			fail("You walked away from it")
			return
	work(dt)


func go(next: String) -> void:
	stage = next
	t = 0.0
	if Joint.me:
		Joint.me.done.clear()
	held = 0.0


func fail(text: String) -> void:
	if failed == "" and not done:
		failed = text


func win(amount: int, text: String) -> void:
	if failed == "" and not done:
		pay = roundi(amount * (1.0 + Joint.MORE * Joint.extra()) / 5.0) * 5
		note = text
		done = true


# ---------------------------------------------------------------- with others

## What it has standing about besides people and cars, in plain words, for a copy of it on another PC.
func shown() -> Dictionary:
	return {}


## The other side of that: called on the copy, again and again.
func mirror(_d: Dictionary, _dt: float) -> void:
	pass


## The copy goes, with everything it has put up.
func vanish() -> void:
	for b: Variant in bits:
		if is_instance_valid(b):
			b.queue_free()
	bits.clear()


## Somebody has come to help.
func joined(_who: int) -> void:
	pass


## The car of the job has hit something with one of the others at the wheel.
func bumped(_dv: float) -> void:
	pass


## A piece of the work that one of the others can do just as well. The number of whoever has just done it.
func lend(key: String, text: String, at: Vector3, reach := 1.9, seconds := 0.0, with_thing := 0, on := -1) -> int:
	return Joint.me.lend(key, text, at, reach, seconds, with_thing, on) if Joint.me and not story else 0


## How near any of us is.
func gap(at: Vector3) -> float:
	var best := flat(p().where(), at)
	for n in Joint.mates():
		best = minf(best, flat(n.where(), at))
	return best


## One of us sits in it.
func aboard(v: Vehicle) -> bool:
	if p().car == v:
		return true
	for n in Joint.mates():
		if n.car == v:
			return true
	return false


## The police are after one of us who is right here.
func chased() -> bool:
	if Game.wanted > 0:
		return true
	for n in Joint.mates():
		if n.wanted > 0 and flat(n.where(), p().where()) < 90.0:
			return true
	return false


## Those who have to be dealt with turn to whoever is nearest to them.
func spread(list: Array) -> void:
	if Joint.me == null or Engine.get_physics_frames() % 45 != 0:
		return
	for n: Variant in list:
		if not is_instance_valid(n) or n.ghost or n.state != Npc.S.FIGHT or n.grabbed():
			continue
		var own := flat(n.global_position, p().where()) + (0.0 if p().car == null else 12.0)
		for q in Joint.mates():
			if q.car == null and not q.down and flat(n.global_position, q.where()) < own - 3.0:
				var e := Joint.me.net.share.ent(n)
				if e:
					Joint.me.net.share.give(e, q.id, "job")
				break


## A hook let go of a car.
func dropped(_v: Vehicle) -> void:
	pass


func bar() -> Array:
	return []


## Nothing stays behind: no marker, no clock, no people, no cars and no goods.
func quit() -> void:
	if over:
		return
	over = true
	m.clock = -1.0
	m._objective("", Vector3.INF)
	var h := Game.world.player.haul
	for n: Variant in people:
		if is_instance_valid(n):
			n.keep = false
			n.pinned = false
			n.remove_meta("job")
			if n.role == "mate":
				n.role = "ped"
	for v: Variant in cars:
		if is_instance_valid(v) and v != Game.world.traffic.tow:
			v.keep = false
			v.target_car = false
			v.remove_meta("job")
			if v.has_meta("grab"):
				v.remove_meta("grab")
			if v.ai is Runner:
				v.ai.queue_free()
				v.ai = null
				v.hold()
			if not v.is_player and not v.hitched:
				m._fade_out(v)
			elif not story:
				Game.world.traffic.leave(v)
	for b: Variant in bits:
		if is_instance_valid(b):
			if b is Junk:
				Joint.scrap(b)
				if h.thing == b:
					h.drop()
				if b.body:
					b.body.queue_free()
			b.queue_free()
	bits.clear()


# ---------------------------------------------------------------- helpers

func p() -> Player:
	return Game.world.player


func goal(text: String, at := Vector3.INF) -> void:
	m._objective(text, at + Vector3.UP * 1.5 if at != Vector3.INF else at)


func say(who: String, text: String) -> void:
	m._say([[who, text]])


func tell(text: String) -> void:
	p().prompt = text
	p().prompt_action = ""
	prompted = true


## One press of the key.
func ask(text: String) -> bool:
	if own_key:
		key_at = Engine.get_physics_frames()
	p().prompt = text
	p().prompt_action = "shove"
	prompted = true
	return Input.is_action_just_pressed("shove")


## True once, when the key has been held long enough.
func keep_at(text: String, seconds: float, dt: float) -> bool:
	if own_key:
		key_at = Engine.get_physics_frames()
	p().prompt = text
	p().prompt_action = "shove"
	prompted = true
	if not Input.is_action_pressed("shove"):
		held = 0.0
		return false
	var before := held
	held += dt
	p().progress = held / seconds
	if int(before * 3.0) != int(held * 3.0):
		Sfx.at("lock", p().global_position + Vector3.UP * 0.8, -9.0, randf_range(0.9, 1.4), 4.0)
	if held < seconds:
		return false
	held = 0.0
	p().progress = 0.0
	return true


static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Something heavy comes down here. True when it was part of the job.
func smash(_at: Vector3, _hard: float) -> bool:
	return false


func man(look: Array, role: String, at: Vector3, yaw := 0.0) -> Npc:
	var n := Game.world.crowd.spawn_at(look, role, at + Vector3.UP * 0.1)
	n.keep = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.facing = yaw
	n.rotation.y = yaw
	people.append(n)
	if Net.me:
		n.set_meta("job", Net.me.id)
	return n


func walk_to(n: Npc, at: Vector3, pace := 1.6, near := 0.9) -> bool:
	if not is_instance_valid(n) or n.state not in [Npc.S.WALK, Npc.S.WAIT]:
		return false
	if flat(n.global_position, at) < near:
		n.state = Npc.S.WAIT
		n.timer = 1e9
		return true
	n.state = Npc.S.WALK
	n.pace = pace
	n.goal = Vector3(at.x, n.global_position.y, at.z)
	return false


func face(n: Npc, at: Vector3) -> void:
	var to := at - n.global_position
	n.facing = atan2(-to.x, -to.z)
	n.rotation.y = lerp_angle(n.rotation.y, n.facing, 0.2)


func car(kind_: String, at: Transform3D, color: Color, opts := {}) -> Vehicle:
	var tr := Game.world.traffic
	for v: Vehicle in tr.cars.duplicate():
		if is_instance_valid(v) and not v.keep and not v.is_player and not v.hitched and v.global_position.distance_to(at.origin) < 7.0:
			tr.remove(v)
	var v := tr.spawn(kind_, at.translated(Vector3.UP * 0.05), color, opts)
	v.keep = true
	cars.append(v)
	if Net.me:
		v.set_meta("job", Net.me.id)
	return v


## A car on the road with somebody at the wheel, on its way round these crossings.
func runner(kind_: String, at: Vector3, way: Vector3, color: Color, stops: Array, top: float, opts := {}) -> Vehicle:
	var v := car(kind_, Transform3D(Basis.looking_at(way), at + way.cross(Vector3.UP) * 1.8), color, opts)
	Game.world.crowd.add_driver(v)
	(v.driver as Npc).keep = true
	if Net.me:
		v.driver.set_meta("job", Net.me.id)
	people.append(v.driver)
	v.locked = false
	v.engine_on = true
	v.lights_on = true
	v.audio_on()
	v.make_spray()
	var r := Runner.new()
	r.setup(v, Game.world.police)
	r.top = top
	r.stops.assign(stops)
	v.ai = r
	v.add_child(r)
	return v


## A round of crossings a few streets wide, starting near a place.
static func loop_from(at: Vector3, wide := 2, deep := 2) -> Array:
	var c := City.held(Vector3(City.avenue_x(at.x), 0, City.street_z(at.z)))
	var sx := -1.0 if c.x > 0.0 else 1.0
	var sz := -1.0 if c.z > 0.0 else 1.0
	var out := []
	for q: Vector2 in [Vector2(wide, 0), Vector2(wide, deep), Vector2(0, deep), Vector2(0, 0)]:
		out.append(c + Vector3(q.x * sx * City.PX, 0, q.y * sz * City.PZ))
	return out


## People on the pavement, or officers, who can see a place.
func eyes_on(at: Vector3, reach := 26.0) -> int:
	var w := Game.world
	var n := 0
	for q in w.crowd.npcs:
		if is_instance_valid(q) and q.role in ["ped", "cop"] and q.state in [Npc.S.WALK, Npc.S.WAIT, Npc.S.FLEE, Npc.S.REPORT, Npc.S.PURSUE] and q not in people and w.crowd.can_see(q, at, reach):
			n += 1
	return n + (1 if w.police.witnesses(at) else 0)


## How hot this kind of work is: 0 fresh, 1 everybody waits for it.
func heat() -> float:
	return 0.0 if story else Crimes.heat(kind)


func alert(level: int) -> void:
	if not story and heat() > 0.6:
		level = mini(3, level + 1)
	if level > Game.wanted:
		m._alert(level)
	Joint.hot(level)


func sound(name_: String, at: Vector3, vol := -3.0, far := 110.0) -> Node3D:
	var n := Node3D.new()
	Game.world.add_child(n)
	n.global_position = at
	Sfx.loop3d(name_, n, vol, 9.0, far)
	bits.append(n)
	return n


## A place to bring something: one of the yards and lots, at a fair distance.
func place_away(from_: Vector3, lo: float, hi: float) -> Vector3:
	var list := []
	var c := City.cell_of(from_)
	for x in range(c.x - 4, c.x + 5):
		for z in range(c.y - 5, c.y + 6):
			var k := Vector2i(x, z)
			if City.by_hand(k) or absi(x) > City.EDGE or absi(z) > City.EDGE:
				continue
			var at := City.cell_pos(k) + Vector3(randf_range(-30, 30), 0, 37.2 * [-1.0, 1.0].pick_random())
			if City.inside(at, 10.0) and flat(at, from_) > lo and flat(at, from_) < hi:
				list.append(at)
	return list.pick_random() if not list.is_empty() else from_ + Vector3(0, 0, -City.PZ * signf(from_.z + 0.1) * 2.0)


## Now and then the boat really is a boat: in through the gate, and nobody asks.
func or_pier(at: Vector3, chance: float) -> Vector3:
	if Docks.me == null or not Docks.me.open() or randf() > chance:
		return at
	Docks.data().entry = Docks.data().no
	return Waterfront.DROP


static func where(at: Vector3) -> String:
	return Jobs.where(at)
