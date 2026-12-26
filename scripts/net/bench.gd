class_name Bench extends Node
## Two on the same car. What one takes off is off for everybody, and one piece goes to one of them. Who finishes first leaves the rest to the others.
static var me: Bench
var net: Net
var at := {}                     # car -> {who: when he last said so}
var beat := 0


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	net.told.connect(_told)
	net.left.connect(func(who: int) -> void: for q: Dictionary in at.values(): q.erase(who))


func _mine() -> CrimeChop:
	var c := Game.world.mission.crimes.active if Game.world and Game.world.mission and Game.world.mission.crimes else null
	return c as CrimeChop if c is CrimeChop else null


func _physics_process(_dt: float) -> void:
	beat += 1
	if beat % 30 != 0:
		return
	var c := _mine()
	if c and is_instance_valid(c.v):
		net.tell(0, "strip on", [net.share.ref_of(c.v)])


## Who else is taking this one apart now, or nobody.
static func others(v: Vehicle) -> Array:
	if me == null or not is_instance_valid(v):
		return []
	var q: Dictionary = me.at.get(me.net.share.ref_of(v), {})
	return q.keys().filter(func(who: int) -> bool: return Net.now() - float(q[who]) < 1800.0)


## A car in reach that somebody else has begun with.
static func open_to(p: Player) -> Vehicle:
	if me == null:
		return null
	for ref: int in me.at:
		var v := me.net.share.holder(ref) as Vehicle
		if is_instance_valid(v) and v.global_position.distance_to(p.global_position) < 6.0 and Haul.same_floor(p.global_position, v.global_position) and not others(v).is_empty():
			return v
	return null


static func off(v: Vehicle, k: String, how: String) -> void:
	if me:
		me.net.tell(0, "strip off", [me.net.share.ref_of(v), k, how])


## Leaves the car: true when somebody goes on with it.
static func leave(v: Vehicle, empty := false) -> bool:
	if me == null:
		return false
	me.net.tell(0, "strip done", [me.net.share.ref_of(v), empty])
	return not others(v).is_empty()


## The rest of it goes away, which only the PC that has it can do.
static func send(v: Vehicle) -> bool:
	if me == null or not v.ghost:
		return false
	var e := me.net.share.ent(v)
	if e:
		me.net.tell(e.owner, "strip send", [e.id])
	return true


func _told(from: int, what: String, a: Array) -> void:
	if not what.begins_with("strip "):
		return
	var v := net.share.holder(a[0]) as Vehicle
	match what:
		"strip on":
			if not at.has(a[0]):
				at[a[0]] = {}
			at[a[0]][from] = Net.now()
		"strip done":
			at.get(a[0], {}).erase(from)
			var c := _mine()
			if v and not v.ghost and (c == null or c.v != v):
				v.locked = v.locked or not (v.get_meta("off", []) as Array).is_empty()
				if a[1] and others(v).is_empty() and not v.has_meta("paid"): # we both thought the other was still at it
					CrimeChop.send(v)
		"strip send":
			if v and not v.ghost and others(v).is_empty() and not v.has_meta("paid"):
				CrimeChop.send(v)
		"strip off":
			if v == null:
				return
			var out: Array = v.get_meta("out", [])
			var gone: Array = v.get_meta("off", [])
			if a[2] == "off":
				if a[1] not in gone:
					CrimeChop.bare(v, gone + [a[1]])
				out.erase(a[1])
				v.set_meta("out", out)
				return
			if a[1] in out or a[1] in gone: # both had the last screw out: the lower number has it
				var c := _mine()
				if from < net.id and c and c.v == v:
					c.lose(a[1])
				return
			for e: Dictionary in CrimeChop.everything(v):
				if CrimeChop.key(e) == a[1]:
					CrimeChop.hide(v, e)
			v.set_meta("out", out + [a[1]])
