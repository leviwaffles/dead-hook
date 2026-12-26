extends Node
## Session state: which mode the game is in, how badly the police want the player, how hostile the block has become.
signal mode_changed(mode: int)
signal wanted_changed(level: int)
signal subtitle(who: String, text: String, seconds: float)
signal notice(text: String)
signal garage_opened
signal ring_opened
signal page_opened(page: Dictionary)
signal slept
signal paper_opened(paper: Dictionary)

enum Mode { BOOT, TITLE, PLAY, CUTSCENE, PAUSE, DEAD, BUSTED, ENDED }
const HEAT_STEPS := [0.45, 1.4, 2.4]
const MAX_HEAT := 3.2

var mode := Mode.BOOT
var night := 1               # which night of the story is being played, 0 for Free Roam
var world: Session = null
var wanted := 0
var heat := 0.0
var unseen := 0.0
var spotted := false          # police have laid eyes on the player since this pursuit began
var hostility := 0.0
var calm_time := 0.0
var chaos_time := 0.0
var stats := {}
var using_pad := false
var hit_stop := 0.0
var quiet := false            # a fight everybody came to see: nobody calls it in


## What is kept for the whole run goes before the engine does, or closing the game ends in a crash.
func _exit_tree() -> void:
	if is_instance_valid(Garage.rig):
		Garage.rig.free()
	Garage.rig = null
	CarParts.halves.clear()
	CarParts.cut.clear()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Controls.install()
	reset()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false


func reset() -> void:
	slow_hand = false
	heat = 0.0
	wanted = 0
	unseen = 0.0
	spotted = false
	hostility = 0.0
	quiet = false
	hostility = Save.known * 0.35 # the last nights are not forgotten
	fresh_page()
	wanted_changed.emit(0)


func set_mode(m: int) -> void:
	mode = m as Mode
	get_tree().paused = m == Mode.PAUSE and Net.me == null # the others play on
	if not Settings.user_args.has("test"):
		var free_mouse := m in [Mode.TITLE, Mode.PAUSE, Mode.DEAD, Mode.BUSTED, Mode.ENDED, Mode.BOOT]
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free_mouse else Input.MOUSE_MODE_CAPTURED
	mode_changed.emit(m)


func playing() -> bool:
	return mode in [Mode.PLAY, Mode.CUTSCENE] or (Net.me != null and mode in [Mode.PAUSE, Mode.DEAD, Mode.BUSTED])


func player() -> Player:
	return world.player if world else null


func player_pos() -> Vector3:
	return world.player.where() if world and world.player else Vector3.ZERO


## Shows a line and speaks it. Sal, and whoever is on the radio, come over the line unless they are there in person.
func say(who: String, text: String, seconds := 3.6, there := false) -> void:
	var long := Sfx.speak(who.to_upper(), text, who in ["SAL", "RADIO", "BUYER", "COSTA", "NEGOTIATOR"] and not there)
	subtitle.emit(who, text, maxf(seconds, long + 0.3) if text != "" else seconds)


## Somebody on the street says something.
func shout(n: Npc, text: String, seconds: float, who := "") -> void:
	var by := "DANNY" if who == "" and Sidekick.is_him(n) else who # his name isn't written over it, but it is his voice
	var long := Sfx.speak_at(by if by != "" and Sfx.line_stream(by, text) != null else ("f" if n.voice >= 4 else "m"), text, n)
	subtitle.emit(who, text, maxf(seconds, long + 0.2))
	if Bosses.me:
		Bosses.me.loud(n, text, seconds, who)


## How long a line takes to say.
func line_time(who: String, text: String, least: float) -> float:
	var s := Sfx.line_stream(who.to_upper(), text)
	return maxf(least, s.get_length() + 0.3) if s else least


func add_heat(amount: float) -> void:
	if Law.me and Law.me.blamed("heat", [amount]):
		return
	heat = clampf(heat + amount, 0.0, MAX_HEAT)
	unseen = 0.0
	_refresh_wanted()


func set_wanted(level: int) -> void:
	heat = 0.0 if level <= 0 else maxf(heat, HEAT_STEPS[level - 1] + 0.35)
	unseen = 0.0
	_refresh_wanted()


func _refresh_wanted() -> void:
	var level := 0
	for step: float in HEAT_STEPS:
		if heat >= step:
			level += 1
	if level == wanted:
		return
	if level > wanted and world and player() and player().car == world.traffic.tow:
		Save.known = minf(1.0, Save.known + 0.10)
	wanted = level
	stats.peak = maxi(stats.peak, level)
	wanted_changed.emit(level)


## Something illegal happened. Officers who see it react at once; otherwise a bystander has to report it.
func crime(amount: float, pos: Vector3) -> void:
	if world == null or quiet or Derby.riding(player()):
		return
	if Law.me and Law.me.blamed("crime", [amount, pos]):
		return
	if Badge.covers(amount, pos):
		return
	stats.crimes += 1
	var truck := world.traffic.tow
	if is_instance_valid(truck) and (player().car == truck or truck.global_position.distance_to(pos) < 14.0): # people remember the truck
		Save.known = minf(1.0, Save.known + amount * 0.07)
	hostility = minf(1.0, hostility + amount * 0.07)
	if world.police.witnesses(pos):
		add_heat(amount)
	else:
		world.crowd.witness(pos, amount)


func car_rammed(v: Vehicle, force: float) -> void:
	if v.has_meta("derby"):
		return
	if v.ai is TrafficDriver:
		v.ai.hit_by_player(force)
	if v.is_police:
		if force > 4.5: # bumps happen in a pursuit; a real ram counts
			add_heat(0.16)
	elif force > 3.0:
		crime(0.35, v.global_position)


var slow_mo := 0.0
var slow_hand := false         # time crawls while a weapon is being chosen


func slow_down(seconds: float) -> void:
	if DisplayServer.get_name() != "headless":
		slow_mo = maxf(slow_mo, seconds)


func freeze_frame(seconds: float) -> void:
	if DisplayServer.get_name() == "headless": # logic tests have no real frame rate to time it by
		return
	hit_stop = maxf(hit_stop, seconds)


func _process(_dt: float) -> void:
	var real := 1.0 / maxf(1.0, Engine.get_frames_per_second())
	hit_stop = maxf(0.0, hit_stop - real)
	slow_mo = maxf(0.0, slow_mo - real)
	var ease_out := lerpf(1.0, 0.32, smoothstep(0.0, 0.2, slow_mo)) # a knock-out, slowed for a moment
	if Net.me: # nobody slows the others down
		Engine.time_scale = 1.0
		return
	Engine.time_scale = (0.12 if hit_stop > 0.0 else 0.22 if slow_hand else ease_out) if playing() else 1.0


func _physics_process(dt: float) -> void:
	if mode != Mode.PLAY or world == null:
		return
	stats.time += dt
	hostility = minf(1.0, hostility + dt / 1500.0)
	if wanted > 0:
		chaos_time += dt
	else:
		calm_time += dt
		Save.known = maxf(0.0, Save.known - dt / 2700.0)
	if heat <= 0.0:
		return
	unseen = 0.0 if world.police.sees_player else unseen + dt
	if wanted == 0:
		spotted = false
	elif world.police.sees_player:
		spotted = true
	var cover := world.police.cover()
	if wanted == 0 or unseen > (5.0 if spotted else 40.0) / (cover * cover): # nobody gives up before they have found you, unless you hide well
		heat = maxf(0.0, heat - dt * (0.02 if wanted == 0 else 0.135 * cover))
		if wanted > 0 and heat < HEAT_STEPS[0]:
			heat = 0.0
		_refresh_wanted()


## Nothing has happened yet, as far as the paper knows.
func fresh_page() -> void:
	stats = {"time": 0.0, "cars": 0, "knockouts": 0, "crimes": 0, "peak": 0}
