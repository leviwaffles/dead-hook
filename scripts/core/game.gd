extends Node
## Session state: which mode the game is in, how badly the police want the player, how hostile the block has become.
signal mode_changed(mode: int)
signal wanted_changed(level: int)
signal subtitle(who: String, text: String, seconds: float)
signal notice(text: String)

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
	heat = 0.0
	wanted = 0
	unseen = 0.0
	spotted = false
	hostility = 0.0
	quiet = false
	stats = {"time": 0.0, "cars": 0, "knockouts": 0, "crimes": 0, "peak": 0}
	wanted_changed.emit(0)


func set_mode(m: int) -> void:
	mode = m as Mode
	get_tree().paused = m == Mode.PAUSE
	if not Settings.user_args.has("test"):
		var free_mouse := m in [Mode.TITLE, Mode.PAUSE, Mode.DEAD, Mode.BUSTED, Mode.ENDED, Mode.BOOT]
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if free_mouse else Input.MOUSE_MODE_CAPTURED
	mode_changed.emit(m)


func playing() -> bool:
	return mode in [Mode.PLAY, Mode.CUTSCENE]


func player() -> Player:
	return world.player if world else null


func player_pos() -> Vector3:
	return world.player.where() if world and world.player else Vector3.ZERO


func say(who: String, text: String, seconds := 3.6) -> void:
	subtitle.emit(who, text, seconds)


func add_heat(amount: float) -> void:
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
	wanted = level
	stats.peak = maxi(stats.peak, level)
	wanted_changed.emit(level)


## Something illegal happened. Officers who see it react at once; otherwise a bystander has to report it.
func crime(amount: float, pos: Vector3) -> void:
	if world == null or quiet:
		return
	stats.crimes += 1
	hostility = minf(1.0, hostility + amount * 0.07)
	if world.police.witnesses(pos):
		add_heat(amount)
	else:
		world.crowd.witness(pos, amount)


func car_rammed(v: Vehicle, force: float) -> void:
	if v.ai is TrafficDriver:
		v.ai.hit_by_player(force)
	if v.is_police:
		if force > 4.5: # bumps happen in a pursuit; a real ram counts
			add_heat(0.16)
	elif force > 3.0:
		crime(0.35, v.global_position)


func freeze_frame(seconds: float) -> void:
	if DisplayServer.get_name() == "headless": # logic tests have no real frame rate to time it by
		return
	hit_stop = maxf(hit_stop, seconds)


func _process(_dt: float) -> void:
	var real := 1.0 / maxf(1.0, Engine.get_frames_per_second())
	hit_stop = maxf(0.0, hit_stop - real)
	Engine.time_scale = 0.12 if hit_stop > 0.0 and playing() else 1.0


func _physics_process(dt: float) -> void:
	if mode != Mode.PLAY or world == null:
		return
	stats.time += dt
	hostility = minf(1.0, hostility + dt / 1500.0)
	if wanted > 0:
		chaos_time += dt
	else:
		calm_time += dt
	if heat <= 0.0:
		return
	unseen = 0.0 if world.police.sees_player else unseen + dt
	if wanted == 0:
		spotted = false
	elif world.police.sees_player:
		spotted = true
	if wanted == 0 or unseen > (5.0 if spotted else 40.0): # nobody gives up before they have found you
		heat = maxf(0.0, heat - dt * (0.02 if wanted == 0 else 0.135))
		if wanted > 0 and heat < HEAT_STEPS[0]:
			heat = 0.0
		_refresh_wanted()
