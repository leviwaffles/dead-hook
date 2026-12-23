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
	"shove": [[.28, {"hip": -.1, "chest": .0, "fwd": -.12, "drop": .17, "lean": .02, "L": Vector3(-.15, 1.30, .22), "R": Vector3(.15, 1.30, .22), "open": 1.}], [.5, {"hip": -.05, "chest": .0, "fwd": .24, "drop": .11, "lean": .32, "heel": .8, "L": Vector3(-.15, 1.40, .74), "R": Vector3(.15, 1.40, .74), "open": 1., "fl": .44, "fr": -.28}], [.66, {"hip": -.05, "chest": .0, "fwd": .24, "drop": .11, "lean": .34, "heel": .8, "L": Vector3(-.16, 1.38, .70), "R": Vector3(.16, 1.38, .70), "open": 1., "fl": .44, "fr": -.28}]],
}
const HAND := {"jab": "L", "cross": "R", "hook": "L", "upper": "R", "body": "R", "heavy": "R", "bar": "R", "shove": "R"}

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
var cheer := 0.0             # beside a ring: fists up


func _init(human: Human) -> void:
	h = human


## Back to standing, sitting or whatever comes next.
func rest() -> void:
	w = 0.0
	legs = 0.0
	act = ""
	hurt = Vector3.ZERO
	hurt_v = Vector3.ZERO
	last_at = Vector3.INF
	feet.clear()
	h.pose.stand = 0.0
	h.pose.twist = 0.0
	h.pose.legs.clear()


## A blow: way is the direction it travels in the world, side which hand threw it (1 = theirs right), hard from 0 to 1.
func hit(way: Vector3, hard: float, kind := "cross") -> void:
	var l := h.global_transform.basis.inverse() * way
	var twist := {"jab": .5, "cross": -.8, "hook": 1.5, "heavy": -1.6, "bar": -1.4}.get(kind, 0.0) as float
	var pitch := {"body": 1.1, "upper": -1.5, "hook": -.35, "shove": -.8}.get(kind, -1.0) as float
	hurt_v += Vector3(pitch * (4.0 + hard * 9.0) * clampf(l.z, .3, 1.0), twist * (2.0 + hard * 6.0), -l.x * (3.0 + hard * 6.0) + twist * hard * 2.0)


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
	hurt_v += (-hurt * 150.0 - hurt_v * 15.0) * dt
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
	var sway := sin(clock * 3.1)
	var bob := sin(clock * 6.2)
	var calm := 1.0 if act == "" else .3
	p.stand = maxf(w, legs)
	p.hips = Vector3(-(now.side + sway * .022 * calm), -(now.drop + (bob * .011 + .005) * calm) - absf(hurt.x) * .06, now.fwd + hurt.x * .22 + sin(clock * 1.7) * .012 * calm) * w
	p.hip_turn = now.hip * w * (1.0 if legs > .5 else .35) + hurt.y * .3
	p.twist = (now.chest + sway * .035 * calm) * w + hurt.y * .8
	p.lean = Vector3(now.lean * w + hurt.x, 0, (now.tilt + sway * .02 * calm) * w + hurt.z)
	# the head stays on the other man while the shoulders turn under it, and goes with a blow
	p.head_look = Vector2(-now.lean * .6 * w + hurt.x * .9, -(now.hip + now.chest) * .75 * w + hurt.y * .9)
	if not first_person:
		if cheer > 0.0 and w < .1:
			_cheering(dt)
		else:
			_arms()
	_feet(dt, go)


func _pose(dt: float) -> void:
	var goal := STANCE.duplicate()
	for x: String in ["wide", "under", "open"]:
		goal[x] = 0.0
	if guard:
		goal.merge(GUARD, true)
	if act == "":
		var e := 1.0 - exp(-dt * 13.0)
		for x: String in goal:
			now[x] = lerp(now.get(x, 0.0), goal[x], e)
		return
	var rows: Array = MOVES[act]
	var from := goal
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
		var lead := .22 if x in ["hip", "fwd", "drop", "heel", "fl", "fr"] else (.08 if x in ["chest", "lean", "tilt", "side"] else -.02)
		var goal: Variant = lerp(a.get(x, 0.0), b[x], clampf(u + lead * sin(u * PI), 0.0, 1.0))
		now[x] = lerp(now.get(x, goal), goal, 1.0 - exp(-dt * 60.0))


func _arms() -> void:
	var turn := Basis(Vector3.UP, hurt.y * .6)
	for s: String in ["L", "R"]:
		if s == "R" and h.umbrella:
			continue
		var o := 1.0 if s == "R" else -1.0
		var v: Vector3 = now[s]
		var mine: bool = act != "" and (HAND[act] == s or act == "shove")
		var at := turn * Vector3(v.x, v.y - now.drop * .8 + .06 + absf(hurt.x) * -.05, -v.z - now.fwd * (.0 if mine else .8) - hurt.x * .28)
		if not mine:
			at += Vector3(sin(clock * 3.1 + o) * .012, sin(clock * 5.3 + o * 1.4) * .012, 0)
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
func _feet(dt: float, go: Vector3) -> void:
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
		p.legs[s] = {"at": Vector3(-l.x, lift, -l.z), "w": legs, "turn": (now.hip * .75 if s == "R" else now.hip * .25) - o * .12, "heel": (now.heel * w if s == "R" else 0.0) + lift * 3.0}


static func speed_of(v: Vector3) -> float:
	return v.length()
