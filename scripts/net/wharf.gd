class_name Wharf extends Node
## The pier with several about: one ship, one container, one crane and one watchman for all of them. The clock is the host's. The people there are
## worked out by whoever came first. The crane belongs to whoever sits in it or sent the crane man, and the others see it move.
## The weather is in here too, because everybody stands in the same rain.
static var me: Wharf
var net: Net
var boss := 0                    # who works out the people of the pier
var heard := 0.0
var idle := 0.0
var alive := 0                   # how many are in the container, as the boss sees it
var who_cranes := 0              # who has the crane now, if somebody else
var crane := {}                  # how he says it stands
var crane_t := 0.0
var mine_ := false               # whether I had it a moment ago
var beat := 0
var cars := 0
var sky := ""
var first := true


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	net.told.connect(_told)
	net.left.connect(_left)


## Whether the people of the pier are this one's business.
static func runs() -> bool:
	return me == null or me.boss == me.net.id


## Sends something to be done to whoever minds the pier. True when it isn't this PC.
static func pass_on(what: String) -> bool:
	if me == null or me.boss == 0 or me.boss == me.net.id:
		return false
	me.net.tell(me.boss, "pier do", [what])
	return true


## The name of whoever has the crane, or nothing.
static func at_crane() -> String:
	if me == null or me.who_cranes == 0:
		return ""
	return "The crane man" if me.crane.get("job", false) else Lobby.me.name_of(me.who_cranes)


## Twice a second from the pier itself.
func mind(d: Docks) -> void:
	_match(d)
	if boss == net.id:
		if not d.active:
			boss = 0
			net.tell(0, "pier", [[]])
			return
		alive = d.inside(d.mine).size() if is_instance_valid(d.mine) else 0
		net.tell(0, "pier", [[_id(d.folk.get("gate")), _id(d.folk.get("clerk")), d.guards.map(_id), d.thieves.map(_id), alive]])
		var b: Dictionary = Docks.data().box
		if not b.is_empty() and b.cars.size() > int(b.size) and is_instance_valid(d.mine): # two drove in at the same moment
			d.unload()
		return
	if boss != 0 and Net.now() - heard > 3000.0:
		boss = 0
	if not d.active or boss != 0:
		idle = 0.0
		return
	idle += 0.5
	var all := net.cards.keys()
	all.sort()
	if idle > 0.6 + 0.5 * all.find(net.id):
		boss = net.id
		idle = 0.0
		d.people()


func _id(n: Variant) -> int:
	var e: Ent = net.share.ent(n) if is_instance_valid(n) else null
	return e.id if e else 0


func _man(id: Variant) -> Variant:
	var e: Ent = net.share.ents.get(id)
	return e.node if e and is_instance_valid(e.node) else null


## The container here is as it says in the book.
func _match(d: Docks) -> void:
	if not d.open():
		return
	var b: Dictionary = Docks.data().box
	if b.is_empty():
		if is_instance_valid(d.mine) and not net.hosting:
			d.cast_off(Docks.data().clock <= 1.0)
		return
	if not is_instance_valid(d.mine):
		d._put_box(b)
		cars = b.cars.hash()
		return
	if b.cars.hash() != cars:
		cars = b.cars.hash()
		d.mine.show_cars(b.cars)
	if Crane.me.load != d.mine and not Crane.me.falling.has(d.mine) and who_cranes == 0 and d.mine.global_position.distance_to(b.at) > 0.3:
		d.mine.global_position = b.at


# ---------------------------------------------------------------- the crane

func _physics_process(_dt: float) -> void:
	beat += 1
	if beat % 30 == 0:
		_rain()
	var c := Crane.me
	if c == null or not is_instance_valid(c) or Docks.me == null or not Docks.me.open():
		return
	_things()
	if who_cranes != 0:
		if Net.now() - crane_t > 6000.0:
			_free()
		return
	var on := c.seated or not c.job.is_empty() or c.load != null or c.speed.length() > 0.05
	if on and beat % 5 == 0 or on != mine_:
		var w := [c.at(), c.speed, _ref(c.load), not c.seated, on]
		if on == mine_ and beat % 60 != 0:
			net.fling(0, "crane", w)
		else:
			net.tell(0, "crane", w)
	mine_ = on


## What hangs on it, in a way the others understand.
func _ref(n: Variant) -> Variant:
	if not is_instance_valid(n):
		return null
	if n is Vehicle:
		return _id(n)
	return str(n.get_meta("key", "")) if n != Docks.me.mine else "mine"


func _thing(r: Variant) -> Node3D:
	if r is int:
		return _man(r)
	if r is String:
		if r == "mine":
			return Docks.me.mine if is_instance_valid(Docks.me.mine) else null
		for b: Variant in Docks.me.boxes:
			if is_instance_valid(b) and str(b.get_meta("key", "")) == r:
				return b
	return null


## Every step on the others' PCs. True when somebody else moves it.
func show(c: Crane, dt: float) -> bool:
	if who_cranes == 0 or crane.is_empty():
		return false
	var goal: Vector3 = crane.at + crane.v * clampf((Net.now() - crane_t) * 0.001, 0.0, 0.3)
	var a := c.at()
	c.speed = crane.v
	c.set_at(goal if a.distance_to(goal) > 12.0 else a.lerp(goal, 1.0 - exp(-dt * 9.0)))
	var l := _thing(crane.load)
	if l is Vehicle:
		l = null # it goes where its owner says
	if l != c.load:
		if is_instance_valid(c.load) and c.load is Docks.Box:
			c.falling[c.load] = 0.0
		c.load = l
		if l:
			c.falling.erase(l)
	return true


func _free() -> void:
	var c := Crane.me
	who_cranes = 0
	crane = {}
	if c == null or not is_instance_valid(c):
		return
	c.speed = Vector3.ZERO
	if is_instance_valid(c.load):
		c.let_go()
	c.load = null


## Containers of a job: the others get to see them as well.
func _things() -> void:
	if beat % 15 != 0:
		return
	for b: Variant in Docks.me.boxes:
		if is_instance_valid(b) and b != Docks.me.mine and not b.has_meta("key"):
			b.set_meta("key", "x%d" % randi())
			b.set_meta("own", true)
	for b: Variant in Docks.me.boxes:
		if is_instance_valid(b) and b.has_meta("own") and beat % 60 == 0:
			net.tell(0, "box", [b.get_meta("key"), b.rack, b.global_position, b.shut])
	for b: Variant in Docks.me.boxes.duplicate():
		if is_instance_valid(b) and b.has_meta("lent") and Net.now() - float(b.get_meta("lent")) > 5000.0:
			Docks.me.boxes.erase(b)
			b.queue_free()


## It has come down somewhere, at this speed: whoever stood there has to get out of the way on his own PC.
static func landed(n: Docks.Box, v: float) -> void:
	if me and me.who_cranes == 0:
		me.net.tell(0, "box down", [me._ref(n), n.global_position, v])


# ---------------------------------------------------------------- the rain

func _rain() -> void:
	var w := Game.world.weather if Game.world else null
	if w == null or not net.hosting:
		return
	if w.kind != sky or beat % 300 == 0:
		sky = w.kind
		net.tell(0, "sky", [sky])


func _left(who: int) -> void:
	if boss == who:
		boss = 0
		if Docks.me and is_instance_valid(Docks.me):
			Docks.me.send_home() # they are the host's now; whoever minds the pier next puts his own there
	if who_cranes == who:
		_free()


func _told(from: int, what: String, a: Array) -> void:
	if what == "sky" and from == 1 and Game.world and Game.world.weather:
		if Game.world.weather.kind != a[0] and Weather.KINDS.has(a[0]):
			Game.world.weather.set_kind(a[0], first)
		first = false
		return
	var d := Docks.me
	if d == null or not is_instance_valid(d) or not d.is_inside_tree():
		return
	match what:
		"pier":
			var l: Array = a[0]
			if l.is_empty():
				if boss == from:
					boss = 0
				return
			if boss == net.id:
				if from > net.id:
					return
				d.send_home()
			boss = from
			heard = Net.now()
			d.folk = {"gate": _man(l[0]), "clerk": _man(l[1])}
			d.guards = l[2].map(_man).filter(func(n: Variant) -> bool: return n != null)
			d.thieves = l[3].map(_man).filter(func(n: Variant) -> bool: return n != null)
			alive = l[4]
		"pier do":
			match a[0]:
				"customs": d._customs()
				"thieves": d._thieves()
				"aboard": d.load_up()
		"pier hit":
			d.caught()
		"pier arm":
			d.set_meta("broken", true)
		"crane":
			if not a[4]:
				if who_cranes == from:
					crane.at = a[0]
					Crane.me.set_at(a[0])
					_free()
				return
			if mine_ and net.id < from: # both sat down in the same moment: the lower number keeps it
				return
			if mine_ and Crane.me.seated:
				Crane.me.leave(Game.world.player)
				Crane.me.job = {}
				mine_ = false
			who_cranes = from
			crane = {"at": a[0], "v": a[1], "load": a[2], "job": a[3]}
			crane_t = Net.now()
		"box":
			var b := _thing(a[0])
			if b == null:
				b = Docks.Box.new(a[1], 1)
				b.set_meta("key", a[0])
				d.add_child(b)
				b.global_position = a[2]
				d.boxes.append(b)
			(b as Docks.Box).shut = a[3]
			(b as Docks.Box)._pose()
			b.set_meta("lent", Net.now())
			if Crane.me.load != b and not Crane.me.falling.has(b) and who_cranes == 0:
				b.global_position = a[2]
		"box down":
			var b := _thing(a[0])
			if b is Docks.Box:
				Crane.me.falling.erase(b)
				if Crane.me.load == b:
					Crane.me.load = null
				b.global_position = a[1]
				Crane.me.felt(b, a[2])
