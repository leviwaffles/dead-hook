extends Node3D
## Boots the city once, then runs title, play sessions and scripted test captures on top of it.
var city: City
var weather: Weather
var lens: ColorRect
var hud: Hud
var menus: Menus
var map: CityMap
var session: Session
var title_cam: Camera3D
var title_t := 0.0
var fade := 1.0
var fade_to := 0.0
var loading: Label
var swing: Swing
var lobby: Lobby


func _ready() -> void:
	Game.set_mode(Game.Mode.BOOT)
	Save.fetch()
	var ui := CanvasLayer.new()
	ui.layer = 5
	var glass := CanvasLayer.new()
	glass.layer = 0
	add_child(glass)
	add_child(ui)
	lens = ColorRect.new()
	lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.material = ShaderMaterial.new()
	lens.material.shader = load("res://shaders/lens.gdshader")
	glass.add_child(lens)
	loading = Style.label("Rain since Tuesday.", 34, "BarlowCond", Style.DIM)
	loading.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 128)
	_set_fade(1.0)
	ui.add_child(loading)
	swing = Swing.new()
	ui.add_child(swing)
	swing.start(true)
	get_viewport().disable_3d = true # until there is something to see
	await get_tree().process_frame
	await get_tree().process_frame

	var t0 := Time.get_ticks_msec()
	city = City.new()
	add_child(city)
	city.build()
	weather = Weather.new()
	add_child(weather)
	weather.setup(city)
	Settings.apply()
	print("world built in ", Time.get_ticks_msec() - t0, " ms, decals ", city.decal_n, " lights ", city.lights.size())
	hud = Hud.new()
	hud.visible = false
	ui.add_child(hud)
	map = CityMap.new()
	ui.add_child(map)
	map.setup(city)
	lobby = Lobby.new(self)
	add_child(lobby)
	ui.add_child(LanHud.new())
	menus = Menus.new()
	ui.add_child(menus)
	menus.start.connect(play)
	menus.choose.connect(play_night)
	Game.garage_opened.connect(menus.garage)
	Game.ring_opened.connect(menus.ring)
	Game.page_opened.connect(menus.list_page)
	Game.slept.connect(_sleep)
	Game.paper_opened.connect(func(p: Dictionary) -> void: menus.paper(p, Newspaper.archive))
	menus.to_title.connect(func() -> void:
		if Net.me:
			lobby.leave()
		else:
			show_title())
	menus.keep_driving.connect(_keep_driving)
	Game.mode_changed.connect(_on_mode)
	Sfx.active = true
	await _warm_up()
	loading.queue_free()
	_loaded()
	if Settings.user_args.has("views"):
		var shots: Node = load("res://scripts/dev/capture.gd").new()
		add_child(shots)
	elif Settings.user_args.has("lan"):
		add_child(load("res://scripts/dev/lan_bot.gd").new())
	elif Settings.user_args.has("play"):
		var bot: Node = load("res://scripts/dev/garage_bot.gd" if str(Settings.user_args["play"]).begins_with("g_") else "res://scripts/dev/house_bot.gd" if str(Settings.user_args["play"]).begins_with("h_") else "res://scripts/dev/autoplay.gd").new()
		add_child(bot)
	else:
		show_title()


## Renders one of everything behind the black screen, so nothing loads or compiles mid-chase.
func _warm_up() -> void:
	for f in DirAccess.get_files_at("res://assets/audio"):
		var n := f.trim_suffix(".import").trim_suffix(".remap")
		if n.ends_with(".wav") or n.ends_with(".ogg"):
			Sfx.stream(n.get_basename())
	var stage := Node3D.new()
	add_child(stage)
	stage.position = Vector3(-20, 0, 38)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.position = Vector3(0, 3, 14)
	cam.make_current()
	var i := 0
	for look: Array in Crowd.LOOKS + Crowd.THUGS + [Crowd.OWNER, Crowd.COP]:
		var h := Human.new()
		stage.add_child(h)
		h.setup(look[0], look[1])
		h.position = Vector3(i * 0.7 - 5.0, 0, 0)
		i += 1
	i = 0
	for kind: String in CarSpecs.ALL:
		var v := Vehicle.new()
		v.setup(kind, Color(0.1, 0.1, 0.1), 3, {"police": {"sedan": true, "armored": "ram", "interceptor": "unmarked"}.get(kind, false)})
		stage.add_child(v)
		v.position = Vector3((i % 9) * 3.0 - 12.0, 0.1, -5 - (i / 9) * 8.6)
		v.lights_on = true
		v.police_lights = kind == "sedan"
		v.audio_on()
		v.make_spray()
		v.make_wipers()
		var puff := Weather.smoke(22, 2.6, 1.5, Color(0.16, 0.17, 0.18, 0.42), 1.4)
		stage.add_child(puff)
		i += 1
	i = 0
	for kind: String in CarSpecs.BIKES:
		var b := Bike.new()
		b.setup(kind, Color(0.1, 0.1, 0.1), 3, {"police": kind == "policebike"})
		stage.add_child(b)
		b.freeze = true
		b.position = Vector3(i * 1.6 - 3.0, 0.1, 2.0)
		b.lights_on = true
		b.audio_on()
		i += 1
	var pet := DogBody.new()
	stage.add_child(pet)
	pet.position = Vector3(5.5, 0.0, 2.0)
	var tarp := MeshInstance3D.new()
	tarp.mesh = Tarp.sample()
	tarp.material_override = Tarp.skin()
	tarp.position = Vector3(0, 1.2, 4.0)
	stage.add_child(tarp)
	var all := stage.get_children().filter(func(n: Node) -> bool: return n is Node3D and n != cam)
	for n: Node3D in all:
		n.visible = false
	get_viewport().disable_3d = false
	for k in all.size(): # a few at a time, so the hook goes on swinging
		(all[k] as Node3D).visible = true
		if k % 6 == 5:
			await get_tree().process_frame
	for frame in 12:
		await get_tree().process_frame
	stage.queue_free()


func _loaded() -> void:
	swing.stop()
	if Settings.user_args.has("test"):
		print("loaded: %d frames, the longest wait %d ms" % [swing.frames, swing.worst])


## Into the game that has been opened or found: Free Roam, and nothing else.
func play_lan() -> void:
	Game.night = 0
	await play(0)
	lobby.begun()


func show_title(_keep := true) -> void:
	Game.night = 1
	Game.set_mode(Game.Mode.TITLE)
	_new_session(0)
	Game.set_mode(Game.Mode.TITLE)
	if title_cam == null:
		title_cam = Camera3D.new()
		title_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(title_cam)
	title_cam.make_current()
	title_t = 0.0
	menus.title()
	fade_to = 0.0


## Starts a night of the story from the beginning; night 0 is Free Roam.
func play_night(night: int) -> void:
	Game.night = night
	play(0)


func play(checkpoint: int) -> void:
	if Net.me and session and session.mission and session.mission.roaming() and Net.me.ledger: # the city goes on without him: only he starts over
		menus.clear()
		lobby.back_home()
		return
	_set_fade(1.0)
	menus.clear()
	Game.set_mode(Game.Mode.BOOT)
	swing.start()
	await get_tree().process_frame
	get_viewport().disable_3d = true
	_new_session(checkpoint)
	get_viewport().disable_3d = false
	_loaded()
	session.player.cam.make_current()
	Game.set_mode(Game.Mode.PLAY)
	hud.attach(session.mission)
	if checkpoint == 0:
		hud.card()
	fade_to = 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		Garage.last_look()


func _new_session(checkpoint: int) -> void:
	Garage.last_look()
	if session:
		session.queue_free()
		remove_child(session)
	session = Session.new()
	add_child(session)
	session.begin(city, weather, lens.material, checkpoint)


## The lights go out over the city and come back on another night.
func _sleep() -> void:
	if Net.me:
		lobby.bed(true)
		return
	fade_to = 1.0
	Game.set_mode(Game.Mode.CUTSCENE)
	await get_tree().create_timer(1.4).timeout
	menus.paper(Newspaper.last(), func() -> void:
		Game.night = 0
		await play(0)
		if Hideout.data().own:
			session.player.place(Warehouse.at(24.6, 3.4, Warehouse.HIGH + 0.05), -PI * 0.5))


## The night goes by for all of them, and the city stays as it is.
func lan_sleep() -> void:
	Net.me.tell(0, "night", [Newspaper.last()])
	lan_night(Newspaper.last())


func lan_night(paper: Dictionary) -> void:
	fade_to = 1.0
	Game.set_mode(Game.Mode.CUTSCENE)
	await get_tree().create_timer(1.6).timeout
	if Net.me == null:
		return
	Game.fresh_page()
	if Homes.me:
		Homes.me.tally.clear()
		Homes.me.counted = {}
	menus.paper(paper, func() -> void:
		menus.clear()
		fade_to = 0.0
		Game.set_mode(Game.Mode.PLAY))
	fade_to = 0.0


func _keep_driving() -> void:
	menus.clear()
	session.mission.free_roam()


func _on_mode(m: int) -> void:
	if m == Game.Mode.DEAD or m == Game.Mode.BUSTED:
		if Net.me: # see Mates
			return
		await get_tree().create_timer(1.6).timeout
		if Game.mode == m:
			menus.failed(m == Game.Mode.DEAD)
	elif m == Game.Mode.ENDED:
		menus.paper(Newspaper.write_night(Game.night), menus.ended)


func _set_fade(f: float) -> void:
	fade = f
	fade_to = f
	(lens.material as ShaderMaterial).set_shader_parameter("fade", f)


func _process(dt: float) -> void:
	fade = move_toward(fade, fade_to, dt * 0.9)
	var m := lens.material as ShaderMaterial
	m.set_shader_parameter("fade", fade)
	var down := Game.mode in [Game.Mode.DEAD, Game.Mode.BUSTED]
	m.set_shader_parameter("gray", 0.8 if down else 0.0)
	m.set_shader_parameter("bars", 0.09 if Game.mode == Game.Mode.CUTSCENE else 0.0)
	if Game.playing():
		Sfx.tension = move_toward(Sfx.tension, 1.0 if Game.wanted >= 2 else (0.7 if Game.wanted == 1 else (0.6 if session.player.combat > 1.0 else 0.0)), dt * 0.7)
	else:
		Sfx.tension = move_toward(Sfx.tension, 0.0, dt)
	if Game.mode == Game.Mode.TITLE and title_cam:
		title_t += dt
		var k := 0.5 - 0.5 * cos(title_t * 0.05)
		title_cam.fov = 40.0
		title_cam.look_at_from_position(Vector3(-40.0 + k * 9.0, 1.35, 41.2), Vector3(-20.0, 3.3, 37.4))
		for q: String in ["blur", "zoom_blur", "hurt"]:
			m.set_shader_parameter(q, Vector2.ZERO if q == "blur" else 0.0)
		m.set_shader_parameter("drops", 0.35 * Weather.rain)
		m.set_shader_parameter("aspect", get_viewport().get_visible_rect().size.aspect())
