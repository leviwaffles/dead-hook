class_name CrimeSmuggle extends Crime
## A smuggling run: load the marked goods, cross town past the police, unload. Pay grows with the load and with the checkpoints on the way.
const SIZES := [{"name": "car trunk", "n": 3, "pay": 170, "fits": 3}, {"name": "van", "n": 7, "pay": 330, "fits": 7}, {"name": "box truck", "n": 13, "pay": 560, "fits": 13}]
const WHAT := [["cardboard_box_01", "marked box", Color(0.85, 0.16, 0.08)], ["plastic_crate_01", "marked crate", Color(0.95, 0.72, 0.10)], ["trashbag", "marked bag", Color(0.10, 0.55, 0.85)], ["wooden_crate_01", "marked crate", Color(0.80, 0.12, 0.35)], ["cardboard_box_01", "marked parcel", Color(0.20, 0.75, 0.35)]]
var size := 0
var to := Vector3.INF
var goods: Array = []
var posts := 0
var worst := 100.0
var asked := false


func start() -> void:
	size = o.get("size", randi() % 3)
	home = o.at
	var w: Array = WHAT[randi() % (3 if size == 0 else WHAT.size())]
	var s: Dictionary = SIZES[size]
	var out: Vector3 = o.get("out", Vector3(0, 0, 1))
	var side := out.cross(Vector3.UP)
	for i: int in s.n:
		var j := Junk.make(w[0], (o.at as Vector3) + side * (1.6 + (i / 2 % 5) * 0.8) + out * (i / 10) * 0.8 + Vector3.UP * (0.02 + (i % 2) * float(Junk.KINDS[w[0]].size.y) * 1.25), 0.1 * (i % 3), w[1], w[2])
		j.goods = "crime"
		j.hot = true
		j.release(Vector3.ZERO, Vector3.ZERO, false)
		goods.append(j)
	bits.append_array(goods)
	to = o.get("to", or_pier(place_away(o.at, 300.0, 620.0), 0.35))
	go("load")
	Game.say("Loader", "%d pieces to %s. Don't open them, don't lose them, don't show them to a cop." % [s.n, where(to)], 5.0)


func _in(v: Variant) -> int:
	return goods.filter(func(j: Variant) -> bool: return is_instance_valid(j) and j.lies_in is Vehicle and (v == null or j.lies_in == v)).size()


func work(dt: float) -> void:
	var left := goods.filter(func(j: Variant) -> bool: return is_instance_valid(j))
	match stage:
		"load":
			var n := _in(null)
			var near := Vector3.INF
			for j: Junk in left:
				if j.lies_in == null and j != p().haul.thing and flat(j.global_position, p().where()) < flat(near, p().where()):
					near = j.global_position
			goal("Load the goods in a %s (%d of %d)" % [SIZES[size].name, n, goods.size()], near)
			var off := Joint.extra() > 0 and left.any(func(j: Junk) -> bool: return j.lies_in is Vehicle and flat(j.lies_in.global_position, home) > 40.0 and j.lies_in.driver != null)
			if n == goods.size() or off or (n > 0 and p().car and _in(p().car) > 0 and flat(p().where(), home) > 40.0):
				posts = _posts()
				go("drive")
		"drive":
			home = p().where()
			var v := p().car
			if v:
				if v.hp < worst:
					worst = v.hp
			var near := gap(to) < 26.0
			goal(("Unload them here (%d left)" % _far()) if near else "Bring the goods to %s" % where(to), to)
			if chased() and near:
				goal("Lose the police first")
				return
			if _in(null) == 0 and _here() == 0:
				away += dt * 2.0
				if away > 24.0:
					fail("There's nothing left to deliver")
			if near and _here() > 0 and _in(null) == 0 and p().haul.thing not in goods and not left.any(func(j: Junk) -> bool: return Loads.taken(j)):
				var got := _here()
				var share := float(got) / goods.size()
				win(roundi((float(SIZES[size].pay) + posts * 60.0) * share * clampf(worst / 80.0, 0.5, 1.0)), "%d of %d arrived." % [got, goods.size()])


func _here() -> int:
	return goods.filter(func(j: Variant) -> bool: return is_instance_valid(j) and j.lies_in == null and j != p().haul.thing and not Loads.taken(j) and flat(j.global_position, to) < 16.0).size()


func _far() -> int:
	return _in(null) + (1 if p().haul.thing in goods else 0)


## Checkpoints on the straight way there. There is always another street.
func _posts() -> int:
	var u := Game.world.police
	var near := u.checks.filter(func(c: Variant) -> bool: return is_instance_valid(c) and not c.spent).size()
	var n := [1, 1, 2][size] as int
	for i in n:
		var at := p().where().lerp(to, (i + 1.0) / (n + 1.0))
		var ew := absf(to.x - at.x) > absf(to.z - at.z)
		var q := Police.street_spot(at, ew)
		var way := Vector3(signf(to.x - home.x), 0, 0) if ew else Vector3(0, 0, signf(to.z - home.z))
		if way == Vector3.ZERO or flat(q, p().where()) < 110.0 or City.by_hand(City.cell_of(q)) or not City.inside(q, -20.0):
			continue
		if near + i < 4:
			var c := u.place_check(q, way)
			c.seen = false
	return n
