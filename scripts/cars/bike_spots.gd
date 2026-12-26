class_name BikeSpots extends Node
## Motorcycles about town in Free Roam: at the kerb, in the alleys, outside the bar, and now and then one in traffic.
## They come on top of the cars and never take a car's place.
const NEAR := 105.0
const FAR := 150.0
const KINDS := {"scooter": 9, "courier": 7, "cruiser": 4, "sport": 3}
const PAINT := {"scooter": [Color(0.42, 0.60, 0.52), Color(0.62, 0.55, 0.38), Color(0.40, 0.05, 0.03), Color(0.30, 0.42, 0.55)], "courier": [Color(0.55, 0.30, 0.02), Color(0.03, 0.10, 0.30), Color(0.30, 0.02, 0.02), Color(0.03, 0.03, 0.035)],
	"cruiser": [Color(0.02, 0.02, 0.022), Color(0.20, 0.01, 0.015), Color(0.02, 0.05, 0.10), Color(0.24, 0.16, 0.05)], "sport": [Color(0.45, 0.02, 0.015), Color(0.02, 0.06, 0.30), Color(0.02, 0.02, 0.025), Color(0.45, 0.42, 0.40)], "policebike": [Color(0.62, 0.62, 0.60)]}
const BAR := Vector3(29.6, 0.16, 33.3)              # outside The Rookery
var tr: Traffic
var put := {}                              # place -> the bike there, or null once it is taken
var clock := 1.0
var next := 40.0
var booked := {}                           # places the computer in the office has named: id -> like Traffic's
var fresh := {}                            # being put down this moment
var salt := 0                              # the same every evening: a mark on the map has to stay true
static var me: BikeSpots


func _init(t: Traffic) -> void:
	tr = t
	me = self
	salt = int(Hideout.data().get("bikes", 0))
	if salt == 0:
		salt = randi_range(1, 99999) if not Settings.user_args.has("test") else 7
		Hideout.data()["bikes"] = salt
	if Net.me and Net.me.world.has("bikes"):
		salt = int(Net.me.world.bikes)


func _exit_tree() -> void:
	if me == self:
		me = null


## Where motorcycles of a kind stand, the nearest first.
func places(kind: String) -> Array:
	var out := []
	for x in range(-City.EDGE, City.EDGE + 1):
		for z in range(-City.EDGE, City.EDGE + 1):
			for e: Array in _in_block(Vector2i(x, z)):
				if e[2] == kind and put.get(e[0], e) != null and City.inside((e[1] as Transform3D).origin, 3.0):
					out.append(_book(e))
	var pp := Game.player_pos()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(pp) < b.at.distance_squared_to(pp))
	return out.slice(0, 7)


func _book(e: Array) -> Dictionary:
	if not booked.has(e[0]):
		booked[e[0]] = {"id": e[0], "k": Vector2i(e[0].x, e[0].y), "i": e[0].z, "kind": e[2], "at": (e[1] as Transform3D).origin, "t": e[1], "mark": false}
	return booked[e[0]]


## A mark from last time.
func remember(id: Vector3i, kind: String) -> void:
	for e: Array in _in_block(Vector2i(id.x, id.y)):
		if e[0] == id and e[2] == kind:
			_book(e).mark = true


static func paint(kind: String, r: RandomNumberGenerator) -> Color:
	var all: Array = PAINT[kind]
	return all[r.randi() % all.size()]


## Places in one block: k is the block, the rest is worked out from its number, so they are the same every time.
func _in_block(k: Vector2i) -> Array:
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = hash(k) + salt * 31 + 4099
	var c := City.cell_pos(k)
	for i in 3:
		if r.randf() < 0.42:
			continue
		var side := 1.0 if r.randf() < 0.5 else -1.0
		var along := r.randf_range(-46.0, 46.0)
		var at: Vector3
		var yaw: float
		if r.randf() < 0.6: # on the pavement by the kerb, nose to the road
			at = c + Vector3(along, 0.16, side * 33.0)
			yaw = (PI if side > 0.0 else 0.0) + r.randf_range(-0.5, 0.5)
		else:
			at = c + Vector3(side * 59.0, 0.16, clampf(along * 0.5, -24.0, 24.0))
			yaw = (-PI * 0.5 if side > 0.0 else PI * 0.5) + r.randf_range(-0.5, 0.5)
		out.append([Vector3i(k.x, k.y, i), Transform3D(Basis(Vector3.UP, yaw), at), _kind(r), r.randi()])
	return out


static func _kind(r: RandomNumberGenerator) -> String:
	var sum := 0
	for q: String in KINDS:
		sum += KINDS[q]
	var pick := r.randi() % sum
	for q: String in KINDS:
		pick -= KINDS[q]
		if pick < 0:
			return q
	return "scooter"


func _process(dt: float) -> void:
	clock -= dt
	if clock > 0.0 or not Game.playing() or Game.world == null or not Game.world.mission.roaming():
		return
	clock = 0.6
	var pp := Game.player_pos()
	if pp.y < -4.0:
		return
	for id: Vector3i in put.keys():
		var v: Variant = put[id]
		if v == null:
			continue
		if not is_instance_valid(v) or v.stolen or v.is_player or v.hitched:
			put[id] = null # somebody has it: the place stays empty
		elif v.global_position.distance_to(pp) > FAR and not (v.has_meta("ent") and Share.minds(v, FAR)):
			tr.remove(v)
			put.erase(id)
	var c := City.cell_of(pp)
	for x in range(c.x - 1, c.x + 2):
		for z in range(c.y - 2, c.y + 3):
			for e: Array in _in_block(Vector2i(x, z)):
				if put.has(e[0]) or (e[1] as Transform3D).origin.distance_to(pp) > NEAR or not City.inside((e[1] as Transform3D).origin, 3.0):
					continue
				_place(e)
				return # one at a time
	if not put.has(Vector3i(0, 0, 90)) and BAR.distance_to(pp) < NEAR:
		_place([Vector3i(0, 0, 90), Transform3D(Basis(Vector3.UP, 2.7), BAR), "cruiser", 5 + salt])
		return
	next -= 0.6
	if next <= 0.0:
		next = randf_range(45.0, 110.0)
		_in_traffic(pp)


func _place(e: Array) -> void:
	put[e[0]] = null
	fresh.clear()
	var t: Transform3D = e[1]
	var ss := tr.get_world_3d().direct_space_state
	var floor_ := ss.intersect_ray(PhysicsRayQueryParameters3D.create(t.origin + Vector3.UP * 1.2, t.origin + Vector3.DOWN * 1.5, 1))
	if floor_.is_empty() or floor_.position.y > 0.6:
		return
	t.origin.y = floor_.position.y + 0.03
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.1, 0.9, 2.4)
	q.shape = b
	q.transform = t.translated(Vector3.UP * 0.75)
	q.collision_mask = 1 | 2
	if not ss.intersect_shape(q, 1).is_empty():
		return
	var r := RandomNumberGenerator.new()
	r.seed = e[3]
	var v := tr.spawn(e[2], t, paint(e[2], r), {"age": r.randf_range(0.05, 0.8), "seed": 40000 + r.randi() % 20000})
	v.has_alarm = false
	v.set_meta("spot", e[0])
	put[e[0]] = v
	fresh[e[0]] = true


## One on the road, ridden by somebody, well away from where he looks.
func _in_traffic(pp: Vector3) -> void:
	if not Share.leads():
		return
	if tr.cars.any(func(v: Variant) -> bool: return is_instance_valid(v) and v is Bike and v.ai is TrafficDriver):
		return
	for tries in 6:
		var ew := randf() < 0.55
		var off := randf_range(85.0, 150.0) * (1.0 if randf() < 0.5 else -1.0)
		var c := Vector3(pp.x + off, 0, City.street_z(pp.z)) if ew else Vector3(City.avenue_x(pp.x), 0, pp.z + off)
		var along := c.x - City.avenue_x(c.x) if ew else c.z - City.street_z(c.z)
		if absf(along) < 18.0:
			continue
		var h := Vector3(-signf(off), 0, 0) if ew else Vector3(0, 0, -signf(off))
		var at := c + h.cross(Vector3.UP) * 1.8 + Vector3.UP * 0.05
		if not City.inside(at) or Game.world.police._open(pp, at) or tr.cars.any(func(v: Variant) -> bool: return is_instance_valid(v) and v.global_position.distance_to(at) < 14.0):
			continue
		var r := RandomNumberGenerator.new()
		r.randomize()
		var kind := _kind(r)
		var v := tr.spawn(kind, Transform3D(Basis.looking_at(h), at), paint(kind, r), {"age": r.randf_range(0.1, 0.7)})
		v.ai = TrafficDriver.new()
		v.ai.setup(v, tr, h)
		v.add_child(v.ai)
		v.engine_on = true
		v.lights_on = true
		return
