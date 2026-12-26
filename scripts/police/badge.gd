class_name Badge extends Node
## Passing for a cop in Free Roam: the uniform, a police car, and how long anybody believes it.
## Uniform and car together are the whole act. One without the other helps a little. Real officers up close wear it down.
const REACH := 23.0                       # how far off a car can be waved over
const SERGEANTS := ["Dooley", "Marchetti", "Brannigan", "Okafor", "Lundy", "Pastore"]
const CODES := ["Lantern", "Maple", "Harbor", "Pigeon", "Gravel", "Thursday"]
const RADIO := {
	"Dooley": "Sergeant Dooley wants everybody's paperwork by six.", "Marchetti": "Sergeant Marchetti says no more meal breaks at the Blue Comet.", "Brannigan": "Sergeant Brannigan is on tonight. Shine something.",
	"Okafor": "All units, Sergeant Okafor would like his chair back.", "Lundy": "Sergeant Lundy has the desk. He has a cold. Be nice.", "Pastore": "Sergeant Pastore has the watch, and an opinion about your boots.",
	"Lantern": "The word tonight is Lantern. Somebody write that down.", "Maple": "The word tonight is Maple. Like the tree.", "Harbor": "The word tonight is Harbor. Don't say it on an open line. I just did.",
	"Pigeon": "The word tonight is Pigeon. I don't pick them.", "Gravel": "The word tonight is Gravel. As in what's in my coffee.", "Thursday": "The word tonight is Thursday. Yes, on a Tuesday.",
}
## Officers who aren't sure.
const COP := {
	"wave": ["Evening.", "Quiet night.", "Go on through.", "Stay dry."],
	"sergeant": ["Who's your sergeant tonight?", "Haven't seen you before. Who are you under?"],
	"code": ["What's the word tonight?", "Give me the word, would you? It's been that kind of week."],
	"right": ["All right. Had to ask.", "Fine. You look tired. We all do.", "Good. Get some sleep."],
	"wrong": ["Huh. Is it?", "That's not what I heard.", "Say that again?"],
	"hat": ["Where's your uniform?", "Plain clothes? In that car?"],
	"blow": ["That's not one of ours!", "Hey! Whose badge is that?", "He's no cop! Stop him!"],
}
const MOVE := ["Move along, folks.", "Nothing to see. Go home.", "All right, break it up."]
const WALK := {
	"greet": ["Officer.", "Evening, officer.", "I didn't do it.", "Is it about the noise?"],
	"answer": ["There's a man sells radios out of a van. You didn't hear it here.", "Nobody's seen anything. Nobody ever has.", "You people were here Tuesday. Same questions.", "Third floor. It's always the third floor.", "It was a tow truck, officer. It's always a tow truck.", "I work nights. I see the inside of a copy room."],
	"spot": ["You want to look over there. That's all I'm saying.", "They think nobody's looking. I'm always looking."],
	"again": ["I told you everything already.", "That's all I've got, officer."],
	"leave": ["All right, all right. We're going.", "Free country. Fine."],
}
## Who is behind the wheel. w: a woman. run: how likely they try to get away. pay: what they offer, 0 when they never would. find: what the trunk makes of it.
const STOPS := {
	"late": {"w": false, "run": 0.0, "pay": 60, "find": 1.0, "say": "I'm late for work. I'm always late for work. Is that illegal?", "papers": "It's a good photo. I had sleep then.", "fact": "Everything is in order. The birthday is today",
		"trunk": "That's my lunch. And yesterday's lunch.", "in": "Two lunches", "bribe": "Sixty. It's my tie money. I don't need a tie.", "go": "Thank you. I'll still be late.", "cuff": "Can you call my boss? He won't believe me."},
	"sleepy": {"w": false, "run": 0.0, "pay": 40, "find": 1.0, "say": "I wasn't asleep. I was resting one eye.", "papers": "Glove box. Under the pillow.", "fact": "The license is real. The pillow has his name on it",
		"trunk": "Blankets. It's a hobby.", "in": "Four blankets and an alarm clock", "bribe": "Take forty. Take the pillow, if you want.", "go": "I'll drive with both.", "cuff": "Is there a bed? Is it a long drive?"},
	"turkeys": {"w": false, "run": 0.0, "pay": 90, "find": 1.7, "say": "Before you ask, they were already dead.", "papers": "I'm in poultry. It says so on the card.", "fact": "A union card, twenty years expired",
		"trunk": "Turkeys. Eleven. It was twelve.", "in": "Eleven frozen turkeys with somebody else's stamp on them", "bribe": "Ninety, and a turkey. Two turkeys.", "go": "Happy whatever's next.", "cuff": "They'll thaw. You know that, right? They'll thaw."},
	"student": {"w": true, "run": 0.05, "pay": 25, "find": 1.0, "say": "Is this real? Are you a real one? I've never been stopped.", "papers": "This is so exciting. Here. And my library card.", "fact": "She is nineteen, and owes the library four dollars",
		"trunk": "It's laundry. I'm going to my mother's.", "in": "A great deal of laundry", "bribe": "I have twenty-five and a bus pass.", "go": "Can I tell people about this?", "cuff": "Behind the back? Like in the movies? Okay!"},
	"lawyer": {"w": true, "run": 0.0, "pay": 0, "find": 1.0, "say": "I'll need your name, your number and the time. It's 9:14.", "papers": "Hold it by the edges.", "fact": "She is an attorney. It says so four times",
		"trunk": "On what grounds? No, go ahead. Say it slowly.", "in": "Case files. One has a police sergeant's name on it", "bribe": "Did you just ask me that? Say it again, toward the tape recorder.", "go": "I'll be writing a letter.", "cuff": "Wonderful. This will pay for the boat."},
	"radios": {"w": false, "run": 0.45, "pay": 170, "find": 1.9, "say": "They're all mine. What? I didn't say anything.", "papers": "My cousin has the papers. My other cousin has the car.", "fact": "The registration is for a boat",
		"trunk": "It's radios. I like radios.", "in": "Thirty car radios, some still playing", "bribe": "A hundred and seventy. And pick a station.", "go": "You're a gentleman. You want a radio?", "cuff": "Turn them off at least. They'll run down."},
	"signal": {"w": false, "run": 0.0, "pay": 20, "find": 1.0, "say": "I've been driving since before there were lights.", "papers": "That's a ration card. Keep looking.", "fact": "The license is older than the car",
		"trunk": "There's a spare in there from 1961. It's still good.", "in": "A spare tire, whitewall", "bribe": "Here's twenty, son. Buy yourself a coat.", "go": "I'll signal. Which side is it on?", "cuff": "My back doesn't go that way. All right. It does."},
	"cousin": {"w": false, "run": 0.30, "pay": 75, "find": 1.0, "say": "It's my cousin's car. He knows. He mostly knows.", "papers": "That's my cousin. We look alike. Hold it further away.", "fact": "The man in the photo has a mustache, and is a woman",
		"trunk": "That's my cousin's stuff.", "in": "Bowling trophies. None of them are his", "bribe": "Seventy-five. It's my cousin's.", "go": "I'll tell him you said hello.", "cuff": "Could you call my cousin?"},
	"nurse": {"w": true, "run": 0.0, "pay": 30, "find": 1.0, "say": "Nineteen hours. I've been up nineteen hours. Write whatever you want.", "papers": "It's on the lanyard. It's always on the lanyard.", "fact": "St. Agnes, night ward. The photo is asleep too",
		"trunk": "Shoes. Comfortable shoes.", "in": "Six pairs of the same shoes", "bribe": "Thirty dollars. Really? All right. Everybody's got something.", "go": "You should have that cough looked at.", "cuff": "Fine. I'll finally sit down."},
	"folded": {"w": false, "run": 0.05, "pay": 120, "find": 1.4, "say": "Officer! License, registration, and a little something for the weather.", "papers": "It's right there. Between the fifties.", "fact": "There may be a license in there as well",
		"trunk": "Nothing you'd want your sergeant to see.", "in": "Fireworks. For a funeral, he says", "bribe": "There we go. Same time next month?", "go": "And you didn't even count it. Class.", "cuff": "You're supposed to take the money! That's how it goes!"},
	"wheels": {"w": false, "run": 1.0, "pay": 210, "find": 1.5, "say": "Okay. Okay! That's as fast as it goes.", "papers": "I don't have any. That's why I was driving like that.", "fact": "No papers, no shoes",
		"trunk": "Don't open that. All right, it's open.", "in": "A cash register, with the drawer still in it", "bribe": "Two hundred and ten. It's not even mine.", "go": "Really? After all that?", "cuff": "I had you at the second light. Admit it."},
	"shirts": {"w": true, "run": 0.0, "pay": 85, "find": 1.3, "say": "They're my husband's shirts. They're going in the river.", "papers": "Married name. For now.", "fact": "She has crossed out the last name with a pen",
		"trunk": "And his golf clubs. The river's deep.", "in": "Nineteen shirts and a set of golf clubs, bent", "bribe": "Take eighty-five. It's his.", "go": "If a man calls about golf clubs, you never saw me.", "cuff": "He'll come and get me. That's the worst part."},
	"tickets": {"w": true, "run": 0.15, "pay": 55, "find": 1.0, "say": "Is this about the tickets? Which ones?", "papers": "I keep them all. It's a collection.", "fact": "Forty-one parking tickets, sorted by color",
		"trunk": "Those are the ones from last year.", "in": "A boot, the kind that goes on a wheel. She took it with her", "bribe": "Fifty-five. Is that more or less than a ticket?", "go": "Do I get one? For the set?", "cuff": "Who's going to move the car? It's street cleaning at eight."},
	"costa": {"w": false, "run": 0.10, "pay": 260, "find": 1.4, "say": "You know whose car this is? Think about it. I'll wait.", "papers": "It says Costa on it. That's all it needs to say.", "fact": "A business card. There is only a name on it",
		"trunk": "Go ahead. Then forget how to count.", "in": "Shoe boxes. They don't rattle", "bribe": "We already pay you people. Fine. Two-sixty.", "go": "Smart. What was your name?", "cuff": "You're new. You must be so new."},
	"offduty": {"w": false, "run": 0.0, "pay": 0, "find": 1.0, "off": true, "say": "Easy. I'm on the job. The Seventh. Who are you under?", "papers": "That's a shield, pal. You've got one just like it. Don't you?", "fact": "It is a real one. It is heavier than yours",
		"trunk": "It's a vest and a bowling ball. Help yourself.", "in": "A vest, a bowling ball, and a real radio", "bribe": "You want money? From me? Say that again.", "go": "You're all right. Fix your collar.", "cuff": "You're cuffing me? Oh, this is going to be a good story."},
}
const ASK := [["papers", "Ask for papers"], ["trunk", "Look in the trunk"], ["bribe", "Take something for the coffee fund"], ["go", "Let them go"], ["cuff", "Arrest them"]]
static var me: Badge
static var lent := false                  # a night of the story has him in it
var suspicion := 0.0
var stay := 0.0                           # seconds in front of real officers
var tick := 0.0
var mine: Vehicle                         # the police car he came in
var stop := {}                            # the car that is being pulled over: v, n, kind, state, t, done
var quiz := {}                            # an officer wants to know something: who, what, rows, t
var pick := 0
var quiz_cd := 22.0
var radio_cd := 0.0
var listen := 0.0                         # seconds with the police radio on
var ahead: Vehicle
var ahead_t := 0.0
var line: Array = []                      # arrested, and on their way somewhere on foot: n, way, car, room
var told := false
var greeted := 0.0
var tip_cd := 0.0
var knocks := 0.0


func _init() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


# ---------------------------------------------------------------- what he looks like

static func here() -> bool:
	return is_instance_valid(me) and me.is_inside_tree() and Game.world != null and Game.world.mission != null and (lent or Game.world.mission.roaming()) and Game.player() != null


static func owned() -> bool:
	return "uniform" in Hideout.data().clothes


## In the uniform, and nobody has the description of it.
static func uniform() -> bool:
	return here() and (lent or Closet.wear() == "uniform" and Closet.burnt() < 0.5)


## The police car he is in, or the one standing near him, unless it is on every radio.
static func wheels() -> Vehicle:
	if not here():
		return null
	var p := Game.world.player
	var v: Vehicle = p.car if p.car else me.mine
	if not is_instance_valid(v) or not v.is_police or v.hp <= 0.0 or known(v) or (p.car == null and v.global_position.distance_to(p.global_position) > 32.0):
		return null
	return v


static func known(v: Vehicle) -> bool:
	return Game.world.police.board.get(v.get_instance_id(), -1) == v.plate


static func full() -> bool:
	return Game.wanted == 0 and uniform() and wheels() != null


## Anything at all: enough for people on the pavement.
static func half() -> bool:
	return Game.wanted == 0 and here() and (uniform() or (Game.world.player.car != null and wheels() != null))


## People don't call the police on the police. An officer who sees it starts to wonder instead, as long as it is small.
static func covers(amount: float, _at: Vector3) -> bool:
	if not half() or amount > (0.6 if full() else 0.42):
		return false
	if Game.world.police.witnesses(Game.player_pos()):
		if not uniform() or amount > 0.45:
			return false
		me.wonder(amount * 0.6)
	return true


# ---------------------------------------------------------------- tonight's answers

static func _seed() -> int:
	return int(Hideout.data().night_no)


static func sergeant() -> String:
	return SERGEANTS[posmod(_seed() * 5 + 1, SERGEANTS.size())]


static func code() -> String:
	return CODES[posmod(_seed() * 5 + 3, CODES.size())]


static func heard() -> Dictionary:
	var d := Hideout.data()
	if not d.has("heard") or int(d.heard.get("night", -1)) != _seed():
		d["heard"] = {"night": _seed()}
	return d.heard


static func learn(what: String) -> void:
	heard()[what] = true


# ---------------------------------------------------------------- how it holds up

func wonder(by: float) -> void:
	suspicion = minf(1.0, suspicion + by * (1.0 + 1.2 * Crimes.heat("badge")))
	if suspicion >= 1.0 and Game.wanted == 0:
		blow()


## What the screen shows: -1 when there is nothing to worry about.
func bar() -> float:
	return suspicion if here() and Game.wanted == 0 and half() and suspicion > 0.015 else -1.0


## They have seen through it.
func blow() -> void:
	close()
	var u := Game.world.police
	var near: Npc = null
	for n in u.officers():
		if real(n) and (near == null or n.dist_to_player() < near.dist_to_player()):
			near = n
	if near and near.dist_to_player() < 40.0:
		near.spoke = 0.0
		Game.shout(near, COP.blow.pick_random(), 2.4, "OFFICER")
	var v := wheels()
	if v:
		u.board[v.get_instance_id()] = v.plate
	if not lent:
		Hideout.data().seen_in["uniform"] = 1.0
		Crimes.warm("badge", 0.18)
	suspicion = 0.0
	stay = 0.0
	_drop_stop()
	Game.set_wanted(2)
	Game.notice.emit("They know you're no cop. The uniform is no good for a while%s" % (", and the car is on every radio" if v else ""))
	Save.keep()
	blown.emit()


signal blown


## An officer who is one: on duty, on their feet or at the wheel.
static func real(n: Npc) -> bool:
	return n.role == "cop" and not n.guest and not n.led and not n.tied and n.state != Npc.S.DOWN


func _physics_process(dt: float) -> void:
	if not Game.playing() or not here():
		return
	var p := Game.world.player
	quiz_cd -= dt
	radio_cd = maxf(0.0, radio_cd - dt)
	tip_cd = maxf(0.0, tip_cd - dt)
	greeted -= dt
	knocks = maxf(0.0, knocks - dt)
	_line(dt)
	if p.car and p.car.is_police:
		mine = p.car
	if Game.wanted > 0 or p.state == Player.State.DOWN:
		if not quiz.is_empty() or stop.get("state", "") == "talk":
			close()
		if not stop.is_empty():
			_drop_stop()
		suspicion = 0.0
		return
	_precinct(dt)
	if p.car and p.car.is_police and p.car.engine_on and p.hotwire <= 0.0: # it talks to itself all night
		listen += dt
		if listen > 14.0 and not Sfx.talking() and not Game.quiet:
			listen = -40.0
			var what := "sergeant" if not heard().has("sergeant") else "code"
			learn(what)
			Game.say("RADIO", RADIO[sergeant() if what == "sergeant" else code()], 3.6)
	if not stop.is_empty():
		_stop(dt)
	tick -= dt
	if tick <= 0.0:
		tick = 0.25
		_look(p, 0.25)
		_people(p)
	if not quiz.is_empty() and quiz.t < 100.0:
		quiz.t -= dt
		if quiz.t <= 0.0:
			_answer(-1)


## Real officers, how close they are, and what there is to see.
func _look(p: Player, dt: float) -> void:
	if not half():
		suspicion = maxf(0.0, suspicion - dt * 0.03)
		return
	if full() and not told and Sidekick.along():
		told = true
		Game.say("DANNY", ["You look like my parole officer.", "Don't turn on the siren. Turn on the siren!"].pick_random(), 2.6)
	var u := Game.world.police
	var rate := 0.0
	var close_: Npc = null
	var gap := 1e9
	for n in u.officers():
		if not real(n):
			continue
		var at := n.car.global_position if n.state == Npc.S.DRIVE and is_instance_valid(n.car) else n.global_position
		var d := at.distance_to(p.where())
		if d > 24.0 or not u._sees(at, 24.0):
			continue
		var r := 0.030 if d < 7.0 else 0.011 if d < 14.0 else 0.003
		rate += (r if d < gap else r * 0.3)
		if d < gap:
			gap = d
			close_ = n
	if close_ == null:
		stay = maxf(0.0, stay - dt * 0.5)
		suspicion = maxf(0.0, suspicion - dt * 0.018)
		return
	stay += dt
	var v := p.car
	if v:
		rate *= 0.45
		if v.hp < 65.0:
			rate += 0.05
		if v.speed > 21.0 and not v.police_lights:
			rate += 0.05
		if not uniform():
			rate += 0.03
	else:
		if wheels() == null:
			rate *= 1.6
		if p.weapon not in ["", "revolver"]:
			rate += 0.14
	if p.haul.who or p.grab.stage != "":
		rate += 0.22
	if p.haul.thing and is_instance_valid(p.haul.thing) and p.haul.thing.hot:
		rate += 0.10
	rate *= 1.0 + stay / 22.0
	wonder(rate * dt)
	if quiz_cd < 0.0 and quiz.is_empty() and uniform() and stop.is_empty() and gap < (6.5 if v else 5.0) and close_.state != Npc.S.DRIVE and (v == null or absf(v.speed) < 1.5) and p.can_act() and p.haul.who == null:
		ask(close_)


## A bang while one of them is watching.
func crashed(force: float) -> void:
	if force > 3.0 and half() and knocks <= 0.0 and Game.world.police.officers().any(func(n: Npc) -> bool: return real(n) and Game.world.police._sees(n.global_position, 30.0)):
		knocks = 1.5
		wonder(clampf(force * 0.025, 0.08, 0.3))


# ---------------------------------------------------------------- questions

func ask(n: Npc, what := "") -> void:
	quiz_cd = randf_range(45.0, 80.0) * (1.0 - 0.4 * Crimes.heat("badge"))
	if what == "":
		what = ["sergeant", "code"].pick_random()
	var right := sergeant() if what == "sergeant" else code()
	var rows := (SERGEANTS if what == "sergeant" else CODES).filter(func(q: String) -> bool: return q != right)
	rows.shuffle()
	rows = rows.slice(0, 2)
	rows.insert(randi() % 3, right)
	quiz = {"who": n, "what": what, "right": right, "rows": rows, "t": 9.0}
	pick = 0
	n.spoke = 0.0
	Game.shout(n, COP[what].pick_random(), 2.6, "OFFICER")
	Game.world.player.locked_input = true
	Hints.tell("badge")


## Somebody else has a question, with answers of their own.
func put(n: Npc, rows: Array, done: Callable) -> void:
	quiz = {"who": n, "what": "", "right": "", "rows": rows, "t": 1e9, "done": done}
	pick = 0
	Game.world.player.locked_input = true
	Hints.tell("badge")


func _answer(i: int) -> void:
	var q := quiz
	quiz = {}
	Game.world.player.locked_input = stop.get("state", "") == "talk"
	if q.has("done"):
		q.done.call(i)
		return
	if not is_instance_valid(q.who):
		return
	var good: bool = i >= 0 and q.rows[i] == q.right
	q.who.spoke = 0.0
	Game.shout(q.who, COP["right" if good else "wrong"].pick_random(), 2.0, "OFFICER")
	if good:
		learn(q.what)
		suspicion = maxf(0.0, suspicion - 0.25)
		stay = 0.0
	else:
		wonder(0.45)


## The list on the screen: [words, whether it can be done, whether it is picked].
func choices() -> Array:
	var out := []
	if quiz.has("done"):
		for i in quiz.rows.size():
			out.append([quiz.rows[i], true, i == pick])
		return out
	if not quiz.is_empty():
		for i in 3:
			var q: String = quiz.rows[i]
			out.append(["%s%s" % ["Sergeant " + q if quiz.what == "sergeant" else q, ".  You heard that one" if q == quiz.right and heard().has(quiz.what) else ""], true, i == pick])
		return out
	if stop.get("state", "") != "talk" or stop.wait > 0.0:
		return []
	for i in ASK.size():
		out.append([ASK[i][1], _can(ASK[i][0]), i == pick])
	return out


func _can(what: String) -> bool:
	return what not in stop.done and (what != "cuff" or _seat(wheels()) >= 0)


## The numbers pick, so do up, down and the usual key. Called while on foot; true when it has the player's attention.
static func busy(p: Player) -> bool:
	if not here() and (not is_instance_valid(me) or me.quiz.is_empty()):
		return false
	return me._busy(p)


func _busy(p: Player) -> bool:
	if not quiz.is_empty():
		p.velocity = Vector3.ZERO
		if is_instance_valid(quiz.who):
			_face(p, quiz.who.eye())
			if quiz.who.state == Npc.S.WAIT:
				quiz.who._turn_to(p.global_position, get_physics_process_delta_time())
		_menu(quiz.rows.size(), _answer)
		return true
	if _riders_out(p):
		return true
	if stop.is_empty() or stop.state not in ["stand", "talk"]:
		return false
	var v: Vehicle = stop.v
	if stop.state == "stand":
		if v.door_pos(-1.0).distance_to(p.global_position) > 1.7 or not p.can_act() or p.haul.who or p.haul.thing or p.grab.stage != "":
			return false
		p.prompt = "Talk to the driver"
		p.prompt_action = "interact"
		if Input.is_action_just_pressed("interact"):
			stop.state = "talk"
			stop.wait = 1.6
			pick = 0
			p.locked_input = true
			p.draw("")
			_says("say")
		return true
	p.velocity = Vector3.ZERO
	p.prompt = ""
	_face(p, v.to_global(Vector3(-0.35, float(v.d.belt) + 0.18, float(v.d.driver[2]))))
	stop.wait -= get_physics_process_delta_time()
	if stop.wait <= 0.0:
		_menu(ASK.size(), func(i: int) -> void: if i >= 0 and _can(ASK[i][0]): choose(ASK[i][0]))
	return true


func _menu(n: int, act: Callable) -> void:
	for i in n:
		if Input.is_action_just_pressed("view%d" % (i + 1)):
			act.call(i)
			return
	if Input.is_action_just_pressed("back"):
		pick = (pick + 1) % n
		Sfx.ui("ui", -18.0, 1.5)
	elif Input.is_action_just_pressed("fwd"):
		pick = (pick + n - 1) % n
		Sfx.ui("ui", -18.0, 1.5)
	elif Input.is_action_just_pressed("interact"):
		act.call(pick)


func _face(p: Player, at: Vector3) -> void:
	var to := at - p.cam.eye.origin
	var k := 1.0 - exp(-get_physics_process_delta_time() * 6.0)
	p.cam.yaw = lerp_angle(p.cam.yaw, atan2(-to.x, -to.z), k)
	p.cam.pitch = lerpf(p.cam.pitch, atan2(to.y, Vector2(to.x, to.z).length()), k)


## Whatever is being asked, it is over.
func close() -> void:
	if not quiz.is_empty() or stop.get("state", "") == "talk":
		Game.world.player.locked_input = false
	quiz = {}
	if stop.get("state", "") == "talk":
		stop.state = "stand"


# ---------------------------------------------------------------- pulling somebody over

## At the wheel. After everything else that wants a key.
func drive(p: Player, dt: float) -> void:
	var v := p.car
	if not v.is_police or Game.wanted > 0 and stop.is_empty() and radio_cd > 0.0:
		return
	if not quiz.is_empty(): # asked through the window
		_menu(quiz.rows.size(), _answer)
		return
	if stop.is_empty() and Game.wanted == 0 and uniform() and not known(v):
		var o := _before(v)
		ahead_t = ahead_t + dt if o == ahead and o != null else 0.0
		ahead = o
		if o and p.prompt == "" and ahead_t > 0.35:
			p.prompt = "Pull them over"
			p.prompt_action = "shove"
			if Input.is_action_just_pressed("shove") or (v.police_lights and ahead_t > 1.6):
				pull(o)
			return
	if stop.get("state", "") == "stand" and p.prompt == "" and v.global_position.distance_to(stop.v.global_position) < 30.0 and absf(v.speed) < 1.0:
		p.prompt = "Get out and walk up to them"
		return
	if p.prompt == "" and radio_cd <= 0.0 and (stop.is_empty() or Game.wanted > 0):
		_send(p)


## The car in front, going the same way.
func _before(v: Vehicle) -> Vehicle:
	var best: Vehicle = null
	var far := REACH
	for o: Variant in Game.world.traffic.cars:
		if not is_instance_valid(o) or o == v or not (o.ai is TrafficDriver) or not (o.driver is Npc) or float(o.d.length) > 6.6 or o.has_meta("stopped"):
			continue
		var l := v.to_local(o.global_position)
		if l.z < -3.5 and -l.z < far and absf(l.x) < 2.4 and (-o.global_basis.z).dot(-v.global_basis.z) > 0.7:
			far = -l.z
			best = o
	return best


static func sort_for(n: Npc) -> String:
	var w := n.human.key.begins_with("woman")
	var list := STOPS.keys().filter(func(q: String) -> bool: return STOPS[q].w == w and q not in recent)
	if list.is_empty():
		recent.clear()
		return sort_for(n)
	return list.pick_random()


static var recent: Array = []


func pull(o: Vehicle, kind := "") -> void:
	var n := o.driver as Npc
	if kind == "":
		kind = sort_for(n)
	recent.append(kind)
	if recent.size() > 9:
		recent.pop_front()
	var v := Game.world.player.car
	v.police_lights = true
	v.hush = false
	o.set_meta("stopped", true)
	o.keep = true
	n.keep = true
	stop = {"v": o, "n": n, "kind": kind, "state": "go", "t": 0.0, "done": [], "wait": 0.0, "found": false}
	if randf() < float(STOPS[kind].run):
		stop.state = "run"
		o.ai.queue_free()
		var r := Runner.new()
		r.setup(o, Game.world.police)
		r.fleeing = true
		r.top = 17.0
		o.ai = r
		o.add_child(r)
		Game.notice.emit("They aren't stopping")
	else:
		(o.ai as TrafficDriver).pulled = 0.01
	Hints.tell("pull", true)


func _stop(dt: float) -> void:
	var v: Variant = stop.v
	var p := Game.world.player
	if not is_instance_valid(v) or not is_instance_valid(stop.n) or v.hp <= 0.0:
		if stop.state == "talk":
			close()
		stop = {}
		return
	stop.t += dt
	var gap: float = v.global_position.distance_to(p.where())
	if v.driver != stop.n and stop.state not in ["cuff"]: # dragged out, or gone
		_drop_stop()
		return
	match stop.state:
		"go":
			if absf(v.speed) < 0.3 and stop.t > 1.0 and v.ai.pulled > 2.0:
				_standing(v)
			elif gap > 90.0:
				_drop_stop()
		"run":
			var r: Runner = v.ai
			if stop.t > 38.0 and gap < 45.0: # loses heart
				r.arrived = true
			if r.arrived and absf(v.speed) < 0.5:
				_standing(v)
			elif gap > 170.0:
				Game.notice.emit("They got away")
				_drop_stop()
		"stand":
			if p.car and p.car.is_police and absf(p.car.speed) < 1.0:
				p.car.hush = true
			if gap > 60.0 or stop.t > 150.0:
				_drop_stop()


func _standing(v: Vehicle) -> void:
	v.hold()
	stop.state = "stand"
	stop.t = 0.0


## They drive on, and wonder what that was.
func _drop_stop() -> void:
	if stop.is_empty():
		return
	if stop.state == "talk":
		Game.world.player.locked_input = false
	var v: Variant = stop.v
	var n: Variant = stop.n
	stop = {}
	if is_instance_valid(mine):
		mine.police_lights = Game.wanted > 0 and mine.driver is Npc
		mine.hush = false
	if is_instance_valid(v):
		v.keep = false
		if is_instance_valid(n) and v.driver == n:
			if v.ai is TrafficDriver:
				v.ai.pulled = 0.0
			else:
				if v.ai:
					v.ai.queue_free()
				var d := TrafficDriver.new()
				var f: Vector3 = -v.global_basis.z
				d.setup(v, Game.world.traffic, Vector3(signf(f.x), 0, 0) if absf(f.x) > absf(f.z) else Vector3(0, 0, signf(f.z)))
				v.ai = d
				v.add_child(d)
	if is_instance_valid(n) and not n.tied:
		n.keep = false


func _says(what: String) -> void:
	var n: Npc = stop.n
	n.spoke = 0.0
	Game.shout(n, STOPS[stop.kind][what], 3.0)


func choose(what: String) -> void:
	var k: Dictionary = STOPS[stop.kind]
	stop.done.append(what)
	stop.wait = 2.6
	_says(what)
	var worth := Crimes.worth("badge")
	match what:
		"papers":
			Game.subtitle.emit("", k.fact, 3.4)
			if k.get("off", false) and quiz.is_empty(): # he is one himself
				stop.wait = 3.4
				_off_duty()
		"trunk":
			stop.found = true
			var v: Vehicle = stop.v
			Game.world.player.haul.open_part(v, "trunk", true)
			Game.subtitle.emit("", k["in"], 3.4)
			stop.wait = 3.2
			_shut_later(v)
			if k.get("off", false):
				wonder(0.15)
		"bribe":
			if int(k.pay) <= 0:
				wonder(0.5 if k.get("off", false) else 0.3)
				return
			var sum := maxi(5, roundi(float(k.pay) * (float(k.find) if stop.found else 1.0) * worth / 5.0) * 5)
			Save.earn(sum, "The coffee fund")
			Game.stats["bribes"] = int(Game.stats.get("bribes", 0)) + sum
			Game.notice.emit("$%d for the coffee fund" % sum)
			Sfx.ui("ui", -8.0, 1.3)
			_over(0.09)
		"go":
			Save.known = maxf(0.0, Save.known - 0.02)
			if k.get("off", false):
				suspicion = maxf(0.0, suspicion - 0.2)
			_over(0.03)
		"cuff":
			_arrest(k)


func _shut_later(v: Vehicle) -> void:
	await get_tree().create_timer(3.0, false, true).timeout
	if is_instance_valid(v):
		v.visual.doors().shut_all()


func _off_duty() -> void:
	await get_tree().create_timer(2.4, false, true).timeout
	if stop.get("state", "") == "talk" and is_instance_valid(stop.n) and Game.wanted == 0:
		ask(stop.n)


func _over(by: float) -> void:
	Crimes.warm("badge", by)
	Game.stats["stops"] = int(Game.stats.get("stops", 0)) + 1
	close()
	_drop_stop()
	Save.keep()


# ---------------------------------------------------------------- arrests

## The first free place on the back seat, or -1.
static func _seat(v: Vehicle) -> int:
	if v == null or not v.d.has("bench"):
		return -1
	for s: int in [3, 2, 4]:
		if not v.get_children().any(func(c: Node) -> bool: return c is Npc and int(c.seat) == s) and Game.world.player.haul._aboard(v, "seat").is_empty():
			return s
	return -1


static func riders(v: Vehicle) -> Array:
	return v.get_children().filter(func(c: Node) -> bool: return c is Npc and c.seat >= 2.0 and c.has_meta("arrested"))


func _arrest(k: Dictionary) -> void:
	var v: Vehicle = stop.v
	var n: Npc = stop.n
	var car := wheels()
	close()
	stop = {}
	Crimes.warm("badge", 0.06)
	Game.stats["stops"] = int(Game.stats.get("stops", 0)) + 1
	if k.get("off", false):
		wonder(0.35)
	v.keep = false
	v.locked = false
	if v.ai:
		v.ai.queue_free()
		v.ai = null
	n.step_out(v, -1.0)
	v.hold()
	v.engine_on = false
	Sfx.at("door_open", v.global_position, -3.0)
	_led(n)
	n.global_position.y = 0.05
	var to := v.global_position - n.global_position
	n.facing = atan2(-to.x, -to.z)
	line.append({"n": n, "car": car, "way": [], "t": 0.0, "do": "turn", "face": n.facing})


func _led(n: Npc) -> void:
	n.keep = true
	n.led = true
	n.state = Npc.S.WAIT
	n.timer = 1e9
	n.collision_layer = 0
	n.collision_mask = 0
	n.set_meta("arrested", true)


## Hands behind the back, in steel.
static func cuffed(n: Npc) -> void:
	n.human.bind(true, true)
	for s: String in ["L", "R"]:
		var o := 1.0 if s == "R" else -1.0
		n.human.arm(s, Vector3(o * 0.07, 0.96, 0.17), 1.0, {"fist": 0.4, "dir": Vector3(-o * 0.5, -1, 0.1), "palm": Vector3(0, 0, -1), "pole": Vector3(o * 0.9, 0.2, 0.7)})


func _line(dt: float) -> void:
	for e: Dictionary in line.duplicate():
		if not is_instance_valid(e.n) or e.n.state != Npc.S.WAIT:
			if is_instance_valid(e.n):
				e.n.led = false
			line.erase(e)
			continue
		var n: Npc = e.n
		e.t += dt
		match e.do:
			"turn":
				n.human.play("idle")
				n.rotation.y = lerp_angle(n.rotation.y, e.face, 1.0 - exp(-dt * 7.0))
				if e.t > 1.3 and not n.tied:
					n.tied = true
					n.mine = true
					cuffed(n)
					var g := Folks.file(n)
					if g not in Hideout.data().out:
						Hideout.data().out.append(g)
					Sfx.at("lock", n.eye() + Vector3.DOWN * 0.6, -8.0, 1.3, 3.0)
					Game.stats.taken = int(Game.stats.get("taken", 0)) + 1
				if e.t > 2.6:
					e.do = "car"
					e.t = 0.0
			"car":
				var v: Variant = e.car
				if not is_instance_valid(v) or v.global_position.distance_to(n.global_position) > 45.0 or v.hp <= 0.0 or e.t > 30.0: # nobody is watching them any more
					_free(n)
					line.erase(e)
					continue
				var door: Vector3 = v.to_global(Vector3(-(float(v.d.half_width) + 0.55), 0, float(v.d.bench[1]) - 0.1))
				if absf(v.speed) > 0.6:
					n.human.play("idle")
				elif n.march(door, dt, 1.35) or Vector2(door.x - n.global_position.x, door.z - n.global_position.z).length() < 0.4:
					var s := _seat(v)
					if s < 0:
						_free(n)
						line.erase(e)
						continue
					Sfx.at("door_open", door, -5.0)
					n.human.free_arm("L")
					n.human.free_arm("R")
					n.led = false
					n.ride(v, s)
					Sfx.at("door_close", door, -4.0, 1.0)
					line.erase(e)
			"room":
				if e.way.is_empty():
					line.erase(e)
					n.led = false
					n.remove_meta("arrested")
					n.human.bind(false)
					n.human.free_arm("L")
					n.human.free_arm("R")
					Hideout.me.guests.put(n, e.room)
					continue
				Helper.doors(n, e.way[0])
				if n.march(e.way[0], dt, 1.5):
					e.way.pop_front()
	_unload()


func _free(n: Npc) -> void:
	n.led = false
	n.keep = false
	n.tied = false
	n.human.bind(false)
	n.human.free_arm("L")
	n.human.free_arm("R")
	n.remove_meta("arrested")
	if n.has_meta("file"):
		Guests.let_go(n.get_meta("file"), n.global_position)
	n.collision_layer = 4
	n.collision_mask = 1 | 2 | 4 | 8
	n.state = Npc.S.WAIT
	n.timer = 0.0
	n.panic(0.0)


## In the garage they get out by themselves and look for the stairs.
func _unload() -> void:
	var v := mine
	if not is_instance_valid(v) or absf(v.speed) > 0.3 or not Garage.inside(v.global_position) or not Hideout.owned() or not is_instance_valid(Hideout.me):
		return
	for n: Npc in riders(v):
		if line.any(func(e: Dictionary) -> bool: return e.do == "room" and e.t < 1.2):
			return
		var used := line.filter(func(e: Dictionary) -> bool: return e.do == "room").map(func(e: Dictionary) -> int: return e.room)
		var room := -1
		for i in Hideout.rooms():
			if Hideout.guest_in(i).is_empty() and i not in used:
				room = i
				break
		var chair := false
		if room < 0:
			for i in Furnish.SPARE.size():
				if Hideout.guest_in(Guests.FLOOR + i).is_empty() and Guests.FLOOR + i not in used:
					room = Guests.FLOOR + i
					chair = true
					break
		if room < 0:
			if not v.has_meta("nowhere"):
				v.set_meta("nowhere", true)
				Game.notice.emit("Every room is taken. They wait in the car")
			return
		n.step_out(v, -1.0 if n.seat == 2.0 else 1.0)
		n.global_position.y = v.global_position.y
		_led(n)
		cuffed(n)
		Sfx.at("door_open", v.global_position, -5.0)
		var way := []
		if chair:
			var c: Vector2 = Furnish.SPARE[room - Guests.FLOOR]
			way = [Warehouse.at(16.0, 2.0), Warehouse.at(c.x, c.y)]
		else:
			var d: Vector2 = Warehouse.cell_door(room)[0]
			way = Guests.WAY_IN.map(func(q: Vector2) -> Vector3: return Warehouse.at(q.x, q.y))
			way.append_array([Warehouse.at(Guests.WAY_ON[0][0].x, 19.0), Warehouse.at(d.x, 19.0), Warehouse.at(d.x, d.y + (-0.6 if room < 5 else 0.6)), Warehouse.cell_mid(room)])
		line.append({"n": n, "car": v, "way": way, "t": 0.0, "do": "room", "room": room})
		return


# ---------------------------------------------------------------- on foot

## After everything else that wants a key. True when it has the player's attention.
func foot(p: Player) -> bool:
	if p.prompt != "" or not p.can_act() or p.action != "" or p.blocking or p.weapon != "" or Game.wanted > 0 or Garage.holds(p.global_position):
		return false
	if not uniform():
		return false
	var crowd: Array[Npc] = []
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and _idle(n) and n.dist_to_player() < 8.0 and not n.has_meta("sent"):
			crowd.append(n)
	if crowd.size() >= 3:
		p.prompt = "Tell them to move along"
		p.prompt_action = "interact"
		if Input.is_action_just_pressed("interact"):
			move_along()
		return true
	var n := Game.world.crowd.nearest_in_front(p.global_position, p.forward(), 2.3, 0.8)
	if n == null or not _idle(n):
		return false
	p.prompt = "Ask them something"
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		question(n)
	return true


func _idle(n: Npc) -> bool:
	return n.role == "ped" and n.state in [Npc.S.WALK, Npc.S.WAIT] and not n.led and not n.guest and not n.tied and n.visible and (not n.keep or n.has_meta("regular"))


func move_along() -> void:
	Game.say("NICK", MOVE.pick_random(), 1.8, true)
	var said := false
	for n in Game.world.crowd.npcs:
		if is_instance_valid(n) and _idle(n) and n.dist_to_player() < 15.0:
			n.state = Npc.S.WALK
			n.pace = randf_range(1.9, 2.3)
			Game.world.crowd.turn_back(n)
			n.set_meta("sent", true)
			if not said:
				said = true
				n.spoke = 0.0
				Game.shout(n, WALK.leave.pick_random(), 2.0)


func question(n: Npc) -> void:
	n.state = Npc.S.WAIT
	n.timer = 3.5
	n._turn_to(Game.player_pos(), 1.0)
	n.spoke = 0.0
	if n.has_meta("asked_by"):
		Game.shout(n, WALK.again.pick_random(), 2.0)
		return
	n.set_meta("asked_by", true)
	if tip_cd <= 0.0 and randf() < 0.45 and not lent:
		tip_cd = 200.0
		Game.shout(n, WALK.spot.pick_random(), 2.4)
		var g := Folks.file(n)
		var t := Tips.make({"secret": "crime", "name": g.name, "id": g.id}, false)
		Tips.pin(t)
		Game.notice.emit("It's on the planning wall")
		return
	Game.shout(n, WALK.answer.pick_random(), 2.8)


## They make room, and now and then one says so.
func _people(p: Player) -> void:
	if p.car or not uniform() or Vector3(p.velocity.x, 0, p.velocity.z).length() < 0.8:
		return
	for n in Game.world.crowd.npcs:
		if not is_instance_valid(n) or not _idle(n) or n.dist_to_player() > 3.2:
			continue
		var to := (n.global_position - p.global_position) * Vector3(1, 0, 1)
		if to.normalized().dot(p.forward()) < 0.5:
			continue
		var side := p.forward().cross(Vector3.UP)
		n.knock = side * (1.6 if to.dot(side) >= 0.0 else -1.6)
		if greeted <= 0.0 and not Sfx.talking():
			greeted = randf_range(14.0, 30.0)
			Game.shout(n, WALK.greet.pick_random(), 1.8)


## Beside the police car, somewhere that isn't the garage: they can be let out again.
func _riders_out(p: Player) -> bool:
	if not is_instance_valid(mine) or not p.can_act() or p.haul.who or p.haul.thing or p.grab.stage != "" or absf(mine.speed) > 0.3 or p.global_position.distance_to(mine.global_position) > 3.4:
		return false
	var list := riders(mine)
	if list.is_empty():
		return false
	var l := mine.to_local(p.global_position)
	if l.z < float(mine.d.bench[1]) - 0.5 or l.z > float(mine.d.bench[1]) + 0.9 or (mine.global_position - p.global_position).normalized().dot(p.forward()) < 0.2:
		return false
	p.prompt = "Take them out. %s to let them go" % Controls.label("shove")
	p.prompt_action = "interact"
	var n: Npc = list.back()
	if Input.is_action_just_pressed("interact"):
		n.step_out(mine, signf(l.x))
		n.human.bind(false)
		n.human.bind(true)
		n.remove_meta("arrested")
		n.keep = false
		n.go_limp(randf_range(6.0, 12.0))
		p.haul.pick(n)
	elif Input.is_action_just_pressed("shove"):
		n.step_out(mine, signf(l.x))
		_free(n)
	return true


# ---------------------------------------------------------------- the radio

## A real patrol sent somewhere it isn't needed.
func _send(p: Player) -> void:
	var u := Game.world.police
	if Game.wanted > 0 and (u.sees_player or not uniform() or Game.wanted > 2):
		return
	var some := u.units.filter(func(v: Variant) -> bool: return is_instance_valid(v) and v.ai is PoliceDriver and not v.ai.post and v.driver and v.global_position.distance_to(p.where()) < 130.0)
	if some.is_empty():
		return
	p.prompt = "Send the patrol somewhere else"
	p.prompt_action = "shove"
	if not Input.is_action_just_pressed("shove"):
		return
	radio_cd = 240.0
	send(some)


func send(some: Array) -> void:
	var at := Game.player_pos()
	var far := City.held(Vector3(City.avenue_x(at.x + (300.0 if at.x < 0.0 else -300.0)), 0, City.street_z(at.z + (220.0 if at.z < 0.0 else -220.0))))
	Game.say("NICK", ["All units. Somebody's stealing a bus by the river.", "Noise complaint, far side of town. It's a goose. Bring everybody."].pick_random(), 2.8, true)
	Sfx.at("lock", at, -12.0, 1.8, 3.0)
	for v: Vehicle in some:
		v.ai.beat = far
		v.ai.curious = 0.0
		v.ai.replan = 0.0
		v.ai.search = far
	Crimes.warm("badge", 0.05)
	if Game.wanted > 0:
		Game.world.police.last_seen = far
		Game.world.police.known = -1
		Game.unseen = maxf(Game.unseen, 4.0)
	Game.notice.emit("They're on their way to %s" % Crime.where(far))


## Blue lights and siren, one key for all of it.
func switch(v: Vehicle) -> void:
	if v.police_lights:
		v.police_lights = false
		v.lights_on = false
	elif v.lights_on:
		v.police_lights = true
		v.hush = false
	else:
		v.lights_on = true


# ---------------------------------------------------------------- where they are used to it

## Lifts a hand, and lets it drop again.
static func salute(n: Npc) -> void:
	if n.human.umbrella or n.gun != "":
		return
	n.human.arm("R", Vector3(0.30, 1.62, -0.24), 1.0, {"fist": 0.05, "dir": Vector3(0.1, 1.0, -0.1), "palm": Vector3(0, 0, -1), "pole": Vector3(1, -0.8, 0.1)})
	await Game.get_tree().create_timer(1.3, false, true).timeout
	if is_instance_valid(n):
		n.human.free_arm("R")


## A police car at a checkpoint. True when that settles it.
func at_check(c: Checkpoint, v: Vehicle, gap: float) -> bool:
	if known(v) or (Closet.wear() == "uniform" and Closet.burnt() >= 0.5 and not lent):
		if gap < 20.0:
			c._break_up("car" if known(v) else "badge")
		return true
	if not uniform() or c.state != "wait":
		return false
	if gap > 17.0:
		return false
	if c.cleared:
		return true
	if v.hp < 50.0 or suspicion > 0.55 or randf() < 0.10 + 0.5 * Crimes.heat("badge"): # not just like that
		c.state = "badge"
		c.timer = 0.0
		Game.shout(c.men[0], "Hold up a second.", 2.0, "OFFICER")
		return true
	c._clear(true)
	return true


## He stands in front of an officer with a question.
func check_talk(c: Checkpoint, v: Vehicle, gap: float, a: float, dt: float) -> void:
	c.timer += dt
	var p := Game.world.player
	if c.has_meta("asked"):
		if quiz.is_empty():
			c.remove_meta("asked")
			if Game.wanted == 0:
				c._clear(true)
		return
	if gap > 26.0 or c.timer > 14.0 or (c.from != 0.0 and signf(a) != c.from and absf(a) > 4.5):
		wonder(0.5)
		c._clear(true)
		return
	if v.linear_velocity.length() < 1.2 and gap < Checkpoint.STOP + 3.0:
		c.set_meta("asked", true)
		ask(c.men[0])
		if v.hp < 50.0:
			wonder(0.2)
	elif p.prompt == "":
		p.prompt = "Stop at the officer"
		p.prompt_action = ""


## The 7th Precinct, the cell it stands in, and what hangs out behind it.
const PRECINCT := Halls.STATION
var post := {}                            # what stands there now
var post_cd := 0.0


static func ground(cell: Vector2i, at: Vector3) -> Vector3:
	return Transform3D(Basis(Vector3.UP, PI if City.turned(cell) else 0.0), City.cell_pos(cell)) * at


static func laundry() -> Vector3:
	return ground(PRECINCT, Halls.station(6.4, 15.4, 0.15))


func _precinct(dt: float) -> void:
	post_cd -= dt
	if post_cd > 0.0 or lent:
		return
	post_cd = 0.5
	var gap := Game.player_pos().distance_to(City.cell_pos(PRECINCT))
	if gap > 170.0 and not post.is_empty():
		for q: Variant in post.men:
			if is_instance_valid(q) and not q.tied and q.lies_in == null and not q.held:
				Game.world.crowd.npcs.erase(q)
				q.queue_free()
		if is_instance_valid(post.car) and not post.car.stolen and not post.car.hitched:
			Game.world.traffic.remove(post.car)
		post = {}
	elif gap < 130.0 and post.is_empty():
		var turn := PI if City.turned(PRECINCT) else 0.0
		var men := []
		for e: Array in [[Halls.station(8.2, -1.9, 0.15), PI * 1.6], [Halls.station(6.7, -2.3, 0.15), PI * 0.45]]:
			var n := Game.world.crowd.spawn_at(Crowd.COP, "cop", ground(PRECINCT, e[0]))
			n.state = Npc.S.WAIT
			n.timer = 1e9
			n.keep = true
			n.facing = e[1] + turn
			n.rotation.y = n.facing
			men.append(n)
		var car: Vehicle = null
		var at := ground(PRECINCT, Halls.station(15.0, -6.4, 0.05))
		if not Game.world.traffic.cars.any(func(o: Variant) -> bool: return is_instance_valid(o) and o.global_position.distance_to(at) < 5.0):
			car = Game.world.police.make_unit("marked", Transform3D(Basis(Vector3.UP, PI * 0.5 + turn), at))
			car.locked = true
			car.hold()
		post = {"men": men, "car": car}
		if not is_instance_valid(rack):
			_rack()


static var rack: Node3D
## A laundry cart with uniforms hanging from its rail.
func _rack() -> void:
	rack = Node3D.new()
	var k := Kit.new()
	var st := Props.steel()
	var cloth := Mat.surf("denim", 2.0, Color(0.05, 0.07, 0.14))
	k.rbox(Mat.surf("plaster", 1.4, Color(0.62, 0.60, 0.54), {"grime": 0.4}), Vector3(-0.85, 0.16, -0.34), Vector3(1.7, 0.42, 0.68), 0.04)
	for x: float in [-0.85, 0.85]:
		k.tube(st, PackedVector3Array([Vector3(x, 0.10, 0), Vector3(x, 1.78, 0)]), 0.02, 6)
		for z: float in [-0.28, 0.28]:
			k.cbox(Props.rubber(), Vector3(x * 0.92, 0.07, z), Vector3(0.06, 0.14, 0.14))
	k.tube(st, PackedVector3Array([Vector3(-0.85, 1.78, 0), Vector3(0.85, 1.78, 0)]), 0.02, 6)
	for i in 6:
		var x := -0.65 + i * 0.25
		k.tube(st, PackedVector3Array([Vector3(x, 1.78, 0), Vector3(x, 1.68, 0)]), 0.006, 4)
		k.rbox(cloth, Vector3(x - 0.035, 0.98, -0.24), Vector3(0.07, 0.68, 0.48), 0.03)
		k.rbox(cloth, Vector3(x - 0.03, 1.0, -0.36), Vector3(0.06, 0.52, 0.12), 0.03)
		k.cbox(Mat.emissive(Color(0.9, 0.7, 0.25), 0.25), Vector3(x + 0.04, 1.48, 0.10), Vector3(0.012, 0.06, 0.05))
	k.commit(rack, "rack", false, 60.0)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.84, 0.6)
	l.light_energy = 2.4
	l.omni_range = 5.0
	l.position = Vector3(0, 2.7, -0.2)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	rack.add_child(l)
	Game.world.add_child(rack)
	rack.global_transform = Transform3D(Basis(Vector3.UP, 0.0 if City.turned(PRECINCT) else PI), laundry())


## Behind the precinct: a cart of clean uniforms. True when it has the player's attention.
func cart(p: Player) -> bool:
	if owned() or p.car or p.haul.who or p.haul.thing or lent or p.global_position.distance_to(laundry()) > 1.9:
		return false
	p.prompt = "Take a uniform out of the laundry"
	p.prompt_action = "interact"
	if Input.is_action_just_pressed("interact"):
		get_uniform("It's clean. It nearly fits")
	return true


func get_uniform(words: String) -> void:
	var d := Hideout.data()
	if "uniform" not in d.clothes:
		d.clothes.append("uniform")
	Sfx.at("bodyfall_2", Game.player_pos(), -14.0, 1.5, 3.0)
	Game.notice.emit(words + ". It hangs in the closet upstairs")
	Hints.tell("uniform", true)
	Save.keep()


## Off somebody who won't need it tonight.
static func may_strip(n: Npc) -> bool:
	return here() and not lent and n.role == "cop" and not owned() and not n.has_meta("stripped")


func strip(n: Npc) -> void:
	n.set_meta("stripped", true)
	n.human.plain()
	get_uniform("He can keep the shoes")
