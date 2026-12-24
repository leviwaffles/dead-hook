class_name Cameras extends Node
## Nine cameras in and round the garage, five of them outside, and the televisions in the office that show them. One picture is taken at a time, in turn, and only
## while somebody stands in front of them. Watched through the key, they fill the screen instead of the room.
const STAND := Vector2(4.2, 6.2)
const VIEWS := [ # name, from, to
	["STREET", Vector3(4.9, 5.4, -30.6), Vector3(24.0, 0.0, -37.5)],
	["YARD", Vector3(27.6, 5.4, -5.2), Vector3(14.0, 0.0, -21.0)],
	["YARD DOOR", Vector3(28.4, 3.5, -8.6), Vector3(24.3, 1.0, -4.2)],
	["ALLEY", Vector3(2.6, 5.2, 15.0), Vector3(-0.5, 0.0, 0.0)],
	["ROOF", Vector3(16.0, 11.2, 20.5), Vector3(31.0, 8.0, 2.0)],
	["GARAGE", Vector3(5.4, 3.55, 20.5), Vector3(24.0, 0.3, 0.0)],
	["BACK HALL", Vector3(54.4, 3.5, -2.8), Vector3(42.0, 0.6, 11.0)],
	["UPSTAIRS", Vector3(28.5, 7.5, -3.3), Vector3(35.0, 4.9, 4.5)],
	["ROOMS", Vector3(15.6, 7.35, 14.2), Vector3(31.0, 4.8, 15.1)],
]
const SIZE := [Vector2i(256, 176), Vector2i(352, 242), Vector2i(448, 308)]
static var me: Cameras
static var watching := false
var ports: Array[SubViewport] = []
var eyes: Array[Camera3D] = []
var panes: Array[ShaderMaterial] = []      # on the televisions
var turn := 0
var tick := 0
var one := -1                              # the one that fills the screen, -1 for all of them
var since := 0.0
var hp := 0.0


func _init() -> void:
	me = self
	watching = false
	var env := Environment.new()
	for i in VIEWS.size():
		var vp := SubViewport.new()
		vp.own_world_3d = false
		vp.positional_shadow_atlas_size = 0
		vp.mesh_lod_threshold = 5.0
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.size = SIZE[1]
		add_child(vp)
		var c := Camera3D.new()
		c.fov = 68.0
		c.near = 0.15
		c.far = 90.0
		vp.add_child(c)
		c.position = VIEWS[i][1]
		c.look_at_from_position(VIEWS[i][1], VIEWS[i][2])
		c.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		ports.append(vp)
		eyes.append(c)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/monitor.gdshader")
		m.set_shader_parameter("view", vp.get_texture())
		m.set_shader_parameter("seed", float(i))
		panes.append(m)


func _exit_tree() -> void:
	if me == self:
		me = null
		watching = false
		get_viewport().disable_3d = false


## What a camera shows is darker than it is: its own exposure, and none of the costly effects.
func _air() -> void:
	var from: Environment = Settings.env
	if from == null:
		return
	var e: Environment = eyes[0].environment
	if e == null:
		e = from.duplicate()
		e.ssr_enabled = false
		e.ssao_enabled = false
		e.ssil_enabled = false
		e.glow_enabled = false
		e.volumetric_fog_enabled = false
		e.adjustment_enabled = false
		e.fog_enabled = false
		e.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
		var bright: Environment = e.duplicate()    # upstairs the lamps are on
		for i in eyes.size():
			eyes[i].environment = bright if i > 6 else e
	e.tonemap_exposure = 3.2
	e.ambient_light_energy = from.ambient_light_energy * 1.6
	eyes[8].environment.tonemap_exposure = 1.25
	eyes[8].environment.ambient_light_energy = from.ambient_light_energy


## In the office, close enough to make anything out, and turned towards them.
func _looked_at() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or not Hideout.owned():
		return false
	var at := Warehouse.at(4.2, 5.3, Warehouse.HIGH + 2.1)
	var to := at - cam.global_position
	return Warehouse.upstairs(cam.global_position) and to.length() < 7.5 and to.normalized().dot(-cam.global_basis.z) > 0.25


func _process(dt: float) -> void:
	for vp in ports:
		if vp.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var alarm := _alarm()
	for i in panes.size():
		panes[i].set_shader_parameter("alarm", 1.0 if i == alarm else 0.0)
	if watching:
		_watch(dt)
	elif not _looked_at():
		return
	tick += 1
	if not watching and tick % 3 != 0:
		return
	_air()
	turn = (turn + 1) % ports.size() if one < 0 or not watching else one
	var size: Vector2i = SIZE[Settings.quality]
	if watching:
		size = Vector2i(1056, 726) if one >= 0 else size * 3 / 2
	if ports[turn].size != size:
		ports[turn].size = size
	ports[turn].render_target_update_mode = SubViewport.UPDATE_ONCE


## Which camera has something on it that one would want to know about: -1 for none.
func _alarm() -> int:
	var g := Hideout.me.guests if Hideout.me else null
	if g == null:
		return -1
	if g.visitor != null:
		return 2
	if g.raid <= 0.0:
		return -1
	var best := 2
	for n: Variant in g.squad:
		if is_instance_valid(n):
			best = maxi(best, seen_by(n.global_position))
	return best


## The camera that covers a place.
static func seen_by(p: Vector3) -> int:
	if p.z < -4.0 and p.y < 3.0:
		return 2 if p.distance_to(Vector3(24.3, 0.0, -5.0)) < 6.0 else 1
	if p.y > Warehouse.HIGH - 0.9:
		return 8 if p.z > 13.0 else 7
	return 6 if p.x > 39.6 else 5


func watch() -> void:
	watching = true
	one = -1
	since = 0.0
	var p := Game.world.player
	hp = p.hp
	p.locked_input = true
	Sfx.ui("ui", -10.0, 0.8)
	Hints.tell("cameras", true)


func leave() -> void:
	watching = false
	Game.world.player.locked_input = false
	get_viewport().disable_3d = false
	Sfx.ui("ui", -14.0, 0.7)


func _watch(dt: float) -> void:
	since += dt
	var p := Game.world.player
	if Game.mode == Game.Mode.PAUSE:
		return
	if Game.mode != Game.Mode.PLAY or p.state != Player.State.FOOT or p.hp < hp - 0.5 or p.arrest > 0.05: # somebody is in the room
		leave()
		return
	hp = p.hp
	get_viewport().disable_3d = since > 0.15


func _physics_process(_dt: float) -> void:
	if not watching or since < 0.25 or Game.mode != Game.Mode.PLAY:
		return
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("shove"):
		leave()
	elif Input.is_action_just_pressed("right") or Input.is_action_just_pressed("left"):
		one = posmod(one + 1 + (1 if Input.is_action_just_pressed("right") else -1), VIEWS.size() + 1) - 1
		Sfx.ui("ui", -14.0, 1.0)


## The same pictures over the whole screen.
class Wall extends Control:
	var shots: Array[ColorRect] = []

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var back := ColorRect.new()
		back.color = Color(0.008, 0.009, 0.011)
		back.show_behind_parent = true
		back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(back)
		for i in Cameras.VIEWS.size():
			var r := ColorRect.new()
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.show_behind_parent = true
			r.material = ShaderMaterial.new()
			r.material.shader = load("res://shaders/monitor_flat.gdshader")
			r.material.set_shader_parameter("seed", float(i))
			add_child(r)
			shots.append(r)

	func _process(_dt: float) -> void:
		visible = Cameras.watching and Cameras.me != null
		if not visible:
			return
		var gap := 10.0
		var top := 58.0
		var w := (size.x - gap * 4.0) / 3.0
		var h := (size.y - top * 2.0 - gap * 2.0) / 3.0
		for i in shots.size():
			var r := shots[i]
			r.material.set_shader_parameter("view", Cameras.me.ports[i].get_texture())
			r.visible = Cameras.me.one < 0 or Cameras.me.one == i
			if Cameras.me.one == i:
				r.size = Vector2((size.y - top * 2.0) * 1.4545, size.y - top * 2.0)
				r.position = (size - r.size) * 0.5
			else:
				r.position = Vector2(gap + (i % 3) * (w + gap), top + (i / 3) * (h + gap))
				r.size = Vector2(w, h)
		queue_redraw()

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO)
		var f := Style.font("BarlowCondBold")
		var alarm := Cameras.me._alarm()
		var beat := fmod(Time.get_ticks_msec() * 0.002, 1.0) < 0.6
		for i in shots.size():
			var r := shots[i]
			if not r.visible:
				continue
			var hot := i == alarm
			var name_: String = Cameras.VIEWS[i][0]
			if hot:
				name_ += "   POLICE" if Hideout.me.guests.raid > 0.0 else "   SOMEBODY AT THE DOOR"
			draw_string_outline(f, r.position + Vector2(18, 36), "%d  %s" % [i + 1, name_], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 6, Color(0, 0, 0, 0.8))
			draw_string(f, r.position + Vector2(18, 36), "%d  %s" % [i + 1, name_], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Style.BLOOD.lightened(0.3) if hot else Style.PALE)
			if hot and beat:
				draw_rect(Rect2(r.position, r.size), Style.BLOOD.lightened(0.2), false, 4.0)
		var words := "%s, %s: one camera at a time    %s: stop watching" % [Controls.label("left"), Controls.label("right"), Controls.label("interact")]
		draw_string(Style.font("BarlowCond"), Vector2(0, size.y - 28.0), words, HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, Style.PALE)
