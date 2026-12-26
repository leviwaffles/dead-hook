class_name Npc extends CharacterBody3D
## Anyone on the block who is not the player: walkers, drivers, car owners, muggers and officers.
enum S { WALK, WAIT, FLEE, REPORT, FIGHT, STUN, DOWN, DRIVE, PURSUE }
const LINES := {
	"owner": ["Hey! That's my car!", "Get away from it!", "You picked the wrong one, pal."],
	"rage": ["You blind? Look at my car!", "Get out here!", "You're paying for that!"],
	"pulled": ["What the hell, man!", "Take it! Just take it!", "Somebody call the cops!"],
	"report": ["Yeah, police? Corner of Mercer.", "Somebody's stealing a car out here!", "Send somebody. Now."],
	"hostile": ["You're that tow guy.", "Wrong block, tonight.", "We know what you did."],
	"truck": ["That's the truck that took my car!", "Hey! That's Kessler's guy!", "Keep that hook away from me!", "There he is. The repo man."],
	"callin": ["Yeah, police? That tow truck is back.", "Officer! That's him! In the truck!"],
	"costa": ["Costa says hello.", "You took something of ours.", "End of the road, tow man."],
	"talk": ["Rent went up again. Again!", "Eleven years on this block. Eleven.", "I told him, don't call me at work.", "Who jogs in this weather?", "My feet are killing me.", "You believe that game last night?", "Coffee's a dollar now. A dollar!", "The F train's stuck again. Naturally.", "She said nine o'clock. It's ten.", "Forty bucks for a haircut. Look at it!", "I gotta get out of this city.", "Somebody took my umbrella. Unbelievable.", "I had the same dream about the pigeons.", "Ma, I'm outside. I'm walking. I'm fine.", "Best dumplings in the city, right there.", "No heat, no hot water, and he wants the rent.", "Four locks on the door and they took the door.", "I'm not lost. I'm just walking."],
	"rain": ["It's coming down sideways out here.", "These were new shoes.", "Is it ever gonna stop raining?", "I'm soaked. I'm completely soaked.", "Weatherman said clear skies. Clear skies!"],
	"pair": ["You hungry?", "I could eat.", "You hear about Eddie?", "Don't tell me. He's back inside.", "How's your mother?", "Mean as ever. She says hello.", "Is the subway running?", "Define running.", "You still owe me twenty.", "I thought you owed me twenty.", "What's that smell?", "That's the river. You get used to it.", "They're closing the diner.", "They say that every year.", "You going to work like that?", "It's the night shift. Who's looking?"],
	"trunk": ["Hey! HEY! Let me out!", "I can't breathe in here!", "I know you hear me!", "Somebody! In the trunk!", "You're dead, tow man!", "Open it! Open it up!"],
	"woke": ["Where... where am I?", "My head. My head.", "You. You're crazy.", "Stay away from me!"],
	"hostage": ["Okay. Okay! I'm walking.", "Whatever you want. Easy.", "Do what they say! Everybody do what they say!"],
	"standoff": ["Let them go!", "Easy. Nobody has to get hurt.", "Hold your fire! Hold it!"],
	"grab": ["Hey! Hey, let go!", "What is this? What do you want?", "Somebody! Help!"],
	"heard": ["Who's there?", "Back off! I see you!", "Hey! What do you want?"],
	"check": ["Evening. Engine off.", "License and patience, please.", "Where are we headed tonight?"],
	"search": ["What's in the back?", "Something you want to tell me?", "Pop it open. Slowly."],
	"clear": ["Go ahead.", "Drive safe.", "All right. Move it along."],
	"cop": ["Police! Don't move!", "Hands! Let me see hands!", "Stay right there!"],
}

var role := "ped"
var ghost := false            # worked out on another PC: see Share
var human: Human
var crowd: Crowd
var state := S.WALK
var hp := 60.0
var courage := 0.3
var pace := 1.3
var goal := Vector3.ZERO
var node_from := Vector3i.ZERO
var node_to := Vector3i.ZERO
var timer := 0.0
var stun := 0.0
var knock := Vector3.ZERO
var swing := -1.0            # time into the current swing, below zero when idle
var swing_side := "R"
var swing_hit := false
var next_swing := 0.8
var cover := 0.0             # seconds this one keeps his guard up
var taken := 0               # blows in a row
var gun := ""                 # only a few have one: see Arms and _shoot
var gun_t := 0.0
var gun_n := 0
var armed := false           # brought a crowbar
var car: Vehicle             # car being driven, or owned
var facing := 0.0
var reported_heat := 0.0
var stuck := 0.0
var dodge := 0.0
var spoke := 0.0
var down_age := 0.0
var lod := 0
var floor_y := 0.15
var voice := 0               # which of the recorded voices this person has
var breath := 0.0
var keep := false            # the story needs this one
var held := false            # out cold, and carried or loaded into something
var lies_in: Node3D          # the vehicle or dumpster they lie in
var lies_at := ""            # which part of it: bed, back, seat or front
var lies_no := 0             # which place there
var moves: Brawler           # how the body fights
var blow := "jab"            # the punch being thrown
var back_off := 0.0         # seconds of stepping out after a flurry
var string := 0              # punches left in this flurry
var foe: Npc                 # someone other than the player to fight
var might := 1.0             # how hard they hit
var out_for := 0.0           # seconds left out cold
var pinned := false          # the story keeps this one asleep, or wakes them itself
var awake := false           # shouting in a trunk, or sitting up in a bed
var restless := 0.0          # how long they have been awake in there
var rising := -1.0           # getting up off the ground, 0 to 1
var from := {}               # the pose they get up from
var then := "flee"           # what they do once they stand
var seat := -1.0             # which seat they ride in: -1 driver, 1 beside him, 2, 3 and 4 in the back
var led := false              # somebody else moves them, a step at a time
var guest := false            # kept in the warehouse: Guests moves them
var mine := false            # put down by the player
var him := false              # Danny: nothing puts him down, and he sees every car coming
var bitten := 0.0            # a dog has them by the trouser leg: seconds since he let go, counted down
var struck := false          # and with a car, which takes a while to stop
var way_out: Array = []      # out of the yard first, then wherever they like
var push := 0.0              # caught on something: straight on for a moment
var tied := false             # hands and feet
var look: Array = []         # model and clothes, to bring the same person back
var nick := ""               # what the story calls them


func setup(c: Crowd, look: Array, r: String) -> void:
	crowd = c
	role = r
	self.look = look.duplicate(true)
	(self.look[1] as Dictionary).erase("umbrella")
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.25
	cap.height = 1.30
	cs.shape = cap
	cs.position.y = 1.05
	add_child(cs)
	human = Human.new()
	add_child(human)
	human.setup(look[0], look[1])
	human.pose.hide_head = false
	voice = randi_range(4, 6) if (look[0] as String).begins_with("woman") else randi() % 4
	pace = randf_range(1.15, 1.6)
	courage = randf()
	hp = randf_range(45.0, 70.0)
	match role:
		"cop":
			hp = 95.0
			courage = 1.0
		"owner":
			hp = 80.0
			courage = 0.95
		"thug":
			hp = 70.0
			courage = 1.0


func say(kind: String) -> void:
	if spoke > 0.0 or global_position.distance_to(Game.player_pos()) > 22.0:
		return
	spoke = 7.0
	Game.shout(self, LINES[kind].pick_random(), 2.2)


func alive() -> bool:
	return state != S.DOWN


func eye() -> Vector3:
	return global_position + Vector3.UP * 1.6


func lying_at() -> Vector3:
	return human.pose.frame.global_transform * (human.pose.in_frame.values()[0] as Transform3D).origin if is_instance_valid(human.pose.frame) and not human.pose.in_frame.is_empty() else human.rag_pos()


## In the player's hands.
func grabbed() -> bool:
	var p := Game.world.player
	return p != null and p.grab.who == self


func dist_to_player() -> float:
	return global_position.distance_to(Game.player_pos())


# ---------------------------------------------------------------- update

func _physics_process(dt: float) -> void:
	if state == S.DRIVE:
		return
	if ghost:
		Share.here().walk(self, dt)
		return
	if rising >= 0.0:
		_get_up(dt)
		return
	if state == S.DOWN:
		if held:
			if lies_in != null and not is_instance_valid(lies_in): # it was taken away with them in it
				queue_free()
			return
		down_age += dt
		if down_age > 5.0 and not human.still() and (down_age > 9.0 or human.speed() < 0.25):
			human.settle()
		for t: float in [2.2, 6.5]:
			if down_age > t and down_age - dt <= t and dist_to_player() < 14.0:
				Sfx.voice("moan", voice, human.rag_pos(), -13.0)
		return
	lod += 1
	spoke = maxf(0.0, spoke - dt)
	breath = maxf(0.0, breath - dt)
	cover = maxf(0.0, cover - dt)
	timer -= dt
	if stun > 0.0:
		stun -= dt
		_move(Vector3.ZERO, 0.0, dt)
		human.play("idle")
		_body(dt)
		return
	match state:
		S.WALK:
			_walk(dt)
		S.WAIT when not led:
			_move(Vector3.ZERO, 0.0, dt)
			human.play("idle")
			if timer <= 0.0:
				state = S.WALK
		S.FLEE:
			_flee(dt)
		S.REPORT:
			_report(dt)
		S.FIGHT:
			_brawl(dt)
		S.PURSUE:
			_pursue(dt)
	_body(dt)


func _body(dt: float) -> void:
	if state == S.DOWN or not human.rag.is_empty():
		return
	var on := state in [S.FIGHT, S.PURSUE] and (swing >= 0.0 or _gap() < 3.2)
	if moves == null:
		if not on and stun <= 0.0:
			return
		moves = Brawler.new(human)
	if not on and moves.w > 0.0 and moves.w - dt * 3.0 <= 0.0:
		human.free_arm("L")
		human.free_arm("R")
	moves.act = blow if swing >= 0.0 else ""
	moves.k = clampf(swing / _long(), 0.0, 1.0)
	moves.guard = cover > 0.0
	moves.update(dt, on)


## Fists up, for whoever stands round a fight.
func cheer(seconds: float) -> void:
	if state != S.WAIT:
		return
	if moves == null:
		moves = Brawler.new(human)
	moves.cheer = seconds


func _gap() -> float:
	return global_position.distance_to(foe.global_position) if is_instance_valid(foe) else dist_to_player()


## Off the premises. True while there is some of the way left.
func _leaves(speed: float, dt: float) -> bool:
	if way_out.is_empty():
		return false
	var to: Vector3 = way_out[0]
	var flat := (to - global_position) * Vector3(1, 0, 1)
	var there := flat.length() < 0.9
	if not there:
		if push > 0.0 or global_position.z > -4.6: # inside: stairs and doors
			push -= dt
			Helper.doors(self, to)
			there = march(to, dt, speed)
		else:
			_move(flat.normalized(), speed, dt)
			_gait(speed)
			if stuck > 1.0:
				stuck = 0.0
				push = 0.8
	if there:
		way_out.pop_front()
		if way_out.is_empty():
			stuck = 0.0
			crowd.nearest_goal(self)
	return true


func _walk(dt: float) -> void:
	if _leaves(pace, dt):
		return
	var to := goal - global_position
	to.y = 0.0
	if to.length() < 0.7:
		crowd.next_goal(self)
		return
	if stuck > 1.4:
		stuck = 0.0
		crowd.turn_back(self)
		return
	_move(((crowd.ahead(self) - global_position) * Vector3(1, 0, 1)).normalized(), pace, dt)
	_gait(pace)
	if role == "thug" and dist_to_player() < 9.0 and Game.playing() and Game.player().car == null:
		say("hostile")
		_start_fight()


func _flee(dt: float) -> void:
	if _leaves(4.2, dt):
		return
	var away := global_position - Game.player_pos()
	away.y = 0.0
	var along := Vector3(signf(away.x), 0, 0) if absf(goal.x - global_position.x) > absf(goal.z - global_position.z) else Vector3(0, 0, signf(away.z))
	_move((along + away.normalized() * 0.3 + Crowd.kerb(global_position).limit_length(1.0)).normalized(), 4.6, dt) # and out of the road
	_gait(4.6)
	if timer > 0.0:
		return
	if Crowd.in_road(global_position):
		timer = 0.4
	elif reported_heat > 0.0 and dist_to_player() > 9.0:
		state = S.REPORT
		timer = 4.2
	elif dist_to_player() > 26.0:
		state = S.WALK
		crowd.nearest_goal(self)
	else:
		timer = 1.5


func _report(dt: float) -> void:
	_move(Vector3.ZERO, 0.0, dt)
	_turn_to(Game.player_pos(), dt)
	human.play("phone")
	if human.umbrella == null:
		human.free_arm("R", 1.0)
	if dist_to_player() < 5.0 and Game.player().car == null:
		state = S.FLEE
		timer = 2.5
		return
	if timer < 2.4 and timer + dt >= 2.4:
		say("report")
	if timer <= 0.0:
		if Law.me and has_meta("saw"): # he tells them about one of the others
			Law.me.by(get_meta("saw"), Game.add_heat.bind(reported_heat))
			remove_meta("saw")
		else:
			Game.add_heat(reported_heat)
		reported_heat = 0.0
		state = S.FLEE
		timer = 6.0


func _start_fight() -> void:
	if state in [S.DOWN, S.DRIVE]:
		return
	state = S.PURSUE if role == "cop" else S.FIGHT
	timer = randf_range(16.0, 26.0)
	next_swing = randf_range(0.5, 1.0)


func _brawl(dt: float) -> void:
	if foe != null:
		if not is_instance_valid(foe) or foe.state == S.DOWN:
			foe = null
			swing = -1.0
			state = S.WAIT
			timer = 7.0 # takes the applause, then goes home
			moves.cheer = 6.0
			return
		timer = 20.0
		_close_in(foe, dt, 3.4)
		return
	var p := Game.player()
	if p == null or not Game.playing() or (timer <= 0.0 and dist_to_player() > 4.0) or dist_to_player() > 30.0:
		_calm()
		return
	if p.car:
		_chase_car(p.car, dt)
		return
	if gun != "" and _shoot(p, dt):
		return
	if dist_to_player() < 6.0 and p.grab.shields(global_position):
		_stand_off(p, dist_to_player(), dt)
		return
	_close_in(p, dt, 3.9)


## Somebody is held in front of the player: hands off, and a few steps of room.
func _stand_off(p: Player, gap: float, dt: float) -> void:
	swing = -1.0
	say("standoff")
	if gap < 3.6:
		_move((global_position - p.global_position).normalized() * Vector3(1, 0, 1), 1.6, dt)
		_gait(1.6)
	else:
		_move(Vector3.ZERO, 0.0, dt)
		human.play("idle", 1.2)
	_turn_to(p.global_position, dt)


## Runs at the player, keeps a boxer's distance, circles, and swings.
func _close_in(p: Node3D, dt: float, speed: float) -> void:
	var to := p.global_position - global_position
	to.y = 0.0
	var gap := to.length()
	var dir := to.normalized()
	back_off = maxf(0.0, back_off - dt)
	if gap > (2.3 if back_off > 0.0 else 1.35):
		_move(dir, speed if gap > 2.4 else 1.7, dt)
		_gait(speed if gap > 2.4 else 1.7)
	else:
		var side := dir.cross(Vector3.UP) * signf(sin(float(get_instance_id() % 97) + Time.get_ticks_msec() * 0.0006))
		if swing >= 0.0: # in behind the blow
			_move(dir * (1.0 if gap > 1.0 and not swing_hit else 0.0), 2.2, dt)
		elif back_off > 0.0:
			_move(side * 0.5 - dir, 1.9, dt)
		else:
			_move(side * 0.75 - dir * (1.0 if gap < 1.0 else 0.0), 1.15, dt)
		human.play("idle", 1.4)
	_turn_to(p.global_position, dt)
	_swing(p, gap, dt)


## How long the blow in hand takes.
func _long() -> float:
	return 0.92 if armed or blow in Brawler.LEGS else 0.78


## The other one starts a blow: sometimes he sees it coming and ducks it.
func evade(kind: String) -> void:
	if not is_physics_processing() or not state in [S.FIGHT, S.PURSUE] or stun > 0.0 or swing >= 0.0 or cover > 0.0 or moves == null or moves.w < 0.8 or moves.slip > 0.0:
		return
	if randf() < {"jab": 0.28, "heavy": 0.30, "over": 0.16, "round": 0.16}.get(kind, 0.09) * (1.4 if might > 1.0 else 1.0):
		moves.duck([-1.0, 1.0].pick_random())
		next_swing = minf(next_swing, 0.38) # and answers it


## Whether a blow can land there: on the same floor, with no wall between them.
func reaches(p: Node3D) -> bool:
	if absf(p.global_position.y - global_position.y) > 1.2:
		return false
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.2, p.global_position + Vector3.UP * 1.2, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _swing(p: Node3D, gap: float, dt: float) -> void:
	if swing >= 0.0:
		swing += dt
		var k := swing / _long() # slow enough to read: a block at the last moment turns it aside
		if not swing_hit and k > 0.5:
			swing_hit = true
			if gap < 1.65 and reaches(p):
				var hurt := randf_range(8.0, 12.0) * (1.25 if role == "cop" else 1.0) * (1.6 if armed else 0.85) * might
				if p is Player:
					p.take_hit(hurt, global_position, self)
				else:
					(p as Npc).take_hit(hurt, global_position, false, false, armed, blow, self)
		if k >= 1.0:
			swing = -1.0
			string -= 1
			next_swing = 0.02 if string > 0 else randf_range(0.55, 1.3) * (0.8 if Game.hostility > 0.5 else 1.0)
			if string <= 0 and randf() < 0.6:
				back_off = randf_range(0.35, 0.7)
		return
	next_swing -= dt
	if next_swing <= 0.0 and gap < 1.6:
		if not reaches(p):
			next_swing = 0.25
			return
		cover = 0.0
		swing = 0.0
		swing_hit = false
		if string <= 0:
			string = [1, 1, 2, 2, 3].pick_random()
			blow = ["jab", "jab", "jab", "cross", "hook", "body", "over", "kick", "round"].pick_random()
		else: # one punch leads to another from the other side
			blow = {"jab": ["cross", "cross", "kick"], "cross": ["hook"], "hook": ["upper", "body", "elbow", "knee"], "body": ["hook"], "kick": ["cross", "over"], "over": ["hook"]}.get(blow, ["jab"]).pick_random()
		if armed:
			blow = "bar2" if blow == "bar" and string == 1 else "bar"


func _chase_car(v: Vehicle, dt: float) -> void:
	var to := v.door_pos(-1.0) - global_position
	to.y = 0.0
	if to.length() > 1.0:
		_move(to.normalized(), 4.6, dt)
		_gait(4.6)
	else:
		_move(Vector3.ZERO, 0.0, dt)
		human.play("angry")
		next_swing -= dt
		if next_swing <= 0.0:
			next_swing = 1.1
			Sfx.at(Sfx.rand("block", 3), global_position, -4.0)
			if absf(v.speed) < 1.5:
				Game.player().hurt(4.0)
				Game.player().cam.shake(0.3)
	_turn_to(v.global_position, dt)


## Somebody with a gun stands still, takes aim where everybody can see it, and misses the first two. False when it's no use here.
func _shoot(p: Player, dt: float) -> bool:
	var gap := dist_to_player()
	if gap < 2.3 or gap > 30.0 or stun > 0.0 or not crowd.can_see(self, p.global_position, 30.0):
		if gun_t > -1.0:
			gun_t = -1.0
			human.free_arm("L")
			human.free_arm("R")
		return false
	if gun_t <= -1.0:
		gun_t = 0.0
		Game.shout(self, "Hold still!" if role != "cop" else "Drop it! Hands!", 1.6)
	_move(Vector3.ZERO, 0.0, dt)
	_turn_to(p.global_position, dt)
	human.play("idle")
	gun_t += dt
	if p.grab.shields(global_position): # not with somebody in the way
		gun_t = minf(gun_t, 0.9)
		say("standoff")
	var up := clampf(gun_t * 2.5, 0.0, 1.0)
	Arms.hold(human, gun, Vector3(0.20, 1.10, -0.30).lerp(Vector3(0.02, 1.52, -0.56), up), Vector3(0, 1, 0), Vector3(0, -1.0 + up, -1.0), 1.0)
	if gun_t < 1.5:
		return true
	gun_t = randf_range(-0.6, 0.4) if gun_n % 5 != 4 else -0.95 # the fifth is the last one for a while
	gun_n += 1
	var at := Arms.muzzle(human)
	var to := p.global_position + Vector3.UP * 1.2 - at
	var lucky := gun_n > 2 and randf() < clampf(0.55 - gap * 0.013 - Vector3(p.velocity.x, 0, p.velocity.z).length() * 0.07, 0.06, 0.5)
	if not lucky:
		to += to.cross(Vector3.UP).normalized() * [-1.0, 1.0].pick_random() * randf_range(0.6, 1.5) + Vector3.UP * randf_range(-0.2, 0.5)
	Arms.flash(at, to.normalized(), gun)
	Newspaper.note("shots", {})
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + to.normalized() * 45.0, 1 | 2, [get_rid(), p.get_rid()]))
	if lucky and (h.is_empty() or at.distance_to(h.position) > gap):
		p.knock += to.normalized() * Vector3(2.2, 0, 2.2)
		p.moves.hit(to.normalized(), 0.7, "shot")
		p.cam.shake(0.7)
		p.hurt(randf_range(13.0, 19.0))
	elif h:
		Sfx.at(Sfx.rand("block", 3), h.position, -5.0, 1.7)
		Arms.puff(h.position + h.normal * 0.04, h.normal)
	return true


## Officers on foot: run the player down and hold on until the cuffs are out.
func _pursue(dt: float) -> void:
	var p := Game.player()
	if p == null or p.state == Player.State.DOWN:
		_move(Vector3.ZERO, 0.0, dt)
		human.play("idle")
		return
	if is_instance_valid(Standoff.me) and Standoff.me.holds(self, dt):
		return
	if Game.wanted == 0:
		_calm()
		return
	var gap := dist_to_player()
	if gap < 14.0:
		say("cop")
	if p.car == null:
		if Game.night == 0 and Game.wanted >= 3 and gun == "" and gap > 4.0: # three badges, and they stop asking
			gun = "revolver"
			human.tool(gun)
		if gun != "" and Game.wanted >= 3 and _shoot(p, dt):
			return
		if gap < 6.0 and p.grab.shields(global_position):
			_stand_off(p, gap, dt)
			return
		_close_in(p, dt, 5.0)
		var resisting := p.action != "" or p.knock.length() > 2.0
		if gap < 1.7 and not resisting and reaches(p):
			p.arrest += dt * (0.75 if not p.blocking else 0.55)
		return
	var v := p.car
	if absf(v.speed) < 2.0 and v.door_pos(-1.0).distance_to(global_position) < 1.8:
		_move(Vector3.ZERO, 0.0, dt)
		_turn_to(v.global_position, dt)
		human.play("angry")
		p.arrest += dt * 0.5
	elif gap < 26.0:
		_chase_car(v, dt)
	else:
		_move(Vector3.ZERO, 0.0, dt)
		human.play("look")


func _calm() -> void:
	swing = -1.0
	state = S.WALK
	crowd.nearest_goal(self)


# ---------------------------------------------------------------- movement

func _gait(speed: float) -> void:
	var f := human.key.begins_with("woman")
	if speed < 2.2:
		human.play("walk_f" if f else "walk", speed / 1.35)
	elif speed < 4.2:
		human.play("run_f" if f else "run", speed / 3.1)
	else:
		human.play("sprint", speed / 5.0)


## A step along a way somebody else has laid out, through doors and up stairs, whatever is in between. True once they are there.
func march(to_: Vector3, dt: float, speed: float) -> bool:
	var to := (to_ - global_position) * Vector3(1, 0, 1)
	_gait(speed)
	var from := global_position + Vector3.UP * 0.8
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.5, 1, [get_rid()]))
	if hit:
		floor_y = hit.position.y
	global_position.y = lerpf(global_position.y, floor_y, 1.0 - exp(-dt * 14.0))
	if to.length() < speed * dt:
		return true
	global_position += to.normalized() * speed * dt
	facing = lerp_angle(facing, atan2(-to.x, -to.z), 1.0 - exp(-dt * 9.0))
	rotation.y = facing
	return false


func _turn_to(p: Vector3, dt: float) -> void:
	var d := p - global_position
	facing = lerp_angle(facing, atan2(-d.x, -d.z), 1.0 - exp(-dt * 9.0))
	rotation.y = facing


func _move(dir: Vector3, speed: float, dt: float) -> void:
	if bitten > 0.0:
		bitten -= dt
		speed *= 0.10 if state == S.FLEE else 0.22
		next_swing += dt * 0.55 # their mind is on the leg
	knock = knock.move_toward(Vector3.ZERO, dt * 9.0)
	if dir == Vector3.ZERO and knock == Vector3.ZERO:
		velocity = Vector3.ZERO
		return
	var far := crowd.player_gap(global_position) > 45.0
	if dir != Vector3.ZERO and not far and (lod + get_instance_id()) % 6 == 0:
		_look_ahead(dir)
	var go := dir.rotated(Vector3.UP, dodge) if dir != Vector3.ZERO else dir
	velocity = velocity.lerp(go * speed, 1.0 - exp(-dt * 8.0))
	var before := global_position
	if far:
		global_position += velocity * dt
	else:
		var keep := velocity
		velocity += knock
		move_and_slide()
		velocity = keep
		var made := (global_position - before).length()
		stuck = stuck + dt if speed > 0.5 and made < speed * dt * 0.3 else maxf(0.0, stuck - dt)
	if dir != Vector3.ZERO and state in [S.WALK, S.FLEE]:
		facing = lerp_angle(facing, atan2(-go.x, -go.z), 1.0 - exp(-dt * 7.0))
		rotation.y = facing
	if (lod + get_instance_id()) % 4 == 0:
		var from := global_position + Vector3.UP * 0.8
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 2.5, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit:
			floor_y = hit.position.y
	global_position.y = lerpf(global_position.y, floor_y, 1.0 - exp(-dt * 12.0))


func _look_ahead(dir: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.7
	var blocked := func(a: float) -> bool:
		var q := PhysicsRayQueryParameters3D.create(from, from + dir.rotated(Vector3.UP, a) * 1.5, 1 | 2 | 4 | 8, [get_rid()])
		return not space.intersect_ray(q).is_empty()
	if not blocked.call(0.0):
		dodge = 0.0
		return
	var first := 1.0 if dodge >= 0.0 else -1.0
	var last := 0.0
	var off := not Crowd.in_road(global_position)
	for a: float in [0.55, -0.55, 1.1, -1.1, 1.6, -1.6]:
		if not blocked.call(a * first):
			if off and Crowd.in_road(global_position + dir.rotated(Vector3.UP, a * first) * 1.5): # round it by way of the road only if there is no other
				last = a * first if last == 0.0 else last
				continue
			dodge = a * first
			return
	if last != 0.0:
		dodge = last
		return
	dodge = PI


# ---------------------------------------------------------------- being hit

## Thrown off balance by a blow of his own that was turned aside.
func stagger(seconds: float) -> void:
	if state in [S.DOWN, S.DRIVE]:
		return
	swing = -1.0
	cover = 0.0
	stun = seconds
	string = 0
	if moves == null:
		moves = Brawler.new(human)
	moves.hit((global_position - Game.player_pos()).normalized(), 0.8, "hook")
	knock = (global_position - Game.player_pos()).normalized() * 1.6
	next_swing = 0.7


## heavy breaks through a raised guard and staggers; metal is the crowbar.
func take_hit(amount: float, from: Vector3, shove: bool, heavy := false, metal := false, kind := "cross", by: Npc = null) -> void:
	if state == S.DOWN:
		return
	if ghost:
		Share.here().pass_on(self, [amount, from, shove, heavy, metal, kind])
		return
	var dir := global_position - from
	dir.y = 0.0
	dir = dir.normalized()
	if state == S.DRIVE:
		return
	if Sidekick.is_him(self): # nobody hits his own partner, and nobody else hits him either: he isn't there when it lands
		if by and human:
			if moves == null:
				moves = Brawler.new(human)
			moves.duck([-1.0, 1.0].pick_random())
			Sfx.at(Sfx.rand("punch", 10), eye(), -17.0, 1.9)
		return
	if moves == null:
		moves = Brawler.new(human)
	if moves.slip > 0.06 and not shove and kind != "shot": # it goes past his ear
		Sfx.at(Sfx.rand("punch", 10), eye(), -17.0, 1.9)
		return
	if cover > 0.0 and not shove and not heavy: # caught on the forearms
		amount *= 0.25
		Sfx.at(Sfx.rand("block", 3), eye(), -2.0, 1.0, 4.0)
		hp -= amount
		knock = dir * 1.0
		moves.hit(dir, 0.1, "shove")
		if hp > 0.0:
			next_swing = minf(next_swing, 0.25)
			return
	taken = taken + 1 if stun > 0.0 or taken == 0 else 1
	hp -= amount
	swing = -1.0
	string = 0
	moves.hit(dir, 0.6 if shove else (1.0 if heavy else 0.6), "shove" if shove else kind)
	stun = 0.85 if shove else (1.05 if heavy else 0.34)
	knock = dir * (5.2 if shove else (4.6 if heavy else 4.0 if kind == "kick" else 2.6))
	if taken >= 2 and not shove and state in [S.FIGHT, S.PURSUE] and randf() < 0.55: # he has had enough of that and covers up
		cover = 1.7
		taken = 0
	if Arms.TAKES.has(kind):
		knock = dir * float(Arms.TAKES[kind][2]) * (1.3 if heavy else 1.0)
		stun = maxf(stun, Arms.TAKES[kind][3])
	if gun != "" and kind != "shot" and not shove and randf() < 0.65: # it goes under a parked car
		gun = ""
		human.tool(false)
		Sfx.at("clank", global_position, -4.0, 1.3, 5.0)
		Game.notice.emit("The gun is gone. Now it's even")
	if metal:
		Sfx.at("clank", eye(), -13.0, 1.7, 4.0)
	facing = atan2(dir.x, dir.z)
	rotation.y = facing
	Sfx.at(Sfx.rand("punch", 10), eye(), 0.0 if not shove else -7.0, 0.78 if shove else 1.0, 4.0)
	if hp > 0.0 and breath <= 0.0 and randf() < (0.5 if shove else 0.9):
		breath = 0.35
		Sfx.voice("hurt", voice, eye(), -4.0, 0.05)
	if by:
		pass
	elif role == "cop":
		Game.add_heat(0.5)
	else:
		Game.crime(0.75 if metal else 0.4, global_position)
	if hp <= 0.0 or (shove and randf() < 0.22):
		var across := dir.cross(Vector3.UP)
		var way := dir * 90.0 + Vector3.UP * 25.0
		match kind: # he goes down the way he was hit
			"upper": way = dir * 60.0 + Vector3.UP * 90.0
			"hook", "bar2": way = dir * 55.0 + across * 80.0 + Vector3.UP * 25.0
			"round", "elbow", "heavy", "bar": way = dir * 70.0 - across * 85.0 + Vector3.UP * 25.0
			"kick": way = dir * 170.0 + Vector3.UP * 40.0
		if Arms.FALLS.has(kind):
			var f: Array = Arms.FALLS[kind]
			way = dir * float(f[0]) + across * float(f[1]) + Vector3.UP * float(f[2])
		if shove:
			way = dir * 60.0 + Vector3.UP * 25.0
		elif by == null:
			Game.slow_down(0.55)
		_knock_out(dir * (3.6 if kind == "kick" else 2.4), way, "Spine2" if shove or kind in ["kick", "body", "knee", "shot", "sledge2", "chain", "chain2"] else "Head")
		mine = by == null
		return
	if state in [S.FIGHT, S.PURSUE]:
		return
	if courage + Game.hostility * 0.6 > 0.62:
		_start_fight()
	else:
		panic(0.0)


func hit_by_car(v: Vehicle) -> void:
	if state == S.DOWN or state == S.DRIVE or ghost:
		return
	if Sidekick.is_him(self):
		crowd.jump_clear(self, v)
		return
	var vel := v.linear_velocity
	Sfx.at(Sfx.rand("punch", 10), global_position, 3.0, 0.55, 8.0)
	Sfx.at(Sfx.rand("crash", 4), global_position, -12.0, 0.7)
	var at := v.to_local(global_position + Vector3.UP * 0.7)
	v.visual.dent(at, 0.08)
	if vel.length() > 8.0 and at.z < 0.0 and float(v.d.belt) < 1.25 and not v is Bike: # over the hood and into the windshield
		v.visual.smash(v.visual.pane(at, clampf(vel.length() * 0.028, 0.2, 0.75)), clampf(vel.length() / 32.0, 0.25, 0.85))
		Sfx.at(Sfx.rand("glass", 2), v.global_position, -5.0)
	v.apply_central_impulse(-vel.normalized() * 75.0 * minf(vel.length(), 12.0))
	var out := _clear_of(v)
	if out == Vector3.ZERO: # square on: thrown ahead of the car, faster than it goes
		_knock_out(vel * 1.05 + Vector3.UP * clampf(vel.length() * 0.24, 0.8, 3.4), Vector3.ZERO, "Pelvis")
	else: # brushed by the flank: spun off sideways, and left behind
		_knock_out(out * (1.6 + minf(vel.length() * 0.10, 2.2)) + vel * 0.16 + Vector3.UP * 0.5, Vector3.ZERO, "Pelvis")
	if v.driver is Npc:
		Game.stats.others = int(Game.stats.get("others", 0)) + 1
	human.tool(false)
	_let_go(v)
	mine = v.is_player
	struck = mine
	if v.is_player:
		Game.player().cam.shake(0.6)
		if role == "cop":
			Game.add_heat(0.9)
		else:
			Game.crime(0.9, global_position)
	elif Law.me and v.driver is Nick:
		Law.me.by((v.driver as Nick).id, Game.add_heat.bind(0.9) if role == "cop" else Game.crime.bind(0.9, global_position))


## Hit by the side of a car: moves clear of the bodywork, so it can't carry anyone along. Returns the way out, or zero for a frontal hit.
func _clear_of(v: Vehicle) -> Vector3:
	var b := v.global_transform.basis
	var l := v.to_local(global_position)
	var lv := b.inverse() * v.linear_velocity
	var end: float = v.d.length * 0.5
	var ahead := l.z * signf(lv.z)
	if absf(lv.x) < absf(lv.z) and ahead > end - 0.55 and absf(l.x) < v.d.half_width - 0.05:
		return Vector3.ZERO
	var s := signf(l.x) if l.x != 0.0 else 1.0
	l.x = s * (float(v.d.half_width) + 0.42)
	var at := v.to_global(l)
	global_position = Vector3(at.x, global_position.y, at.z)
	return (b.x * s * Vector3(1, 0, 1)).normalized()


## Shortly after the impact the car stops pushing the body, so nobody rides along on the bumper.
func _let_go(v: Vehicle) -> void:
	await get_tree().create_timer(0.3, true, true).timeout
	if not is_instance_valid(v):
		return
	for r in human.rag:
		if is_instance_valid(r):
			r.add_collision_exception_with(v)
			v.add_collision_exception_with(r)


func _knock_out(vel: Vector3, impulse: Vector3, bone: String) -> void:
	if Sidekick.is_him(self): # never, whatever it was
		return
	state = S.DOWN
	mine = false
	struck = false
	if has_meta("loaded"):
		remove_meta("loaded")
	awake = false
	restless = 0.0
	out_for = randf_range(90.0, 150.0)
	down_age = 0.0
	reported_heat = 0.0
	collision_layer = 0
	collision_mask = 0
	human.tool(false)
	human.ragdoll(vel, impulse, bone)
	Sfx.voice("fall", voice, eye(), -3.0, 0.04)
	Sfx.at(Sfx.rand("bodyfall", 3), global_position, -1.0, 1.0, 5.0, 0.55)
	Game.stats.knockouts += 1
	crowd.startle(global_position, 14.0)


## Goes limp without a blow, in somebody's arms or under a rope.
func go_limp(seconds: float) -> void:
	if Sidekick.is_him(self):
		return
	state = S.DOWN
	awake = false
	restless = 0.0
	out_for = seconds
	down_age = 0.0
	reported_heat = 0.0
	collision_layer = 0
	collision_mask = 0
	human.tool(false)
	human.ragdoll(Vector3.ZERO)


## Comes to, on the ground at a place, and gets up: flee, fight or wait.
func rise(at: Vector3, after := "flee") -> void:
	if state != S.DOWN or human.rag.is_empty() or rising >= 0.0:
		return
	var parts := human.parts_in(Transform3D.IDENTITY)
	then = after
	crowd.unpile(self)
	awake = false
	hold(false)
	lies_in = null
	lies_at = ""
	human.visible = true
	var hip: Vector3 = human.lying_or(at)
	var turn := at - hip
	turn.y = 0.0
	facing = atan2(-turn.x, -turn.z) if turn.length() > 0.3 else facing
	global_transform = Transform3D(Basis(Vector3.UP, facing), at)
	floor_y = at.y
	reset_physics_interpolation()
	var inv := global_transform.affine_inverse()
	for b: int in parts:
		parts[b] = inv * (parts[b] as Transform3D)
	from = Limp.read(human.sk, parts)
	human.attach(self)
	human.pose.in_frame = Limp.build(human.sk, from)
	rising = 0.0


func _get_up(dt: float) -> void:
	rising += dt / 1.5
	var low := Limp.sided(human.sk, Limp.upright(human.sk, 1.0))
	var up := Limp.sided(human.sk, Limp.upright(human.sk, 0.0))
	var p := Limp.blend(from, low, smoothstep(0.0, 0.5, rising)) if rising < 0.5 else Limp.blend(low, up, smoothstep(0.5, 1.0, rising))
	human.pose.in_frame = Limp.build(human.sk, p)
	if rising < 1.0:
		return
	rising = -1.0
	human.on_feet()
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	hp = maxf(30.0, minf(hp, 40.0))
	stun = 0.0
	velocity = Vector3.ZERO
	knock = Vector3.ZERO
	human.play("idle")
	crowd.nearest_goal(self)
	match then:
		"fight":
			state = S.WALK
			_start_fight()
		"wait":
			state = S.WAIT
			timer = 1e9
		_:
			state = S.FLEE
			timer = randf_range(4.0, 7.0)


func panic(report: float) -> void:
	if ghost:
		if Law.me and report > 0.0:
			Law.me.frighten(self, report)
		return
	if led or state in [S.DOWN, S.DRIVE, S.FIGHT, S.PURSUE] or role in ["cop", "thug"] or Game.quiet:
		return
	reported_heat = maxf(reported_heat, report)
	if state != S.FLEE:
		if randf() < 0.45 and Game.world and crowd.player_gap(global_position) < 40.0:
			Sfx.voice("fear", voice, eye(), -3.0, randf() * 0.35)
		state = S.FLEE
		timer = randf_range(1.8, 3.4)


# ---------------------------------------------------------------- cars

func ride(v: Vehicle, seat := -1.0) -> void:
	state = S.DRIVE
	car = v
	collision_layer = 0
	collision_mask = 0
	if seat < 0.0:
		v.driver = self
	if get_parent():
		get_parent().remove_child(self)
	v.add_child(self)
	transform = Transform3D.IDENTITY
	if human.umbrella:
		human.umbrella.visible = false
	self.seat = seat
	human.sit_in(v, seat)
	set_process(seat < 0.0)


## Picked up or put down. While held, this node moves with each drawn frame, so the body can't lag behind what holds it.
func hold(on: bool) -> void:
	if on and not held and state == S.DOWN:
		crowd.unpile(self)
	held = on
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF if on else Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	process_priority = 5 if on else 0
	set_process(on)


func _process(_dt: float) -> void:
	if held and not ghost:
		if is_instance_valid(human.pose.frame):
			global_position = human.pose.where_frame().origin
		return
	if state != S.DRIVE or car == null:
		set_process(false)
		return
	if crowd.player_gap(car.global_position) < 45.0:
		human.drive_pose(car)


func step_out(v: Vehicle, side: float) -> void:
	var spot := v.door_pos(clampf(side, -1.0, 1.0)) + (v.global_basis.z * 1.0 if seat >= 2.0 else Vector3.ZERO)
	if v.driver == self:
		v.driver = null
	if v is Bike:
		(v as Bike).drop_rider(human)
		human.transform = Transform3D.IDENTITY
	v.remove_child(self)
	crowd.add_child(self)
	human.position = Vector3.ZERO
	human.pose.sit = 0.0
	human.pose.lean = Vector3.ZERO
	human.pose.ik.clear()
	human.pose.head_look = Vector2.ZERO
	if human.umbrella:
		human.umbrella.visible = true
	global_position = Vector3(spot.x, 0.05, spot.z)
	facing = v.global_rotation.y + PI * 0.5
	rotation.y = facing
	reset_physics_interpolation()
	collision_layer = 4
	collision_mask = 1 | 2 | 4 | 8
	state = S.WALK
	human.play("idle")
	crowd.nearest_goal(self)


## Thrown off a motorcycle. It takes the breath out of anybody, and in a minute they are up again. Danny lands on his feet.
func come_off(v: Bike, vel: Vector3) -> void:
	step_out(v, 1.0)
	global_position.y = v.global_position.y + 0.05
	reset_physics_interpolation()
	if Sidekick.is_him(self):
		knock = vel.limit_length(6.0)
		stun = 0.8
		if Helper.me and Helper.me.man == self:
			Helper.me.side.spoke = 0.0
			Helper.me.side.quip("down", 6.0)
		return
	if vel.length() < 4.0:
		knock = vel.limit_length(3.0)
		stun = 1.0
		moves = Brawler.new(human)
		moves.hit(global_transform.basis.x, 0.7, "shove")
		car = v
		if role == "ped":
			panic(0.4)
		return
	_knock_out(vel * 0.9 + Vector3.UP * clampf(vel.length() * 0.18, 0.6, 2.6), Vector3.ZERO, "Pelvis")
	then = "flee"
	if Game.world.player.car == null: # fell off by himself
		Game.stats.others = int(Game.stats.get("others", 0)) + 1


func pulled_out(v: Vehicle, side: float) -> void:
	step_out(v, side)
	var out := (global_position - v.global_position).normalized()
	knock = out * 4.0
	stun = 1.5
	moves = Brawler.new(human)
	moves.hit(-global_transform.basis.x * side, 0.8, "shove")
	car = v
	if courage + Game.hostility * 0.5 > 0.55:
		say("owner")
		_start_fight()
	else:
		say("pulled")
		panic(0.7)


func road_rage() -> void:
	if state != S.DRIVE or car == null or courage + Game.hostility < 0.6:
		return
	var v := car
	if v.ai:
		v.ai.queue_free()
		v.ai = null
	v.hold()
	step_out(v, -1.0)
	say("rage")
	_start_fight()
