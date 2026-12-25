class_name Swing extends Node2D
## The tow hook from the logo, swinging on its cable while the game loads.
## Most of the loading is one long stretch of work in which no frame is drawn. So whatever builds something calls beat()
## as it goes along, and that draws a frame when the last one is long enough ago.
const LONG := 330.0     # cable, from the top edge of the screen
const EVERY := 33       # ms between two frames while the work goes on
const LATE := 200       # ms of loading before it shows, so a quick restart doesn't flash it

static var me: Swing
var hook: Sprite2D
var on := false
var t := 0.0
var a := 0.0
var since := 0
var last := 0
var worst := 0          # longest time without a frame, for the tests
var frames := 0
var pump := false       # before there is a session, the window may be moved and closed meanwhile
var pumped := 0


func _init() -> void:
	me = self
	z_index = 20
	hook = Sprite2D.new()
	hook.texture = load("res://assets/tex/hook.png")
	hook.centered = false
	hook.scale = Vector2.ONE * 0.75
	hook.offset = Vector2(-256, -18)
	hook.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hook.position = Vector2(0, LONG)
	add_child(hook)
	modulate.a = 0.0
	visible = false


func _draw() -> void:
	draw_line(Vector2(0, -40), Vector2(0, LONG + 4.0), Color("#c9ccd0"), 5.0, true)


func start(at_once := false) -> void:
	on = true
	pump = at_once
	visible = true
	t = 0.0
	worst = 0
	frames = 0
	last = Time.get_ticks_msec()
	since = last - (LATE if at_once else 0)
	_turn(0.0)


## It fades while the picture behind it comes up.
func stop() -> void:
	on = false


## Called from everything that takes a while.
static func beat() -> void:
	if me and me.on and Time.get_ticks_msec() - me.last >= EVERY:
		me._step()
		if DisplayServer.get_name() != "headless":
			RenderingServer.force_draw(true, 0.0)
			if me.pump and me.last - me.pumped > 400: # or Windows calls the game "not responding"
				me.pumped = me.last
				DisplayServer.process_events()


func _process(_dt: float) -> void:
	if visible:
		_step()


func _step() -> void:
	var now := Time.get_ticks_msec()
	var gap := now - last
	last = now
	if on:
		worst = maxi(worst, gap)
		frames += 1
	_turn(minf(gap / 1000.0, 0.1)) # after a hitch it goes on from where it was


func _turn(dt: float) -> void:
	t += dt
	a = move_toward(a, 1.0 if on and Time.get_ticks_msec() - since >= LATE else 0.0, dt * 4.0)
	modulate.a = a
	if not on and a <= 0.0:
		visible = false
	position = Vector2(get_viewport_rect().size.x * 0.5, 0.0) if is_inside_tree() else position
	rotation = 0.17 * cos(t * 2.5)
	hook.rotation = 0.13 * cos(t * 2.5 - 0.7) # hangs a little behind the cable
