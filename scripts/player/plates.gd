class_name Plates extends Node
## Standing behind a car: unscrew its plates, and put them on the one the police are looking for.
var p: Player
var carrying := false
var source := 0              # whose plates these are
var work := 0.0


func _init(player: Player) -> void:
	p = player


func _behind() -> Vehicle:
	for v: Vehicle in Game.world.traffic.cars:
		if not is_instance_valid(v) or v.driver or (v.is_police and not (v.stolen and Badge.here())) or v.linear_velocity.length() > 0.5 or v.global_position.distance_squared_to(p.global_position) > 36.0 or not Haul.same_floor(v.global_position, p.global_position):
			continue
		var l := v.to_local(p.global_position)
		if absf(l.x) < 0.9 and l.z > v.d.length * 0.5 - 0.1 and l.z < v.d.length * 0.5 + 1.25 and (v.global_position - p.global_position).normalized().dot(p.forward()) > 0.55:
			return v
	return null


## Whether the plates on this car are the player's problem.
func _burnt(v: Vehicle) -> bool:
	var u := Game.world.police
	return (Game.wanted > 0 and u.known == v.get_instance_id() and u.known_plate == v.plate) or (v == Game.world.traffic.tow and Save.known > 0.2)


func run(dt: float) -> void:
	var lid := p.prompt.begins_with("Open the ") # E opens the trunk, F still takes the plates
	if (p.prompt != "" and not lid) or not p.can_act() or p.action != "":
		work = 0.0
		return
	var v := _behind()
	if v == null:
		work = 0.0
		return
	var job := Game.world.mission.now() if Game.world.mission and not Game.world.mission.roaming() else {}
	var asked: bool = job.get("do", "") == "plates" or job.get("plates", false)
	var target: bool = asked and job.has("car") and v == Game.world.mission._car(job.car)
	var fit := carrying and (_burnt(v) or v.stolen or asked)
	if asked and carrying and source == v.get_instance_id():
		fit = false
	if not fit and (carrying or not (Game.wanted > 0 or Save.known > 0.2 or asked) or _burnt(v) or (target and not job.get("any", false))):
		if not carrying and _burnt(v) and not lid:
			p.prompt = "These plates are known. Take a set off another car"
			p.prompt_action = ""
		work = 0.0
		return
	if lid:
		p.haul.shuts = true # F is taken
		p.prompt += ". Hold %s to %s" % [Controls.label("shove"), "fit the other plates" if fit else "take the plates"]
	else:
		p.prompt = "Hold to fit the other plates" if fit else "Hold to take the plates"
		p.prompt_action = "shove"
	if not Input.is_action_pressed("shove"):
		work = 0.0
		return
	var before := work
	work += dt / 1.7
	p.progress = work
	if int(before * 4.0) != int(work * 4.0):
		Sfx.at("lock", v.to_global(Vector3(0, 0.5, v.d.length * 0.5)), -8.0, randf_range(1.1, 1.5), 3.0)
	if work < 1.0:
		return
	work = 0.0
	p.progress = 0.0
	if fit:
		carrying = false
		v.plate += 1
		var old := v.wears if v.wears != 0 else v.get_instance_id()
		v.wears = source
		if job.get("trade", false): # the plates that came off are in your hands now
			carrying = true
			source = old
		v.visual.look("serial", randf() * 97.0)
		if v == Game.world.traffic.tow:
			Save.known *= 0.5
		Game.notice.emit("Other plates on. Stay out of sight and they won't know the car")
	else:
		carrying = true
		source = v.wears if v.wears != 0 else v.get_instance_id()
		v.visual.look("serial", randf() * 97.0)
		Game.crime(0.15, p.global_position)
		Game.notice.emit("You have a set of plates. Fit them to the back of your own car")
