class_name Word extends Node
## What the city remembers: drivers and people on the pavement know the tow truck once it has done enough harm, and Costa sends men after night 6.
const AFTER := 7                 # Costa's men come once this night is open
const TRUCE := [14, 26]          # from this night open until that one, Nick works for him and nobody comes
var m: Mission
var look_cd := 2.0
var talk_cd := 45.0             # until somebody may say something about the truck again
var call_cd := 60.0
var crew_cd := 0.0
var crew: Hunter
var sent := false


func _init(mission: Mission) -> void:
	m = mission
	crew_cd = randf_range(110.0, 200.0)


func _physics_process(dt: float) -> void:
	if not Game.playing() or Game.player() == null:
		return
	look_cd -= dt
	call_cd -= dt
	talk_cd -= dt
	if look_cd <= 0.0:
		look_cd = 0.6
		_recognise()
		_clothes()
	_costa(dt)


## On foot it is the clothes they know, whoever is in them.
func _clothes() -> void:
	var p := Game.world.player
	if not m.roaming() or p.car or Game.wanted > 0 or Closet.burnt() < 0.45 or Warehouse.inside(p.global_position) or Garage.inside(p.global_position):
		return
	for n: Npc in Game.world.police.officers():
		var at := n.car.global_position if n.state == Npc.S.DRIVE and n.car else n.global_position
		if at.distance_to(p.global_position) < 20.0 and randf() < Closet.burnt() * 0.5 and Game.world.police.witnesses(p.global_position):
			Game.notice.emit("They know those clothes")
			Game.set_wanted(1)
			return


# ---------------------------------------------------------------- the truck

func _recognise() -> void:
	var p := Game.world.player
	var truck := Game.world.traffic.tow
	if p.car != truck or Save.known < 0.2 or truck.plate > 0 and Save.known < 0.35 or Game.quiet:
		return
	var k := Save.known
	for v: Vehicle in Game.world.traffic.cars:
		if not is_instance_valid(v) or not v.ai is TrafficDriver or v.driver == null or v.has_meta("knows"):
			continue
		var gap := v.global_position.distance_to(truck.global_position)
		if gap > 24.0 or v.to_local(truck.global_position).z > 3.0: # only what is in front of them
			continue
		v.set_meta("knows", true) # each makes up their mind once
		if randf() > k * 0.9:
			continue
		if randf() < 0.4:
			v.honk(1.1)
		var d := v.ai as TrafficDriver
		if k > 0.45: # gets out of the way in a hurry
			d.panic = 6.0
		if talk_cd <= 0.0 and randf() < 0.3 and gap < 18.0:
			talk_cd = randf_range(180.0, 320.0)
			(v.driver as Npc).say("truck")
		if k > 0.7 and randf() < 0.35 and absf(truck.speed) < 6.0 and gap < 14.0:
			(v.driver as Npc).courage = 1.0
			(v.driver as Npc).road_rage()
		return
	if absf(truck.speed) > 14.0:
		return
	for n in Game.world.crowd.npcs:
		if not is_instance_valid(n) or n.role != "ped" or n.state not in [Npc.S.WALK, Npc.S.WAIT] or n.keep or n.has_meta("knows") or n.dist_to_player() > 15.0:
			continue
		n.set_meta("knows", true)
		if randf() > k * 0.8:
			continue
		if k > 0.55 and call_cd <= 0.0 and Game.wanted == 0:
			call_cd = 100.0
			n.say("callin")
			n.panic(0.5) # runs off and phones, unless somebody stops them
		elif talk_cd <= 0.0 and randf() < 0.4:
			talk_cd = randf_range(180.0, 320.0)
			n.say("truck")
		return


# ---------------------------------------------------------------- Costa

func _wants() -> bool:
	if Save.reached < AFTER and not Settings.user_args.has("costa"):
		return false
	if m.roaming():
		if (Save.reached >= TRUCE[0] and Save.reached < TRUCE[1]) or Save.reached > 40: # working for him, or he is gone
			return false
		return m.jobs != null and m.jobs.job.get("kind", "") != "fights"
	return ((m.night >= AFTER and m.night <= 9) or (m.night >= TRUCE[1] and m.night in [27, 30, 33, 35])) and not sent and m.now().get("do", "") in ["goto", "steal"]


func _costa(dt: float) -> void:
	if is_instance_valid(crew) or not _wants():
		return
	crew_cd -= dt * (1.0 if m.roaming() else 3.0)
	if crew_cd <= 0.0 and Game.wanted == 0:
		crew_cd = 5.0
		send()


func send(o := {}) -> bool:
	var spot := Game.world.police.find_spot(70.0)
	if spot.is_empty():
		return false
	sent = true
	var v := Game.world.traffic.spawn(o.get("kind", ["luxury", "exec", "yacht"].pick_random()), Transform3D(Basis.looking_at(spot[1]), spot[0] + Vector3.UP * 0.05), o.get("color", Color(0.008, 0.008, 0.01)), {"age": 0.05})
	crew = Hunter.new()
	crew.start(v, Game.world.police)
	crew.called = o.get("who", crew.called)
	crew.greeting = o.get("say", "")
	if m.night > 25 or (m.roaming() and Save.reached > 26): # the ones he sends in the end are harder
		for n in crew.men:
			n.hp = 105.0
			n.might = 1.25
	v.linear_velocity = spot[1] * 12.0
	crew.finished.connect(_settled)
	return true


func _settled(how: String) -> void:
	crew_cd = randf_range(240.0, 420.0)
	if how == "beaten":
		Save.beaten += 1
		if m.roaming():
			var found := 150 + 50 * mini(Save.beaten, 6)
			Save.earn(found, "Costa's men")
			Game.notice.emit("Costa's men had $%d on them. He will send more" % found)
		else:
			Save.keep()
	elif how == "lost":
		Game.notice.emit("You lost Costa's men, for now")
