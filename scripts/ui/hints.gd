class_name Hints extends Control
## The first few times something new can be done: the key, and what it does, for a few seconds at the right of the screen.
## Each is shown twice at most, a while apart, and never two at once. Counted in the save.
const TIMES := 2
const LONG := 5.5
const SMALL := 18
const FAINT := 0.5
## what: [[action, words], …]. An empty action is a line without a key.
const LIST := {
	"map": [["map", "Open the map"], ["", "Pick a place on the right and follow the arrows"]],
	"wheel": [["weapon", "Tap: weapon out or away"], ["weapon", "Hold: choose another one"]],
	"fight": [["punch", "Hit. Hold it for a heavy blow"], ["block", "Block, just before it lands"], ["shove", "Shove them back"]],
	"gun": [["block", "Aim"], ["punch", "Fire"], ["reload", "Load it again"]],
	"grab": [["interact", "Hold it behind somebody to grab them"], ["", "Let go while tying and they're your hostage"]],
	"hostage": [["", "The police won't shoot while you hold them"], ["interact", "Hold it to tie them up"], ["shove", "Let them go"]],
	"carry": [["interact", "Put them down, or into a trunk"], ["punch", "Throw them"]],
	"truck": [["shove", "Back up to a car and hook it"], ["shove", "Press it again to drop the car"]],
	"drive": [["handbrake", "Hard brake. Steer with it to drift"], ["camera", "Another camera"], ["interact", "Get out"]],
	"wanted": [["lights", "Lights off, off the street, and sit still"], ["", "They stop looking when they can't see you"]],
	"wagon": [["interact", "Pull the wagon, or let go of it"], ["", "To go back, walk past it. It has a grip at both ends"]],
	"shop": [["interact", "Stand at the counter to buy"], ["weapon", "Or show them a weapon, and rob the place"]],
	"rob": [["weapon", "Keep a weapon out. They do as they're told"], ["interact", "Hold it at the register"], ["interact", "Hold it behind somebody: a hostage"]],
	"standoff": [["", "The police wait outside while you have a hostage"], ["ask1", "Ask for a clear road"], ["ask2", "Ask for time"], ["shove", "Let them walk out"]],
	"guests": [["shove", "In front of them: give them back"], ["", "The board by the stairs lists everybody"]],
	"uniform": [["", "Wear it with a police car, and people believe you"], ["", "Real officers up close start to wonder"]],
	"pull": [["", "Stop behind them and walk up to the window"], ["", "The numbers pick what you say"], ["lights", "Lights, blue lights, off"]],
	"roof": [["sprint", "Run and jump: an alley is no problem. A street is"], ["", "Low walls go by themselves. Ladders are where a roof is higher"]],
	"crane": [["gas", "Out over the water"], ["left", "Along the quay"], ["handbrake", "Down"], ["sprint", "Up"]],
	"water": [["", "He swims to the nearest ladder by himself"], ["interact", "Climb out"]],
	"docks": [["", "The pier office rents containers. Ask what the ship wants"], ["", "Drive cars in, close the doors, wait until she sails"]],
	"badge": [["", "The numbers pick an answer"], ["", "The scanner or their own radio has the right one"]],
	"cameras": [["left", "The camera before"], ["right", "The next one"], ["interact", "Stop watching"]],
}
static var me: Hints
var id := ""
var left := 0.0
var gap := 6.0                             # until the next one may come
var tick := 0.0
var idle := 0.0


func _ready() -> void:
	me = self
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func count() -> Dictionary:
	if not Save.house.has("hints"):
		Save.house["hints"] = {}
	return Save.house.hints


## Shows it unless it has been shown often enough, or something else is being said.
static func tell(what: String, now := false) -> bool:
	if me == null or not Settings.hints or not LIST.has(what) or int(count().get(what, 0)) >= TIMES or me.id == what:
		return false
	if not now and (me.id != "" or me.gap > 0.0):
		return false
	me.id = what
	me.left = LONG
	me.gap = 30.0
	count()[what] = int(count().get(what, 0)) + 1
	return true


## Found out without being told.
static func done(what: String) -> void:
	if int(count().get(what, 0)) < TIMES:
		count()[what] = TIMES


func _process(dt: float) -> void:
	var p := Game.player()
	if p == null or Game.mode != Game.Mode.PLAY or (p.arms and p.arms.wheel) or Cameras.watching or Lookout.watching or Antenna.watching:
		visible = false
		return
	visible = true
	gap = maxf(0.0, gap - dt)
	if id != "":
		left -= dt
		if left <= 0.0:
			id = ""
		queue_redraw()
	tick -= dt
	if tick <= 0.0:
		tick = 0.4
		_watch(p)


## What is going on, and which of them that calls for.
func _watch(p: Player) -> void:
	idle += 0.4
	if id != "" or gap > 0.0:
		return
	var said := false
	if Game.wanted > 0 and not is_instance_valid(Standoff.me):
		said = tell("wanted")
	if said:
		return
	if p.car:
		if p.car == Game.world.traffic.tow:
			tell("truck")
		elif absf(p.car.speed) > 6.0:
			tell("drive")
		return
	if p.state != Player.State.FOOT:
		return
	if p.grab.stage == "keep":
		tell("hostage")
	elif p.haul.who:
		tell("carry")
	elif Wagon.mine and is_instance_valid(Wagon.mine) and Wagon.mine.held:
		tell("wagon")
	elif Docks.me and Docks.me.active and Docks.me.open() and Waterfront.in_yard(p.global_position):
		tell("docks")
	elif Arms.gun(p.weapon):
		tell("gun")
	elif p.combat > 1.0:
		tell("fight")
	elif p.prompt.begins_with("Hold to grab"):
		tell("grab")
	elif Game.world.mission.roaming() and Warehouse.upstairs(p.global_position) and not Guests.list().is_empty():
		tell("guests")
	elif Game.world.city.rooms.inside(p.global_position) != "" and Game.world.mission.roaming():
		tell("shop")
	elif idle > 25.0 and Game.world.mission.roaming() and int(count().get("map", 0)) <= int(count().get("wheel", 0)):
		if tell("map"):
			idle = 0.0
	elif idle > 40.0 and not Arms.own().carry.is_empty() and tell("wheel"):
		idle = 0.0


## Small and faint, no boxes: there for whoever looks, and easy to look past.
func _draw() -> void:
	if id == "":
		return
	var a := smoothstep(0.0, 1.0, minf(left, LONG - left)) * FAINT
	var f := Style.font("BarlowCond")
	var b := Style.font("BarlowCondBold")
	var y := 162.0 + 24.0 * Helper.status().size() + (8.0 if not Helper.status().is_empty() else 0.0) # below the police badges
	for r: Array in LIST[id]:
		var x := size.x - 48.0 - f.get_string_size(r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL).x
		faint(self, f, Vector2(x, y), r[1], a)
		var t := key(r[0])
		if t != "":
			faint(self, b, Vector2(x - 9.0 - b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL).x, y), t, minf(1.0, a * 1.35))
		y += 24.0


static func faint(on: Control, f: Font, at: Vector2, t: String, a: float) -> void:
	on.draw_string_outline(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL, 3, Color(0, 0, 0, 0.45 * a))
	on.draw_string(f, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL, Color(Style.PALE, a))


static func key(action: String) -> String:
	return Controls.label(action) if Controls.LABELS.has(action) else action
