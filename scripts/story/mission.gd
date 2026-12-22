class_name Mission extends Node3D
## "Collateral": one night's work. A phone call, a red coupe, a chase, and a delivery that settles nothing.
signal objective_changed(text: String)
signal finished

enum Step { CALL, FIND, STEAL, EVADE, DELIVER, OVER, FREE }

const CALL_LINES := [
	["SAL", "Nick. Good, you're up."],
	["NICK", "I'm working, Sal. What."],
	["SAL", "Your brother came to see me again. Danny's into us for thirty-six thousand."],
	["NICK", "He told me nineteen."],
	["SAL", "He tells everybody nineteen."],
	["SAL", "Red coupe on Mercer, outside Lucky 9. Bring it to Delancey Auto Glass, in the alley. No scratches."],
	["NICK", "And we're square?"],
	["SAL", "We're closer."],
]
const END_LINES := [
	["SAL", "Look at that. She's beautiful."],
	["NICK", "That's it. Danny's done."],
	["SAL", "That's forty-five hundred. Leaves thirty-one five."],
	["NICK", "You said..."],
	["SAL", "I said closer. Same phone tomorrow night, Nick."],
]

var step := Step.CALL
var objective := ""
var marker := Vector3.INF
var ring: AudioStreamPlayer3D
var down_time := 0.0
var fail_text := ""
var owner_npc: Npc
var owner_timer := -1.0
var talking := false
var chase_time := 0.0
var warned := false
var skip_talk := false


func begin(checkpoint: int) -> void:
	var w := Game.world
	var phone := w.city.payphone_pos
	if checkpoint >= Step.FIND:
		w.player.place(Vector3(phone.x, 0.2, phone.z - 1.3), 0.0)
		_set_step(Step.FIND)
	else:
		w.player.place(Vector3(14.6, 0.05, -15.0), 2.35)
		_set_step(Step.CALL)


func _set_step(s: int) -> void:
	step = s as Step
	var w := Game.world
	match step:
		Step.CALL:
			_objective("Answer the payphone", w.city.payphone_pos + Vector3(0, 1.4, -0.6))
			ring = Sfx.loop3d("phone_ring", self, -2.0, 7.0, 90.0)
			ring.global_position = w.city.payphone_pos + Vector3.UP * 1.4
		Step.FIND:
			_objective("Find the red coupe outside Lucky 9 Liquor", w.traffic.target_car.global_position + Vector3.UP * 1.6)
		Step.STEAL:
			_objective("Break into the coupe", w.traffic.target_car.global_position + Vector3.UP * 1.6)
		Step.EVADE:
			_objective("Lose the police", Vector3.INF)
		Step.DELIVER:
			_objective("Deliver the coupe to Delancey Auto Glass", Vector3(-1.2, 1.4, 2.0))
		Step.FREE:
			_objective("", Vector3.INF)


func _objective(text: String, at: Vector3) -> void:
	objective = text
	marker = at
	objective_changed.emit(text)


func checkpoint() -> int:
	return Step.CALL if step == Step.CALL else Step.FIND


func _physics_process(dt: float) -> void:
	if Game.mode in [Game.Mode.DEAD, Game.Mode.BUSTED]:
		down_time += dt * 1.6
		return
	if not Game.playing():
		return
	var w := Game.world
	var p := w.player
	var target := w.traffic.target_car
	if step < Step.OVER and not is_instance_valid(target):
		return
	match step:
		Step.CALL:
			if p.car == null and p.global_position.distance_to(w.city.payphone_pos) < 2.0 and not talking:
				p.prompt = "Pick up the phone"
				p.prompt_action = "interact"
				if Input.is_action_just_pressed("interact") and Game.mode == Game.Mode.PLAY:
					_phone_call()
		Step.FIND:
			if p.where().distance_to(target.global_position) < 15.0:
				_set_step(Step.STEAL)
				if p.car == null:
					Game.say("NICK", "There she is. Quick and quiet.", 3.0)
		Step.STEAL:
			if target.alarm > 0.0 and owner_timer < 0.0:
				owner_timer = 1.4
			if owner_timer > 0.0:
				owner_timer -= dt
				if owner_timer <= 0.0:
					owner_npc = w.crowd.send_owner(target)
					owner_timer = 0.0
			if p.car == target and target.engine_on:
				Game.set_wanted(2)
				w.police.last_seen = target.global_position
				w.police.dispatch = 2.5
				Game.say("NICK", "Somebody called it in. Move.", 3.0)
				_set_step(Step.EVADE)
		Step.EVADE:
			chase_time += dt
			_watch_coupe(p, target)
			if Game.wanted == 0 and p.car == target:
				Game.say("NICK", "Okay. Okay. The alley, off Delancey.", 3.4)
				_set_step(Step.DELIVER)
		Step.DELIVER:
			_watch_coupe(p, target)
			if Game.wanted > 0:
				_set_step(Step.EVADE)
			elif p.car == target and _at_door(target) and absf(target.speed) < 2.5:
				_ending()
	if step in [Step.STEAL, Step.EVADE, Step.DELIVER] and target.hp <= 0.0:
		fail_text = "THE COUPE IS SCRAP"
		p.state = Player.State.DOWN
		Game.set_mode(Game.Mode.DEAD)


func _at_door(v: Vehicle) -> bool:
	return absf(v.global_position.x) < 4.0 and absf(v.global_position.z - 2.0) < 5.0


func _watch_coupe(p: Player, target: Vehicle) -> void:
	if p.car != target and not warned:
		warned = true
		Game.notice.emit("Sal wants the coupe. Get back in it")
		_objective("Get back in the coupe", target.global_position + Vector3.UP * 1.6)
	elif p.car == target and warned:
		warned = false
		_set_step(step)


func _talk(lines: Array) -> void:
	talking = true
	for l: Array in lines:
		var t := 1.1 + (l[1] as String).length() * 0.052
		Game.say(l[0], l[1], t)
		while t > 0.0:
			if skip_talk:
				break
			t -= get_process_delta_time()
			await get_tree().process_frame
			if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("punch"):
				break
	talking = false
	Game.say("", "", 0.0)


func _phone_call() -> void:
	var p := Game.world.player
	Game.set_mode(Game.Mode.CUTSCENE)
	if ring:
		ring.queue_free()
		ring = null
	Sfx.at("phone_pick", Game.world.city.payphone_pos + Vector3.UP * 1.4, -2.0)
	_objective("", Vector3.INF)
	p.velocity = Vector3.ZERO
	await get_tree().process_frame
	await _talk(CALL_LINES)
	Sfx.at("phone_pick", Game.world.city.payphone_pos + Vector3.UP * 1.4, -4.0, 0.8)
	Game.set_mode(Game.Mode.PLAY)
	_set_step(Step.FIND)


func _ending() -> void:
	_set_step(Step.OVER)
	_objective("", Vector3.INF)
	var w := Game.world
	Game.set_mode(Game.Mode.CUTSCENE)
	w.player.car.hold()
	var cam := w.player.cam
	cam.view = PlayerCamera.View.CINE
	var car := w.player.car
	var from := Vector3(2.9, 1.25, car.global_position.z - 8.0)
	cam.global_transform = Transform3D(Basis.IDENTITY, from).looking_at(car.global_position + Vector3(-1.6, 0.8, 0.0))
	cam.fov = 34.0
	await get_tree().create_timer(1.0).timeout
	car.engine_on = false
	Sfx.at("door_open", car.global_position, -3.0)
	await _talk(END_LINES)
	finished.emit()
	Game.set_mode(Game.Mode.ENDED)


## Keep playing after the credits: hand the coupe over and put the player back on the street.
func free_roam() -> void:
	var w := Game.world
	var coupe := w.traffic.target_car
	if w.player.car:
		w.player._exit_car()
	w.traffic.remove(coupe)
	w.traffic.target_car = null
	w.player.place(Vector3(1.0, 0.1, 9.0), PI)
	w.player.cam.view = PlayerCamera.View.FOOT
	_set_step(Step.FREE)
	Game.set_mode(Game.Mode.PLAY)
	Game.notice.emit("The night is yours. Mind the police")
