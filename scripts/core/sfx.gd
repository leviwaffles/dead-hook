extends Node
## Positional audio pools, engine/tyre loops, layered rain ambience and tension-driven music.
var streams := {}; var pool: Array[AudioStreamPlayer3D] = []; var ui_pool: Array[AudioStreamPlayer] = []; var amb := {}; var music := {}; var tension := 0.; var inside := 0.; var next_event := 14.; var ducks := 0.; var active := false
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Sfx", "Ambience", "Music"]: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b); AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var rv := AudioEffectReverb.new(); rv.room_size = .62; rv.damping = .65; rv.wet = .13; rv.dry = 1.; rv.hipass = .15; AudioServer.add_bus_effect(1, rv); var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 20000; AudioServer.add_bus_effect(2, lp); AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for b in ["Voice", "Phone", "Radio"]: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b); AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master" if b == "Voice" else ("Music" if b == "Radio" else "Voice"))
	for b: Array in [["Phone", 380., 3100.], ["Radio", 110., 6200.]]: # a telephone earpiece, and small speakers in a dashboard
		var h := AudioEffectHighPassFilter.new(); h.cutoff_hz = b[1]; h.db = AudioEffectFilter.FILTER_12DB; var l := AudioEffectLowPassFilter.new(); l.cutoff_hz = b[2]; l.db = AudioEffectFilter.FILTER_12DB
		for e in [h, l]: AudioServer.add_bus_effect(AudioServer.get_bus_index(b[0]), e)
	mouth = AudioStreamPlayer.new(); add_child(mouth)
	for i in 28: var p := AudioStreamPlayer3D.new(); p.bus = "Sfx"; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE; add_child(p); pool.append(p)
	for i in 6: var p := AudioStreamPlayer.new(); p.bus = "Sfx"; add_child(p); ui_pool.append(p)
	for n in [["rain", -9.], ["gutter", -22.], ["traffic", -25.], ["rain_window", -60.]]: amb[n[0]] = _bed(n[0], "Ambience", n[1])
	music.ambient = _bed("music_ambient", "Music", -60.); music.chase = _bed("music_chase", "Music", -60.)
	if Settings.user_args.has("test") and not Settings.user_args.has("audio"): AudioServer.set_bus_mute(0, true)
func stream(n: String, loop := false) -> AudioStream:
	Swing.beat()
	var k := n + ("|l" if loop else "")
	if streams.has(k): return streams[k]
	var p := "res://assets/audio/%s.ogg" % n; if not ResourceLoader.exists(p): p = "res://assets/audio/%s.wav" % n
	var s: AudioStream = load(p)
	if loop:
		s = s.duplicate()
		if s is AudioStreamWAV: s.loop_mode = AudioStreamWAV.LOOP_FORWARD; s.loop_begin = 0; s.loop_end = int(s.get_length() * s.mix_rate)
		else: s.loop = true
	streams[k] = s; return s
## The recording of a spoken line, or null when nobody has read it.
var mouth: AudioStreamPlayer
func line_stream(who: String, text: String) -> AudioStream:
	var p := "res://assets/voice/%s.ogg" % ("%s|%s" % [who, text]).md5_text().left(12); return load(p) if ResourceLoader.exists(p) else null
## Speaks a line of the story and returns its length, 0 when there is no recording.
func speak(who: String, text: String, phone: bool) -> float:
	mouth.stop(); var s := line_stream(who, text); if s == null: return 0.
	mouth.stream = s; mouth.bus = "Phone" if phone else "Voice"; mouth.volume_db = 9. if phone else 0.; mouth.play(); return s.get_length()
func talking() -> bool: return mouth.playing
## Somebody on the street says it, from where they stand.
func speak_at(who: String, text: String, n: Node3D) -> float:
	var s := line_stream(who, text); if s == null: return 0.
	var p := AudioStreamPlayer3D.new(); p.stream = s; p.bus = "Voice"; p.unit_size = 7.; p.max_distance = 60.; p.volume_db = 2.; n.add_child(p); p.position.y = 1.6; p.play(); p.finished.connect(p.queue_free); return s.get_length()
func _bed(n: String, bus: String, db: float) -> AudioStreamPlayer: var p := AudioStreamPlayer.new(); p.stream = stream(n, true); p.bus = bus; p.volume_db = db; add_child(p); p.play(); return p
func at(n: String, pos: Vector3, db := 0., pitch := 1., unit := 6., delay := 0.) -> void:
	if delay > 0: await get_tree().create_timer(delay).timeout
	var best: AudioStreamPlayer3D = null
	for p in pool: if not p.playing: best = p; break
	if best == null: best = pool[randi() % pool.size()]
	best.stream = stream(n); best.global_position = pos; best.volume_db = db; best.pitch_scale = pitch * randf_range(.95, 1.05); best.unit_size = unit; best.max_distance = 140; best.play()
## Someone's voice: kind is effort, hurt, fall, fear, gasp or moan; who picks one of four men, or one of three women (4 to 6). All are recordings of people.
var said := {} # the clip each voice used last, so it doesn't repeat itself
func voice(kind: String, who: int, pos: Vector3, db := -4., delay := 0.) -> void:
	var woman := who >= 4; var n := kind; var many := 2
	match kind:
		"moan": n = "gasp_w" if woman else "moan"; many = 2 if woman else 6
		"fear": n = "fear_w" if woman else "fear_m"; many = 6
		"gasp": n = "gasp_w" if woman else "gasp_m"; many = 2 if woman else 3
		"hurt": n = "hurt_%d" % who; many = 5 if woman else 6
		"fall": n = "fall_%d" % who; many = 2 if woman else 3
		_: n = "%s_%d" % [kind, mini(who, 3)]
	var i := randi() % many; if i == said.get(n, -1): i = (i + 1) % many
	said[n] = i; at("%s_%d" % [n, i], pos, db, [1., .96, 1.05, .98, 1., 1.04, .97][clampi(who, 0, 6)], 5., delay)
func ui(n := "ui", db := -10., pitch := 1.) -> void: for p in ui_pool: if not p.playing: p.stream = stream(n); p.volume_db = db; p.pitch_scale = pitch; p.play(); return
func loop3d(n: String, parent: Node3D, db := -80., unit := 5., maxd := 90.) -> AudioStreamPlayer3D: var p := AudioStreamPlayer3D.new(); p.stream = stream(n, true); p.bus = "Sfx"; p.volume_db = db; p.unit_size = unit; p.max_distance = maxd; p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP; parent.add_child(p); p.play(randf() * p.stream.get_length()); return p
func rand(base: String, n: int) -> String: return "%s_%d" % [base, randi() % n]
func thunder(delay: float, s: float) -> void: await get_tree().create_timer(delay).timeout; ui("thunder_a" if randf() < .65 else "thunder_b", lerpf(-14, -4, s), randf_range(.75, 1.))
func _process(dt: float) -> void:
	var wet_db := linear_to_db(maxf(.0001, sqrt(Weather.rain))); amb.rain.volume_db = maxf(-80., lerpf(-9., -20., inside) + wet_db); amb.rain_window.volume_db = maxf(-80., lerpf(-60., -9., pow(inside, .3)) + wet_db); amb.gutter.volume_db = -22. + linear_to_db(maxf(.0001, Weather.wet)); (AudioServer.get_bus_effect(2, 0) as AudioEffectLowPassFilter).cutoff_hz = lerpf(20000., 3800., inside)
	music.ambient.volume_db = move_toward(music.ambient.volume_db, lerpf(-15., -34., tension), dt * 14.); music.chase.volume_db = move_toward(music.chase.volume_db, -13. if tension > .55 else -60., dt * (30. if tension > .55 else 9.))
	if not active: return
	next_event -= dt
	if next_event < 0:
		next_event = randf_range(16., 38.); var c := get_viewport().get_camera_3d(); if c == null: return
		var p := c.global_position + Vector3(randf_range(-1, 1), .2, randf_range(-1, 1)).normalized() * 110.
		match randi() % 5:
			0, 1: at("siren_wail", p, -13., randf_range(.86, .95), 16.); at("siren_wail", p + Vector3(8, 0, 5), -15., .9, 16., 4.)
			2: at("horn", p, -14., randf_range(.8, 1.), 14.)
			3: at("subway", Vector3(20.6, -4, 48), 2., 1., 14.)
			4: at("car_alarm", p, -20., .95, 14.)
