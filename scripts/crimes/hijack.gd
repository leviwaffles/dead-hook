class_name CrimeHijack extends Crime
## Truck hijacking: snatch a moving truck, or stop it and pull the driver out. Open it somewhere quiet, find out what it is, and sell the load.
## Options: at (where it comes past), truck, color, stops, cargo, to (where the load goes), limit (seconds for fish).
const LOADS := {
	"stereos": {"name": "stereos", "id": "cardboard_box_01", "worth": 1.0, "say": "Stereos. Hello, stereos."},
	"coats": {"name": "winter coats", "id": "trashbag", "worth": 0.9, "say": "Coats. In all this rain. Fine."},
	"cigarettes": {"name": "cigarettes", "id": "cardboard_box_01", "worth": 1.2, "say": "Cigarettes. Wall to wall."},
	"fish": {"name": "fish", "id": "fish", "worth": 0.55, "say": "Fish. It's fish."},
	"sleeper": {"name": "mattresses", "id": "", "worth": 0.7, "say": "Mattresses. And... good morning."},
	"records": {"name": "records", "id": "plastic_crate_01", "worth": 0.8, "say": "Records. All of them polka."},
}
const TRUCKS := ["boxtruck", "step", "van", "freight"]
var truck: Vehicle
var met := false                          # it has been on the road: when it is gone now, it is gone
var load_ := ""
var to := Vector3.INF
var clock := -1.0
var goods: Array = []
var sleeper: Npc
var lost := 0.0
var last := {}


func start() -> void:
	load_ = o.get("cargo", LOADS.keys()[randi() % LOADS.size()])
	home = o.at
	go("find")


func work(dt: float) -> void:
	if not met:
		goal("Find the %s near %s" % [o.get("name", "truck"), where(o.at)], o.at)
		if flat(p().where(), o.at) < 150.0:
			var stops: Array = o.get("stops", [])
			if stops.is_empty():
				stops = loop_from(o.at)
			else:
				stops = stops.map(func(c: Variant) -> Vector3: return Tasks._crossing(c))
			var at := City.held(Vector3(City.PX * roundf(o.at.x / City.PX), 0, City.street_z(o.at.z)))
			truck = runner(o.get("truck", TRUCKS.pick_random()), at, Vector3(signf(stops[0].x - at.x) if absf(stops[0].x - at.x) > 1.0 else 1.0, 0, 0), o.get("color", Color(0.42, 0.42, 0.40)), stops, o.get("top", 8.5), {"age": 0.4})
			truck.set_meta("grab", true)
			truck.target_car = true
			met = true
			o.route = stops
		return
	if not is_instance_valid(truck):
		fail("THE TRUCK IS GONE" if story else "The truck is gone")
		return
	if truck.hp <= 0.0:
		fail("THE LOAD IS ALL OVER THE STREET" if story else "The load is all over the street")
		return
	var tow := Game.world.traffic.tow
	var mine: bool = tow.hitch.load == truck or aboard(truck)
	home = truck.global_position if stage == "find" else p().where()
	match stage:
		"find":
			goal(o.get("text", "Take the truck. Snatch it, or stop it and pull the driver out"), truck.global_position)
			if truck.ai is Runner and truck.ai.arrived and truck.hp > 48.0:
				truck.ai.arrived = false
				truck.ai.stops.assign(o.route)
			var off := flat(truck.global_position, p().where())
			if off > (290.0 if gap(truck.global_position) < 70.0 else 230.0):
				lost += dt
				if lost > 12.0:
					fail("HE GOT AWAY" if story else "The truck got away")
					return
			else:
				lost = 0.0
			if tow.hitch.load == truck and tow.hitch.state == TowHitch.S.HELD or (p().car == truck and p().state == Player.State.CAR) or (truck.driver is Nick and aboard(truck)):
				truck.stolen = true
				truck.target_car = false
				alert(o.get("wanted", 1))
				if o.has("taken_say"):
					m._say(o.taken_say)
				go("quiet")
		"quiet":
			if not mine and p().car != null:
				goal("Get back to the truck", truck.global_position)
				return
			if chased():
				goal("Lose the police first")
				return
			var still := truck.linear_velocity.length() < 0.7
			var many := eyes_on(truck.global_position, 22.0)
			goal("Stop somewhere quiet and open it" if many > 0 or not still else "Get out and open the back", truck.global_position if p().car == null else Vector3.INF)
			if still and not aboard(truck) and lend("open", "Open the back", truck.to_global(Vector3(0, 0, float(truck.d.length) * 0.5 + 0.6)), 2.0):
				for q: String in truck.visual.doors().names(["trunk", "hatch", "gate", "roll"]):
					truck.visual.doors().swing(q, true)
				_reveal()
				return
			if still and p().car == null and Sleepers.lid_up(truck):
				if many > 1:
					Game.crime(0.4, truck.global_position)
				_reveal()
		"sell":
			_selling(dt, mine)


func _reveal() -> void:
	var l: Dictionary = LOADS[load_]
	m._say(o.get("reveal", [["NICK", l.say]]))
	if load_ == "sleeper":
		sleeper = man(["worker", {}], "ped", truck.global_position)
		Game.world.mission.tasks._out_cold(sleeper, truck.global_position)
		Game.world.mission.tasks._put(sleeper, truck, "back")
		sleeper.courage = randf()
		sleeper.out_for = 4.0
		sleeper.pinned = false
	else:
		for i in 6:
			var j: Junk
			if l.id == "fish":
				j = Junk.treasure("fish", "crate of fish", truck.global_position)
			else:
				j = Junk.make(l.id, truck.global_position, 0.0, l.name)
			j.goods = "crime"
			j.hot = true
			if Game.world.mission.tasks._stow(j, truck, "back"):
				goods.append(j)
			else:
				j.queue_free()
		bits.append_array(goods)
	to = o.get("to", Vector3.INF)
	if to == Vector3.INF:
		to = or_pier(place_away(truck.global_position, 220.0, 520.0), 0.3)
	if load_ == "fish":
		clock = o.get("limit", 150.0)
	go("sell")


func _selling(dt: float, mine: bool) -> void:
	if clock > 0.0:
		clock -= dt
		m.clock = clock
		if clock <= 0.0:
			fail("YOU CAN SMELL IT FROM HERE" if story else "Too late. You can smell it from here")
			return
	if not mine and (p().car != null or flat(truck.global_position, to) > 14.0):
		goal("Get back to the truck", truck.global_position)
		return
	if chased():
		goal("Lose the police first")
		return
	goal(o.get("sell_text", "Bring the %s to %s" % [LOADS[load_].name, where(to)]), to)
	if flat(truck.global_position, to) < 12.0 and truck.linear_velocity.length() < 1.5:
		var tow := Game.world.traffic.tow
		if p().car == truck:
			tell("Get out and leave it")
			if story:
				win(0, "")
		elif tow.hitch.load == truck:
			if ask("Let the truck down") or story:
				tow.hitch.release()
		if tow.hitch.load != truck and not aboard(truck):
			var kept := 1.0 if goods.is_empty() else goods.filter(func(j: Variant) -> bool: return is_instance_valid(j) and j.lies_in == truck).size() / float(goods.size())
			win(roundi(880.0 * float(LOADS[load_].worth) * clampf(truck.hp / 85.0, 0.3, 1.0) * maxf(0.2, kept)), "They take the %s." % LOADS[load_].name)
