class_name Brawler extends RefCounted
## Fighting with the whole body, laid over the mocap: a stance with one foot forward that shifts its weight,
## feet that stand where they stand and step when the body leaves them behind, blows that start in the hips,
## and a body that gives way in the direction it is hit.
##
## A blow is a row of poses. In each: hip and chest are turns (to the left is positive), drop how far the hips sink,
## fwd and side how far they shift, lean and tilt the bend of the back, fl and fr how far ahead the feet stand, L and R the hands
## (right, up, ahead).
const STANCE := {"drop": .075, "fwd": .0, "side": .0, "hip": -.38, "chest": -.12, "lean": .12, "tilt": .0, "fl": .20, "fr": -.20, "heel": .12, "L": Vector3(-.13, 1.42, .38), "R": Vector3(.13, 1.40, .25)}
const GUARD := {"drop": .11, "lean": .20, "chest": .05, "L": Vector3(-.09, 1.52, .27), "R": Vector3(.09, 1.50, .25)}
## Every blow lands at 0.5, wherever that is in seconds.
const MOVES := {
	"jab": [[.22, {"hip": -.28, "chest": .02, "fwd": -.03, "drop": .09, "L": Vector3(-.17, 1.38, .28)}], [.5, {"hip": -.60, "chest": -.38, "fwd": .14, "drop": .09, "lean": .16, "L": Vector3(-.01, 1.52, .82), "R": Vector3(.10, 1.47, .22), "fl": .36}], [.60, {"hip": -.58, "chest": -.36, "fwd": .13, "lean": .16, "L": Vector3(-.02, 1.50, .74), "R": Vector3(.10, 1.47, .22), "fl": .34}]],
	"cross": [[.26, {"hip": -.62, "chest": -.32, "fwd": -.06, "drop": .11, "lean": .08, "R": Vector3(.21, 1.36, .10)}], [.5, {"hip": .34, "chest": .50, "fwd": .18, "drop": .11, "lean": .20, "tilt": .05, "heel": .75, "R": Vector3(.0, 1.52, .84), "L": Vector3(-.12, 1.47, .22), "fl": .34}], [.62, {"hip": .38, "chest": .54, "fwd": .18, "drop": .11, "lean": .22, "heel": .75, "R": Vector3(-.03, 1.48, .74), "L": Vector3(-.12, 1.47, .22), "fl": .34}]],
	"hook": [[.30, {"hip": .10, "chest": .32, "drop": .15, "side": -.05, "tilt": .10, "L": Vector3(-.40, 1.34, .10)}], [.5, {"hip": -.80, "chest": -.52, "drop": .08, "fwd": .08, "side": .04, "tilt": -.06, "lean": .12, "L": Vector3(.06, 1.52, .52), "wide": 1., "fl": .28}], [.64, {"hip": -.95, "chest": -.70, "drop": .08, "fwd": .08, "side": .05, "tilt": -.10, "L": Vector3(.24, 1.50, .34), "wide": 1., "fl": .28}]],
	"upper": [[.30, {"hip": -.55, "chest": -.22, "drop": .24, "side": .05, "tilt": -.18, "lean": .28, "R": Vector3(.24, 1.02, .12), "under": 1.}], [.5, {"hip": .28, "chest": .36, "drop": .01, "fwd": .13, "lean": -.02, "heel": .7, "R": Vector3(.02, 1.56, .48), "under": 1., "fl": .30}], [.64, {"hip": .34, "chest": .42, "drop": .0, "fwd": .13, "lean": -.10, "heel": .7, "R": Vector3(-.02, 1.72, .40), "under": 1., "fl": .30}]],
	"body": [[.28, {"hip": -.55, "chest": -.25, "drop": .20, "lean": .22, "side": .04, "R": Vector3(.22, 1.16, .10)}], [.5, {"hip": .24, "chest": .44, "drop": .25, "fwd": .16, "lean": .34, "heel": .6, "R": Vector3(.0, 1.14, .78), "L": Vector3(-.12, 1.42, .24), "fl": .36}], [.62, {"hip": .26, "chest": .46, "drop": .25, "fwd": .16, "lean": .34, "heel": .6, "R": Vector3(-.02, 1.14, .70), "L": Vector3(-.12, 1.42, .24), "fl": .36}]],
	"heavy": [[.0, {"hip": -.80, "chest": -.55, "fwd": -.10, "drop": .14, "lean": -.02, "tilt": -.10, "R": Vector3(.38, 1.46, -.06)}], [.5, {"hip": .50, "chest": .62, "fwd": .26, "drop": .16, "lean": .32, "tilt": .12, "heel": .9, "R": Vector3(-.04, 1.48, .84), "wide": .6, "fl": .46}], [.68, {"hip": .62, "chest": .85, "fwd": .26, "drop": .18, "lean": .40, "tilt": .16, "heel": .9, "R": Vector3(-.24, 1.22, .62), "wide": .6, "fl": .46}]],
	"bar": [[.30, {"hip": -.75, "chest": -.52, "fwd": -.06, "drop": .06, "lean": -.10, "tilt": -.10, "R": Vector3(.34, 1.84, -.04)}], [.5, {"hip": .40, "chest": .48, "fwd": .20, "drop": .14, "lean": .30, "heel": .7, "R": Vector3(.0, 1.40, .76), "fl": .40}], [.66, {"hip": .55, "chest": .78, "fwd": .20, "drop": .18, "lean": .42, "tilt": .14, "heel": .7, "R": Vector3(-.30, .98, .56), "fl": .40}]],
	"over": [[.28, {"hip": -.75, "chest": -.45, "fwd": -.08, "drop": .10, "lean": -.06, "tilt": -.10, "R": Vector3(.36, 1.64, -.02)}], [.5, {"hip": .48, "chest": .62, "fwd": .26, "drop": .17, "lean": .38, "tilt": .10, "heel": .9, "R": Vector3(-.02, 1.52, .82), "L": Vector3(-.16, 1.40, .18), "wide": .5, "fl": .44}], [.66, {"hip": .60, "chest": .80, "fwd": .26, "drop": .20, "lean": .48, "tilt": .14, "heel": .9, "R": Vector3(-.18, 1.12, .58), "L": Vector3(-.18, 1.38, .14), "fl": .44}]],
	"elbow": [[.28, {"hip": -.60, "chest": -.42, "drop": .12, "fwd": .02, "R": Vector3(.32, 1.42, .08), "wide": 1.}], [.5, {"hip": .55, "chest": .68, "drop": .09, "fwd": .30, "lean": .14, "heel": .8, "R": Vector3(-.16, 1.50, .24), "wide": 1., "L": Vector3(-.18, 1.36, .22), "fl": .44}], [.64, {"hip": .68, "chest": .90, "drop": .09, "fwd": .30, "lean": .16, "heel": .8, "R": Vector3(-.28, 1.46, .18), "wide": 1., "L": Vector3(-.20, 1.32, .16), "fl": .44}]],
	"kick": [[.28, {"hip": .05, "chest": .0, "fwd": .05, "side": -.09, "drop": .05, "lean": .06, "kick": Vector3(.09, .50, .34), "kw": 1., "toe": .5}], [.5, {"hip": .42, "chest": -.15, "fwd": .15, "side": -.09, "drop": .02, "lean": -.26, "kick": Vector3(.0, .92, .92), "kw": 1., "toe": -.5, "L": Vector3(-.20, 1.34, .28), "R": Vector3(.27, 1.12, .02)}], [.66, {"hip": .30, "chest": -.05, "fwd": .16, "side": -.09, "drop": .05, "lean": -.10, "kick": Vector3(.05, .52, .42), "kw": 1., "toe": .3, "L": Vector3(-.18, 1.36, .30), "R": Vector3(.24, 1.20, .08)}]],
	"round": [[.26, {"hip": -.10, "chest": .10, "fwd": .05, "side": -.09, "drop": .08, "lean": .08, "kick": Vector3(.44, .52, .02), "kw": 1., "toe": .6, "L": Vector3(-.24, 1.38, .34)}], [.5, {"hip": 1.05, "chest": -.30, "fwd": .12, "side": -.10, "drop": .01, "lean": -.10, "tilt": .34, "kick": Vector3(-.02, 1.12, .84), "kw": 1., "toe": .9, "L": Vector3(-.12, 1.44, .22), "R": Vector3(.42, 1.02, -.18)}], [.64, {"hip": 1.30, "chest": -.20, "fwd": .12, "side": -.10, "drop": .04, "lean": -.04, "tilt": .26, "kick": Vector3(-.40, .92, .58), "kw": 1., "toe": .8, "L": Vector3(-.12, 1.42, .22), "R": Vector3(.44, 1.00, -.20)}]],
	"knee": [[.26, {"hip": -.25, "chest": .0, "fwd": .04, "side": -.06, "drop": .13, "lean": .20, "kick": Vector3(.12, .16, -.20), "kw": 1., "toe": .9, "L": Vector3(-.14, 1.50, .52), "R": Vector3(.14, 1.50, .52)}], [.5, {"hip": .40, "chest": -.10, "fwd": .30, "side": -.09, "drop": -.02, "lean": -.12, "kick": Vector3(.02, .62, .16), "kw": 1., "toe": .9, "L": Vector3(-.15, 1.14, .38), "R": Vector3(.15, 1.14, .38)}], [.64, {"hip": .38, "chest": -.08, "fwd": .28, "side": -.09, "drop": .02, "lean": -.05, "kick": Vector3(.06, .46, .10), "kw": 1., "toe": .8, "L": Vector3(-.16, 1.20, .34), "R": Vector3(.16, 1.20, .34)}]],
	"bar2": [[.30, {"hip": .30, "chest": .55, "fwd": -.02, "drop": .12, "lean": .06, "R": Vector3(-.32, 1.56, .14)}], [.5, {"hip": -.50, "chest": -.35, "fwd": .20, "drop": .10, "lean": .16, "R": Vector3(.05, 1.46, .76), "fl": .40}], [.66, {"hip": -.75, "chest": -.60, "fwd": .20, "drop": .12, "lean": .12, "R": Vector3(.50, 1.30, .44), "fl": .40}]],
	"shove": [[.28, {"hip": -.1, "chest": .0, "fwd": -.12, "drop": .17, "lean": .02, "L": Vector3(-.15, 1.30, .22), "R": Vector3(.15, 1.30, .22), "open": 1.}], [.5, {"hip": -.05, "chest": .0, "fwd": .24, "drop": .11, "lean": .32, "heel": .8, "L": Vector3(-.15, 1.40, .74), "R": Vector3(.15, 1.40, .74), "open": 1., "fl": .44, "fr": -.28}], [.66, {"hip": -.05, "chest": .0, "fwd": .24, "drop": .11, "lean": .34, "heel": .8, "L": Vector3(-.16, 1.38, .70), "R": Vector3(.16, 1.38, .70), "open": 1., "fl": .44, "fr": -.28}]],
}
const SLIP := 0.46
const HAND := {"jab": "L", "cross": "R", "hook": "L", "upper": "R", "body": "R", "heavy": "R", "bar": "R", "bar2": "R", "shove": "R", "over": "R", "elbow": "R", "kick": "R", "round": "R", "knee": "R"}
const LEGS := ["kick", "round", "knee"] # thrown with the back leg
const REST := {"kick": Vector3(.135, .0, -.2), "kw": 0.0, "toe": 0.0, "wide": 0.0, "under": 0.0, "open": 0.0}
const STYLES := [Vector3.ZERO, Vector3(.0, -.10, .05), Vector3(.05, .04, -.04), Vector3(.03, -.05, .10)] # where he likes to hold his hands: outward, up, ahead

var h: Human
var w := 0.0                 # how far this one is in a fighting stance
var legs := 0.0              # how far the legs belong to it too, and not to walking or running
var now := STANCE.duplicate()
var act := ""
var k := 0.0
var guard := false
var hurt := Vector3.ZERO     # bend of the body from blows: back and forth, twist, sideways
var hurt_v := Vector3.ZERO
var feet := {}
var clock := randf() * 10.0
var last_at := Vector3.INF
var from0 := {}              # the pose a blow set out from, so one flows into the next
var last_act := ""
var last_k := 0.0
var fold := 0.0              # doubled up over a blow to the belly
var loose := 0.0             # arms flung about by a hard one
var slip := 0.0              # seconds left of ducking a blow
var slip_side := 1.0
var style := Vector3.ZERO
var cheer := 0.0             # beside a ring: fists up


func _init(human: Human) -> void:
	h = human
	style = STYLES.pick_random()


## Back to standing, sitting or whatever comes next.
func rest() -> void:
	w = 0.0
	legs = 0.0
	act = ""
	hurt = Vector3.ZERO
	hurt_v = Vector3.ZERO
	fold = 0.0
	loose = 0.0
	slip = 0.0
	last_at = Vector3.INF
	feet.clear()
	h.pose.stand = 0.0
	h.pose.twist = 0.0
	h.pose.legs.clear()


## A blow: way is the direction it travels in the world, side which hand threw it (1 = theirs right), hard from 0 to 1.
func hit(way: Vector3, hard: float, kind := "cross") -> void:
	var l := h.global_transform.basis.inverse() * way
	var twist := {"jab": .5, "cross": -.8, "hook": 1.5, "heavy": -1.6, "bar": -1.4, "bar2": 1.5, "over": -1.2, "elbow": -2.0, "round": -2.2}.get(kind, 0.0) as float
	var pitch := {"body": 1.1, "upper": -1.5, "hook": -.35, "shove": -.8, "knee": 1.2, "kick": .5, "round": -.7, "elbow": -.8}.get(kind, -1.0) as float
	if Arms.TAKES.has(kind):
		twist = Arms.TAKES[kind][0]
		pitch = Arms.TAKES[kind][1]
	if kind in ["body", "knee", "kick", "sledge", "sledge2", "chain"] and hard > .3:
		fold = 1.0
	if hard > .5:
		loose = maxf(loose, hard)
	slip = 0.0
	hard *= 1.3
	hurt_v += Vector3(pitch * (4.0 + hard * 9.0) * clampf(l.z, .3, 1.0), twist * (2.0 + hard * 6.0), -l.x * (3.0 + hard * 6.0) + twist * hard * 2.0)


## Ducks under a blow, to one side.
func duck(side: float) -> void:
	slip = SLIP
	slip_side = side


## Sets the pose for this frame. fighting: in the stance or on the way out of it; first_person leaves the hands to the player's view.
func update(dt: float, fighting: bool, first_person := false) -> void:
	clock += dt
	var at := h.global_position
	var speed := 0.0
	var go := Vector3.ZERO
	if last_at != Vector3.INF and dt > 0.0:
		go = (at - last_at) / dt
		go.y = 0.0
		speed = go.length()
	last_at = at
	hurt_v += (-hurt * 120.0 - hurt_v * 12.0) * dt
	fold = move_toward(fold, 0.0, dt * 1.7)
	loose = move_toward(loose, 0.0, dt * 2.4)
	slip = maxf(0.0, slip - dt)
	hurt = (hurt + hurt_v * dt).clamp(Vector3(-.75, -.8, -.5), Vector3(.75, .8, .5))
	var shaken := hurt.length() > .02 or hurt_v.length() > .2
	w = move_toward(w, 1.0 if fighting else 0.0, dt * (7.0 if fighting else 3.0))
	legs = move_toward(legs, 1.0 if (fighting or (shaken and legs > 0.0)) and speed < 2.7 else 0.0, dt * 6.0)
	var p := h.pose
	if w <= 0.0 and not shaken and cheer <= 0.0:
		p.stand = 0.0
		p.twist = 0.0
		p.lean = Vector3.ZERO
		p.head_look = Vector2.ZERO
		p.legs.clear()
		feet.clear()
		return
	_pose(dt)
	var sway := sin(clock * 3.1) + sin(clock * 1.27) * .5
	var bob := absf(sin(clock * 3.1)) * 2.0 - 1.0 # up on the toes at every shift of weight
	var calm := (1.0 if act == "" else .25) * (.45 if guard else 1.0)
	var away := sin((1.0 - slip / SLIP) * PI) if slip > 0.0 else 0.0
	var bent := smoothstep(0.0, .7, fold)
	p.stand = maxf(w, legs)
	p.hips = Vector3(-(now.side + sway * .040 * calm + slip_side * .17 * away), -(now.drop + (bob * .020 + .012) * calm) - absf(hurt.x) * .06 - away * .13 - bent * .09, now.fwd + hurt.x * .22 + sin(clock * 1.7) * .035 * calm - away * .05 - bent * .06) * w
	p.hip_turn = now.hip * w * (1.0 if legs > .5 else .35) + hurt.y * .3
	p.twist = (now.chest + sway * .075 * calm - slip_side * .30 * away) * w + hurt.y * .8
	p.lean = Vector3((now.lean + away * .30 + bent * .55) * w + hurt.x, 0, (now.tilt + sway * .035 * calm + slip_side * .34 * away) * w + hurt.z)
	# the head stays on the other man while the shoulders turn under it, and goes with a blow
	p.head_look = Vector2(-(now.lean + away * .30) * .6 * w + hurt.x * .9, -(now.hip + now.chest) * .75 * w + hurt.y * .9)
	if not first_person:
		if cheer > 0.0 and w < .1:
			_cheering(dt)
		else:
			_arms()
	_feet(dt, go, first_person)


func _pose(dt: float) -> void:
	var goal := STANCE.duplicate()
	goal.merge(REST, true)
	goal.L += Vector3(-style.x, style.y, style.z)
	goal.R += Vector3(style.x, style.y, style.z)
	if act != "" and (act != last_act or k < last_k - .2):
		from0 = now.duplicate()
	last_act = act
	last_k = k
	if guard:
		goal.merge(GUARD, true)
	var held := Arms.form(h.holds) if Arms.HOLD.has(Arms.form(h.holds)) else ""
	if held != "": # both hands go where the weapon is
		goal.R = Arms.HOLD[held][1 if guard else 0][0]
		goal.S = Arms.HOLD[held][1 if guard else 0][1]
	else:
		now.erase("S")
	if act == "":
		var e := 1.0 - exp(-dt * 13.0)
		for x: String in goal:
			now[x] = lerp(now.get(x, goal[x]), goal[x], e)
		return
	var rows: Array = MOVES.get(act, Arms.MOVES.get(act, MOVES.jab))
	var from := from0
	var t0 := 0.0
	for r: Array in rows:
		var to := goal.duplicate()
		to.merge(r[1], true)
		if k <= r[0]:
			var u: float = (k - t0) / maxf(.001, r[0] - t0)
			u = u * u * (2.2 - 1.2 * u) if r[0] == .5 else smoothstep(0.0, 1.0, u) # winds up softly, strikes faster and faster
			_blend(from, to, u, dt)
			return
		from = to
		t0 = r[0]
	_blend(from, goal, smoothstep(0.0, 1.0, (k - t0) / (1.0 - t0)), dt)


## Hips first, then the chest, then the hand: each a moment behind the last.
func _blend(a: Dictionary, b: Dictionary, u: float, dt: float) -> void:
	for x: String in b:
		var lead := .22 if x in ["hip", "fwd", "drop", "heel", "fl", "fr", "kw"] else (.08 if x in ["chest", "lean", "tilt", "side"] else -.02)
		var goal: Variant = lerp(a.get(x, b[x]), b[x], clampf(u + lead * sin(u * PI), 0.0, 1.0))
		now[x] = lerp(now.get(x, goal), goal, 1.0 - exp(-dt * 60.0))


func _arms() -> void:
	var turn := Basis(Vector3.UP, hurt.y * .6)
	var held := Arms.form(h.holds) if Arms.HOLD.has(Arms.form(h.holds)) else ""
	for s: String in ["L", "R"]:
		if s == "R" and h.umbrella:
			continue
		if held != "" and s == "L" and Arms.LIST[h.holds].has("two"):
			continue
		var o := 1.0 if s == "R" else -1.0
		var v: Vector3 = now[s]
		var mine: bool = act != "" and not act in LEGS and (HAND.get(act, "R") == s or act == "shove")
		var at := turn * Vector3(v.x, v.y - now.drop * .8 + .06 + absf(hurt.x) * -.05, -v.z - now.fwd * (.0 if mine else .8) - hurt.x * .28)
		if held != "" and s == "R":
			var shaft: Vector3 = now.get("S", Vector3.UP)
			Arms.hold(h, held, at, Vector3(shaft.x, shaft.y, -shaft.z), at - Vector3(.2, 1.40, 0) + Vector3(0, -.15, -.2), w)
			continue
		if not mine:
			var roll := clock * 4.6 + o * 1.3 # the fists never hang still
			at += Vector3(sin(roll) * .022, cos(roll) * .026, sin(roll * .5) * .025) * (.4 if act != "" else 1.0)
			at += Vector3(o * .24, -.10 + hurt.x * .2, .14) * loose
			at = at.lerp(Vector3(o * .07, 1.06 - now.drop, -.24), smoothstep(0.0, .7, fold) * .85) # clutches his belly
		var dir := Vector3(-o * .2, .75, -.7)
		var palm := Vector3(-o, 0, 0)
		var pole := Vector3(o * .55, -1.0, .1)
		if mine:
			var out := clampf((v.z - .35) / .4, 0.0, 1.0)
			dir = dir.lerp(Vector3(-o * .05, .05, -1.0), out)
			palm = palm.lerp(Vector3(-o * .2, -1.0, 0), out) # the fist turns over as it goes out
			if now.wide > .01:
				pole = pole.lerp(Vector3(o * 1.0, .15, .1), now.wide)
				dir = dir.lerp(Vector3(-o * .9, .05, -.45), now.wide)
				palm = palm.lerp(Vector3(0, -1, 0), now.wide)
			if now.under > .01:
				dir = dir.lerp(Vector3(0, 1.0, -.35), now.under)
				palm = palm.lerp(Vector3(0, .1, 1.0), now.under)
			if now.open > .01:
				dir = dir.lerp(Vector3(-o * .1, 1.0, -.3), now.open)
				palm = palm.lerp(Vector3(0, 0, -1.0), now.open)
		if h.bar and h.bar.visible and s == "R": # the bar stands up out of the fist and comes down with the swing
			dir = Vector3(-.3, clampf(1.1 - maxf(0.0, v.z) * 1.5, -.3, 1.0), -.8)
			palm = Vector3(-1, 0, 0)
		h.arm(s, at, w, {"fist": 1.0 - now.open * .85, "dir": dir, "palm": palm, "pole": pole})


func _cheering(dt: float) -> void:
	cheer -= dt
	var up := clampf(cheer * 2.0, 0.0, 1.0)
	var pump := sin(clock * 9.0) * .5 + .5
	h.pose.stand = up
	h.pose.hips = Vector3(sin(clock * 4.5) * .03, -.05 + absf(sin(clock * 9.0)) * .05, 0) * up
	h.pose.lean = Vector3(.10 + pump * .08, sin(clock * 4.5) * .15, 0) * up
	if h.umbrella == null:
		h.arm("R", Vector3(.26, 1.62 + pump * .26, -.22 - pump * .12), up, {"fist": 1.0, "dir": Vector3(-.1, 1, -.2), "palm": Vector3(-.4, 0, -1), "pole": Vector3(.8, -.7, .1)})
	if int(clock * .4) % 2 == 0 or h.umbrella:
		h.arm("L", Vector3(-.26, 1.60 + (1.0 - pump) * .22, -.22), up, {"fist": 1.0, "dir": Vector3(.1, 1, -.2), "palm": Vector3(.4, 0, -1), "pole": Vector3(-.8, -.7, .1)})
	else:
		h.free_arm("L", dt * 3.0)


## Each foot stays where it was put. When the body has moved off it, or a blow wants it elsewhere, it steps there, one at a time.
func _feet(dt: float, go: Vector3, own := false) -> void:
	var p := h.pose
	if legs <= 0.0:
		p.legs.clear()
		feet.clear()
		return
	var t := h.global_transform
	for s: String in ["L", "R"]:
		var o := 1.0 if s == "R" else -1.0
		var reel := Vector3(-hurt.z * .25, 0, -hurt.x * .35) # out of balance, the feet go after the body
		var want := t * (Vector3(o * .135, 0, -(now.fl if s == "L" else now.fr)) + reel) + go.limit_length(2.5) * .10
		if not feet.has(s) or (feet[s].at as Vector3).distance_to(want) > 1.0:
			feet[s] = {"at": t * Vector3(o * .12, 0, 0), "from": want, "t": 1.0, "yaw": 0.0}
		var f: Dictionary = feet[s]
		var other: Dictionary = feet.get("L" if s == "R" else "R", {"t": 1.0})
		if f.t >= 1.0:
			var gap := Vector2(f.at.x - want.x, f.at.z - want.z).length()
			if gap > (.09 if act != "" and s == "L" else .15) and (other.t >= .75 or gap > .42):
				f.from = f.at
				f.t = 0.0
		var lift := 0.0
		if f.t < 1.0:
			f.t = minf(1.0, f.t + dt / (.13 if act != "" or speed_of(go) > 1.2 else .19))
			f.at = (f.from as Vector3).lerp(want, smoothstep(0.0, 1.0, f.t))
			lift = sin(f.t * PI) * clampf((f.from as Vector3).distance_to(want) * .28, .02, .08)
		f.at.y = t.origin.y
		var l := t.affine_inverse() * (f.at as Vector3)
		var up: float = now.get("kw", 0.0) if s == "R" else 0.0
		if up > .01: # the leg that kicks leaves the ground and comes down in front
			f.t = 1.0
			f.at = want
			f.from = want
			var foot := Vector3(-l.x, lift, -l.z).lerp(Vector3(-now.kick.x, now.kick.y, now.kick.z) + (Vector3(0, .26, .12) if own else Vector3.ZERO), up) # higher for the one who looks down on it
			p.legs[s] = {"at": foot, "w": legs, "turn": now.hip * .75 * lerpf(1.0, .9, up) - .12 * (1.0 - up), "heel": now.toe * up}
			continue
		p.legs[s] = {"at": Vector3(-l.x, lift, -l.z), "w": legs, "turn": (now.hip * .75 if s == "R" else now.hip * lerpf(.25, .7, now.get("kw", 0.0))) - o * .12, "heel": (now.heel * w if s == "R" else 0.0) + lift * 3.0}


static func speed_of(v: Vector3) -> float:
	return v.length()
