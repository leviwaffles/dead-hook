class_name Menus extends Control
## Title, pause, settings, controls, and the screens for death, arrest and the end of the night.
signal start(checkpoint: int)
signal resume
signal to_title
signal keep_driving

var page: Control
var shade: ColorRect
var back_to := Callable()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.color = Color(0, 0, 0, 0)
	add_child(shade)


func clear() -> void:
	if page:
		page.queue_free()
		page = null
	shade.color.a = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if Game.mode == Game.Mode.PLAY:
			pause()
		elif Game.mode == Game.Mode.PAUSE and not back_to.is_valid():
			_resume()
		elif back_to.is_valid():
			back_to.call()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and back_to.is_valid():
		back_to.call()


func _new_page(dark: float) -> VBoxContainer:
	clear()
	back_to = Callable()
	shade.color = Color(0.004, 0.006, 0.010, dark)
	var box := VBoxContainer.new()
	page = box
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	box.offset_left = 128
	box.offset_right = 1000
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	return box


func _gap(box: Container, h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	box.add_child(c)


func _focus(box: Container) -> void:
	for c in box.get_children():
		if c is Button:
			c.grab_focus.call_deferred()
			return


func title() -> void:
	var box := _new_page(0.0)
	var name_ := Style.label("DEAD HOOK", 168, "Oswald", Style.SODIUM)
	name_.add_theme_constant_override("shadow_outline_size", 34)
	name_.add_theme_color_override("font_shadow_color", Color(1.0, 0.32, 0.04, 0.16))
	box.add_child(name_)
	box.add_child(Style.label("New York, 199X. Rain since Tuesday.", 32, "BarlowCond", Style.DIM))
	_gap(box, 64)
	box.add_child(Style.button("Start the shift", func() -> void: start.emit(0), 46))
	box.add_child(Style.button("Settings", func() -> void: settings(title), 46))
	box.add_child(Style.button("Controls", func() -> void: controls(title), 46))
	box.add_child(Style.button("Quit", func() -> void: get_tree().quit(), 46))
	_focus(box)


func pause() -> void:
	Game.set_mode(Game.Mode.PAUSE)
	_pause_page()


func _pause_page() -> void:
	var box := _new_page(0.62)
	box.add_child(Style.label("Paused", 84, "Oswald"))
	if Game.world and Game.world.mission.objective != "":
		box.add_child(Style.label(Game.world.mission.objective, 30, "BarlowCond", Style.DIM))
	_gap(box, 40)
	box.add_child(Style.button("Resume", _resume))
	box.add_child(Style.button("Settings", func() -> void: settings(_pause_page)))
	box.add_child(Style.button("Controls", func() -> void: controls(_pause_page)))
	box.add_child(Style.button("Restart from checkpoint", _restart))
	box.add_child(Style.button("Quit to title", func() -> void: to_title.emit()))
	_focus(box)


func _resume() -> void:
	clear()
	Game.set_mode(Game.Mode.PLAY)
	resume.emit()


func _restart() -> void:
	start.emit(Game.world.mission.checkpoint())


func failed(dead: bool) -> void:
	var box := _new_page(0.55)
	var text := "YOU'RE DEAD" if dead else "ARRESTED"
	if dead and Game.world.mission.fail_text != "":
		text = Game.world.mission.fail_text
	box.add_child(Style.label(text, 132, "Oswald", Style.BLOOD if dead else Style.COP_BLUE))
	box.add_child(Style.label("Nobody comes looking for a tow driver." if dead else "Danny isn't going to make your bail.", 32, "BarlowCond", Style.DIM))
	_gap(box, 48)
	box.add_child(Style.button("Try again", _restart))
	box.add_child(Style.button("Quit to title", func() -> void: to_title.emit()))
	_focus(box)


func ended() -> void:
	var box := _new_page(0.72)
	box.add_child(Style.label("$31,500 to go", 120, "Oswald", Style.SODIUM))
	box.add_child(Style.label("Same phone. Tomorrow night.", 34, "BarlowCond", Style.DIM))
	_gap(box, 34)
	var s := Game.stats
	for row: Array in [["Time on the street", "%d:%02d" % [int(s.time) / 60, int(s.time) % 60]], ["Cars taken", str(s.cars)], ["People put down", str(s.knockouts)], ["Worst heat", "%d of 3" % s.peak]]:
		var h := HBoxContainer.new()
		var k := Style.label(row[0], 28, "BarlowCond", Style.DIM)
		k.custom_minimum_size.x = 280
		h.add_child(k)
		h.add_child(Style.label(row[1], 28, "BarlowCondBold"))
		box.add_child(h)
	_gap(box, 40)
	box.add_child(Style.button("Stay out tonight", func() -> void: keep_driving.emit()))
	box.add_child(Style.button("Quit to title", func() -> void: to_title.emit()))
	_focus(box)


func controls(back: Callable) -> void:
	var box := _new_page(0.78)
	back_to = back
	box.add_child(Style.label("Controls", 84, "Oswald"))
	_gap(box, 18)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 48)
	grid.add_theme_constant_override("v_separation", 3)
	box.add_child(grid)
	for row: Array in [["", "Keyboard and mouse", "Gamepad"], ["Walk / steer", "W A S D", "Left stick"], ["Look", "Mouse", "Right stick"], ["Sprint", "Shift", "Left stick press"], ["Punch", "Left mouse", "Right trigger"], ["Block", "Right mouse", "Left trigger"], ["Shove", "F", "X"], ["Use, break in, get in or out", "E", "Y"], ["Accelerate / brake", "W / S", "Right / left trigger"], ["Handbrake", "Space", "A"], ["Dashboard or chase view", "C", "View"], ["Look behind", "Q", "Right stick press"], ["Horn / radio", "H / R", "B / D-pad right"], ["Pause", "Esc", "Menu"]]:
		for i in 3:
			grid.add_child(Style.label(row[i], 28, "BarlowCondBold" if i > 0 and row[0] != "" else "BarlowCond", Style.DIM if i == 0 or row[0] == "" else Style.PALE))
	_gap(box, 26)
	box.add_child(Style.button("Back", back))
	_focus(box)


func settings(back: Callable) -> void:
	var box := _new_page(0.78)
	back_to = func() -> void:
		Settings.save()
		back.call()
	box.add_child(Style.label("Settings", 84, "Oswald"))
	_gap(box, 18)
	_choice(box, "Graphics", "quality", [0, 1, 2], ["Low", "Medium", "High"])
	_choice(box, "Display", "fullscreen", [false, true], ["Window", "Fullscreen"])
	_choice(box, "Vertical sync", "vsync", [false, true], ["Off", "On"])
	_slider(box, "Field of view", "fov", 60, 95, 1)
	_slider(box, "Volume", "volume", 0, 1, 0.05)
	_slider(box, "Music", "music", 0, 1, 0.05)
	_slider(box, "Mouse sensitivity", "sensitivity", 0.2, 3, 0.1)
	_slider(box, "Stick sensitivity", "pad_sensitivity", 0.2, 3, 0.1)
	_slider(box, "Camera shake", "shake", 0, 1.5, 0.1)
	_choice(box, "Invert look", "invert_y", [false, true], ["Off", "On"])
	_choice(box, "Motion blur", "motion_blur", [false, true], ["Off", "On"])
	_choice(box, "Film grain", "grain", [false, true], ["Off", "On"])
	_choice(box, "Subtitles", "subtitles", [false, true], ["Off", "On"])
	_gap(box, 22)
	box.add_child(Style.button("Back", back_to))
	for c in box.get_children():
		if c is HBoxContainer:
			(c.get_child(1) as Control).grab_focus.call_deferred()
			break


func _row(box: Container, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := Style.label(text, 30, "BarlowCond", Style.DIM)
	l.custom_minimum_size.x = 300
	h.add_child(l)
	box.add_child(h)
	return h


func _choice(box: Container, text: String, key: String, values: Array, names: Array) -> void:
	var h := _row(box, text)
	var b: Button = Style.button(names[values.find(Settings.get(key))], func() -> void: pass, 30)
	b.pressed.connect(func() -> void:
		var i := (values.find(Settings.get(key)) + 1) % values.size()
		Settings.set(key, values[i])
		b.text = names[i]
		Settings.apply())
	h.add_child(b)


func _slider(box: Container, text: String, key: String, lo: float, hi: float, step: float) -> void:
	var h := _row(box, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = Settings.get(key)
	s.custom_minimum_size = Vector2(320, 38)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color(1, 1, 1, 0.16)
	bar.content_margin_top = 2
	bar.content_margin_bottom = 2
	var fill := bar.duplicate() as StyleBoxFlat
	fill.bg_color = Style.PALE
	var fill_on := bar.duplicate() as StyleBoxFlat
	fill_on.bg_color = Style.SODIUM
	s.add_theme_stylebox_override("slider", bar)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill_on)
	h.add_child(s)
	_gap(h, 0)
	var show_ := func(x: float) -> String: return "%d" % roundi(x * (100.0 if hi <= 1.0 else 1.0)) if step >= 1.0 or hi <= 1.0 else "%.1f" % x
	var v := Style.label("  " + show_.call(s.value), 30, "BarlowCondBold")
	h.add_child(v)
	s.focus_entered.connect(func() -> void: v.add_theme_color_override("font_color", Style.SODIUM))
	s.focus_exited.connect(func() -> void: v.add_theme_color_override("font_color", Style.PALE))
	s.value_changed.connect(func(x: float) -> void:
		Settings.set(key, x)
		v.text = "  " + show_.call(x)
		Settings.apply())
