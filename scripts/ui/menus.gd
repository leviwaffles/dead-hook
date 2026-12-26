class_name Menus extends Control
## Title, pause, settings, controls, and the screens for death, arrest and the end of the night.
signal start(checkpoint: int)
signal resume
signal to_title
signal keep_driving
signal choose(night: int)

var page: Control
var shade: ColorRect
var back_to := Callable()
var news: Updates
var lan: LanMenu
var on_change := Callable()                # what redraws the page that is open, when there is news


func _ready() -> void:
	Game.mode_changed.connect(func(m: int) -> void: # whatever was picked, a page never stays up over the game
		if m == Game.Mode.PLAY and page:
			clear()
			back_to = Callable())
	lan = LanMenu.new(self)
	news = Updates.new()
	add_child(news)
	news.changed.connect(func() -> void: if on_change.is_valid(): on_change.call())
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
	on_change = Callable()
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
	for c in box.find_children("*", "Button", true, false):
		c.grab_focus.call_deferred()
		return


## Where somebody is on a list that is about to be written out again: how far down, on which row, and what that row does.
func _place(what: String) -> Dictionary:
	if not is_instance_valid(page) or page.is_queued_for_deletion() or page.get_meta("what", "") != what:
		return {}
	var list: Container = page.get_meta("list")
	var on := get_viewport().gui_get_focus_owner()
	var row: Node = on
	while row and row.get_parent() != list:
		row = row.get_parent()
	var s := list.get_parent() as ScrollContainer
	return {"down": s.scroll_vertical if s else 0, "row": row.get_index() if row else -1, "word": (on as Button).text.get_slice(",", 0) if on is Button and row != on else ""}


## Back to it. Next to what was done stands the next one like it, never something that gives a car away.
func _return_to(box: Container, list: Container, was: Dictionary) -> void:
	var best: Button = null
	var gap := 1 << 20
	for b: Button in list.find_children("*", "Button", true, false):
		var row: Node = b
		while row.get_parent() != list:
			row = row.get_parent()
		var fits: bool = b.text.begins_with(was.word) and was.word != "Give it up" if was.word != "" else row == b
		var off := absi(row.get_index() - int(was.row)) * 2 + (1 if row.get_index() < int(was.row) else 0)
		if fits and off < gap:
			gap = off
			best = b
	if best == null:
		var all := box.find_children("*", "Button", true, false)
		best = all[-1] if not all.is_empty() else null
	var s := list.get_parent() as ScrollContainer
	if s:
		s.follow_focus = false
		s.modulate.a = 0.0 # not for the one frame in which it stands at the top
	await get_tree().process_frame
	if not is_instance_valid(box) or box.is_queued_for_deletion():
		return
	if best:
		best.grab_focus()
	if s:
		s.scroll_vertical = int(was.down)
		s.modulate.a = 1.0
		await get_tree().process_frame
		if is_instance_valid(s):
			s.scroll_vertical = int(was.down)
			s.follow_focus = true


## A list that may be longer than the screen. The mouse wheel, the keys and a gamepad all move it: it follows what is picked.
func _scroll(box: Container, h: float) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size.y = h
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	box.add_child(s)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	s.add_child(list)
	return list


func title() -> void:
	var box := _new_page(0.0)
	var name_ := Style.label("DEAD HOOK", 168, "Oswald", Style.SODIUM)
	name_.add_theme_constant_override("shadow_outline_size", 34)
	name_.add_theme_color_override("font_shadow_color", Color(1.0, 0.32, 0.04, 0.16))
	box.add_child(name_)
	box.add_child(Style.label("New York, 199X.", 32, "BarlowCond", Style.DIM))
	var strip := HBoxContainer.new() # keeps its height, so nothing moves when there is news
	strip.custom_minimum_size.y = 64
	box.add_child(strip)
	on_change = func() -> void:
		if news.state in [Updates.S.FOUND, Updates.S.READY] and strip.get_child_count() == 0:
			var b := Style.button("Version %s is out. Update" % news.version, update, 32)
			b.add_theme_color_override("font_color", Style.SODIUM)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			strip.add_child(b)
	on_change.call()
	if Lobby.me and Lobby.me.why != "": # how the last one ended
		var l := Style.label(Lobby.me.why, 30, "BarlowCond", Style.SODIUM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		strip.add_child(l)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Lobby.me.why = ""
	Save.fetch()
	var finished := Save.reached > Nights.count()
	if Save.reached == 1:
		box.add_child(Style.button("Start the story", func() -> void: choose.emit(1), 46))
	elif not finished:
		box.add_child(Style.button("Continue: Night %d, %s" % [Save.reached, Nights.LIST[Save.reached - 1].title], func() -> void: choose.emit(Save.reached), 46))
	if Save.reached > 1:
		box.add_child(Style.button("Choose a night", nights, 46))
	box.add_child(Style.button("Free Roam", func() -> void: choose.emit(0), 46))
	box.add_child(Style.button("Host a LAN game", lan.host, 46))
	box.add_child(Style.button("Join a LAN game", lan.join, 46))
	box.add_child(Style.button("Settings", func() -> void: settings(title), 46))
	box.add_child(Style.button("Controls", func() -> void: controls(title), 46))
	box.add_child(Style.button("Quit", func() -> void: get_tree().quit(), 46))
	_focus(box)


## What is new, how far along it is, and what can be done about it.
func update() -> void:
	var box := _new_page(0.78)
	back_to = title
	box.add_child(Style.label("Updates", 84, "Oswald"))
	var head := Style.label("", 32, "BarlowCondBold", Style.SODIUM)
	var more := Style.label("", 28, "BarlowCond", Style.DIM)
	box.add_child(head)
	box.add_child(more)
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(620, 8)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bar.show_percentage = false
	bar.max_value = 1.0
	var flat := StyleBoxFlat.new()
	flat.bg_color = Color(1, 1, 1, 0.12)
	bar.add_theme_stylebox_override("background", flat)
	flat = StyleBoxFlat.new()
	flat.bg_color = Style.SODIUM
	bar.add_theme_stylebox_override("fill", flat)
	box.add_child(bar)
	_gap(box, 22)
	var acts := VBoxContainer.new()
	box.add_child(acts)
	var U := Updates.S
	on_change = func() -> void:
		for c in acts.get_children():
			acts.remove_child(c)
			c.queue_free()
		var mb := news.size / 1048576
		more.text = "You have version %s" % Updates.here()
		match news.state:
			U.ASKING:
				head.text = "Looking"
			U.NEWEST:
				head.text = "You have the newest version"
				more.text = Updates.here()
			U.FOUND:
				head.text = "Version %s is out" % news.version
				more.text += ". The download is %d MB. Your save stays" % mb if not Updates.by_hand() else ""
				if Updates.by_hand():
					more.text += ". Fetch %s (%d MB) from github.com/%s/releases and unpack it over the old folder. Your save stays" % [Updates.package(news.version), mb, Updates.REPO]
					acts.add_child(Style.button("Open the page", news.page))
				else:
					acts.add_child(Style.button("Download", news.fetch))
			U.LOADING:
				head.text = "Downloading version %s" % news.version
				acts.add_child(Style.button("Stop", news.stop))
			U.CHECKING:
				head.text = "Checking the download"
				more.text = ""
			U.READY:
				head.text = "Version %s is ready" % news.version
				more.text = "The game closes, updates, and starts again. Windows may ask for permission"
				acts.add_child(Style.button("Install now", news.install))
			U.FAILED, U.IDLE:
				head.text = news.why if news.why != "" else "Not checked yet"
				if news.link != "" and news.state == U.FAILED:
					acts.add_child(Style.button("Try again", news.fetch))
				else:
					acts.add_child(Style.button("Check now", news.ask))
		bar.modulate.a = 1.0 if news.state == U.LOADING else 0.0
		acts.add_child(Style.button("Back", title))
		_focus(acts)
	var t := Timer.new()
	t.wait_time = 0.2
	t.autostart = true
	t.timeout.connect(func() -> void:
		if news.state == U.LOADING:
			bar.value = news.got()
			more.text = "%d of %d MB" % [roundi(news.got() * news.size / 1048576.0), news.size / 1048576])
	box.add_child(t)
	on_change.call()
	if news.state in [U.IDLE, U.FAILED, U.NEWEST]:
		news.ask()


## Every night reached so far, to play again in any order.
func nights() -> void:
	var box := _new_page(0.78)
	back_to = title
	box.add_child(Style.label("Choose a night", 84, "Oswald"))
	box.add_child(Style.label(Nights.owed_text(Save.reached), 30, "BarlowCond", Style.DIM))
	_gap(box, 18)
	var first: Button
	var list := _scroll(box, 640)
	for c: Array in Nights.CHAPTERS:
		var open: bool = Save.reached >= c[1]
		if c[1] > 1:
			_gap(list, 18)
		list.add_child(Style.label("%s, nights %d to %d" % [c[0] if open else "Later", c[1], c[2]], 32, "BarlowCondBold", Style.SODIUM if open else Color(Style.DIM, 0.35)))
		if not open:
			continue
		for n in range(c[1], c[2] + 1):
			if n <= Save.reached:
				first = Style.button("%d   %s" % [n, Nights.LIST[n - 1].title], func() -> void: choose.emit(n), 34)
				list.add_child(first)
			else:
				list.add_child(Style.label("%d" % n, 34, "BarlowCondBold", Color(Style.DIM, 0.25)))
	_gap(box, 22)
	box.add_child(Style.button("Back", title))
	if first:
		first.grab_focus.call_deferred()


func pause() -> void:
	Game.set_mode(Game.Mode.PAUSE)
	_pause_page()


func _pause_page() -> void:
	var box := _new_page(0.62)
	box.add_child(Style.label("Paused" if Net.me == null else "Menu", 84, "Oswald"))
	var m := Game.world.mission
	var sub := "Free Roam. $%s" % Style.money(Save.cash) if m.roaming() else "Night %d: %s" % [m.night, Nights.LIST[m.night - 1].title]
	box.add_child(Style.label(sub, 30, "BarlowCondBold", Style.SODIUM))
	if m.objective != "":
		box.add_child(Style.label(m.objective, 30, "BarlowCond", Style.DIM))
	_gap(box, 40)
	box.add_child(Style.button("Resume", _resume))
	box.add_child(Style.button("Settings", func() -> void: settings(_pause_page)))
	box.add_child(Style.button("Controls", func() -> void: controls(_pause_page)))
	if Net.me:
		box.add_child(Style.button("Players", lan.players))
	if m.roaming():
		box.add_child(Style.button("Back to the yard", _restart))
	else:
		box.add_child(Style.button("Restart from checkpoint", _restart))
		box.add_child(Style.button("Restart the night", func() -> void: choose.emit(Game.night)))
	box.add_child(Style.button("Quit to title", func() -> void: to_title.emit()))
	_focus(box)


## Kessler's garage: the truck's upgrades on top, the cars kept there below.
func garage() -> void:
	Game.set_mode(Game.Mode.PAUSE)
	_garage_page()


func _garage_page() -> void:
	var g := Game.world.mission.garage
	var was := _place("garage")
	var box := _new_page(0.78)
	back_to = _resume
	box.add_child(Style.label("Garage", 84, "Oswald"))
	box.add_child(Style.label("$%s in your pocket" % Style.money(Save.cash), 30, "BarlowCond", Style.DIM))
	_gap(box, 14)
	var outer := box
	box = _scroll(outer, 720)
	outer.set_meta("what", "garage")
	outer.set_meta("list", box)
	box.add_child(Style.label("Tow truck and workshop", 32, "BarlowCondBold", Style.SODIUM))
	var house := Game.world.mission.house
	if Game.world.mission.roaming() and not Hideout.data().own:
		var offer := "The rest of the building: four more spaces, shelves for goods, and the whole upstairs. $%s" % Style.money(Hideout.PRICE)
		if Save.cash < Hideout.PRICE:
			box.add_child(Style.label(offer, 30, "BarlowCond", Style.DIM))
		else:
			box.add_child(Style.button(offer, func() -> void:
				house.buy()
				_garage_page(), 30))
	for k: String in Garage.UPGRADES:
		var u: Dictionary = Garage.UPGRADES[k]
		var n := Garage.level(k)
		var c := Garage.cost(k)
		var most := Garage.most(k)
		var how: String = u.name if most == 1 else "%s, level %d of %d" % [u.name, n, most]
		if c == 0:
			box.add_child(Style.label(how if most > 1 else "%s, fitted" % u.name, 30, "BarlowCond", Style.DIM))
		elif Save.cash < c:
			box.add_child(Style.label("%s: %s. Next costs $%s" % [how, u.what, Style.money(c)] if most > 1 else "%s: %s. Costs $%s" % [how, u.what, Style.money(c)], 30, "BarlowCond", Style.DIM))
		else:
			box.add_child(Style.button("%s: %s. $%s" % [how, u.what, Style.money(c)], func() -> void:
				g.upgrade(k)
				_garage_page(), 30))
	_gap(box, 14)
	box.add_child(Style.label("Your cars, %d of %d spaces" % [Save.garage.size(), Garage.spaces()], 32, "BarlowCondBold", Style.SODIUM))
	if Save.garage.is_empty():
		box.add_child(Style.label("Park a car in here and it stays", 30, "BarlowCond", Style.DIM))
	for v: Vehicle in g.out_now():
		var e: Dictionary = v.get_meta("slot")
		var c := Garage.fix_cost(v)
		var where := "out on the street" if e.out else "space %d" % (Garage.bay_of(v.global_position, v.d.length) + 1) if Garage.bay_of(v.global_position, v.d.length) >= 0 else "in the aisle"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 26)
		box.add_child(row)
		row.add_child(Style.label("%s, %s, %d%% sound" % [v.spec.name, where, roundi(v.hp)], 30, "BarlowCond", Style.DIM))
		var off: int = (v.get_meta("off", []) as Array).size()
		if off > 0:
			row.add_child(Style.label("%d pieces off" % off, 30, "BarlowCond", Style.SODIUM))
		elif c > 0 and not e.out and Save.cash >= c:
			row.add_child(Style.button("Repair, $%s" % Style.money(c), func() -> void:
				g.fix(v)
				_garage_page(), 30))
		if Helper.hired():
			row.add_child(Style.button("Kept" if Work.kept(v) else "Mark keep", func() -> void:
				Work.mark(v, not Work.kept(v))
				_garage_page(), 30))
		row.add_child(Style.button("Give it up", func() -> void:
			g.let_go(v)
			_garage_page(), 30))
	_gap(outer, 18)
	outer.add_child(Style.button("Close", _resume, 34))
	if was.is_empty():
		_focus(outer)
	else:
		_return_to(outer, box, was)


## A plain list of things to do or read, for everything upstairs, the shops and the people. A row without an action is only text.
func list_page(d: Dictionary) -> void:
	if Homes.me and Game.mode == Game.Mode.PLAY and not Homes.me.claim(str(d.title)): # somebody else is at it
		return
	if Game.mode != Game.Mode.PAUSE:
		Game.set_mode(Game.Mode.PAUSE)
	if d.has("groups"):
		_wall_page(d)
		return
	var was := _place("list " + str(d.title))
	var box := _new_page(d.get("dark", 0.78))
	back_to = _resume
	box.add_child(Style.label(d.title, 84, "Oswald"))
	if d.get("sub", "") != "":
		var s := Style.label(d.sub, 30, "BarlowCond", Style.DIM)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(s)
	_gap(box, 14)
	var many: bool = d.rows.size() > 11
	var list: Container = _scroll(box, 700) if many else box
	box.set_meta("what", "list " + str(d.title))
	box.set_meta("list", list)
	for r: Array in d.rows:
		if r.size() > 2 and str(r[2]) == "type": # a line to write in
			list.add_child(_line(r[1]))
		elif r[1] is Callable:
			list.add_child(Style.button(r[0], r[1], 30))
		else:
			var l := Style.label(r[0], 32 if r.size() > 2 else 30, "BarlowCondBold" if r.size() > 2 else "BarlowCond", Style.SODIUM if r.size() > 2 else Style.DIM)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
			l.custom_minimum_size.x = 860
			list.add_child(l)
	_gap(box, 18)
	box.add_child(Style.button("Close", _resume, 34))
	if d.get("at", "") != "":
		for b: Button in box.find_children("*", "Button", true, false):
			if d.at in b.text:
				_stay_on.call_deferred(b)
				return
	if was.is_empty():
		_focus(box)
	else:
		_return_to(box, list, was)


func _line(then: Callable) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = "Type a name, then Enter"
	e.max_length = 16
	e.custom_minimum_size = Vector2(420, 48)
	e.add_theme_font_override("font", Style.font("BarlowCond"))
	e.add_theme_font_size_override("font_size", 30)
	e.text_submitted.connect(func(t: String) -> void:
		if t.strip_edges() != "":
			then.call(t))
	return e


## A list that was rebuilt stays where it was.
func _stay_on(b: Button) -> void:
	await get_tree().process_frame
	if is_instance_valid(b):
		b.grab_focus()


## The planning wall: what is next on top, short rows on the left, and everything about the one that is picked on the right.
func _wall_page(d: Dictionary) -> void:
	var box := _new_page(0.95)
	back_to = _resume
	box.offset_right = 1792
	box.add_child(Style.label(d.title, 72, "Oswald"))
	var now: Dictionary = d.next
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 28)
	box.add_child(top)
	if now.is_empty():
		top.add_child(Style.label("Nothing planned. Pick something and the arrows on the street lead you there", 30, "BarlowCond", Style.DIM))
	else:
		top.add_child(Style.label("Next: %s%s" % [now.title, ", " + now.place if now.place != "" else ""], 36, "BarlowCondBold", Style.SODIUM))
		var off := Style.button("Take it off", d.clear, 30)
		off.set_meta("last", true)
		top.add_child(off)
	_gap(box, 10)
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 48)
	box.add_child(both)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 800
	both.add_child(left)
	var list := _scroll(left, 690)
	var card := PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.05, 0.06, 0.08, 0.85)
	back.set_content_margin_all(34)
	card.add_theme_stylebox_override("panel", back)
	card.custom_minimum_size = Vector2(780, 690)
	both.add_child(card)
	var about := VBoxContainer.new()
	about.add_theme_constant_override("separation", 8)
	card.add_child(about)
	var first: Button = null
	for g: Dictionary in d.groups:
		var head := Style.label(g.name, 34, "BarlowCondBold", Style.SODIUM)
		list.add_child(head)
		if g.rows.is_empty():
			list.add_child(Style.label(g.none, 28, "BarlowCond", Style.DIM))
		for e: Dictionary in g.rows:
			var b := Style.button(e.title, (e.act as Callable) if e.act is Callable else func() -> void: pass, 32)
			for q: String in ["normal", "hover", "pressed", "focus", "disabled"]:
				b.get_theme_stylebox(q).content_margin_left = 26
			b.add_theme_color_override("font_color", Style.PALE)
			b.custom_minimum_size.x = 780
			var bar := ColorRect.new()
			bar.color = e.tint
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(bar)
			bar.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
			bar.offset_left = 4
			bar.offset_right = 12
			bar.offset_top = 7
			bar.offset_bottom = -7
			var r := Style.label("next" if e.id == now.get("id", "") else e.right, 28, "BarlowCond", Style.SODIUM if e.id == now.get("id", "") else Style.DIM)
			r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			b.add_child(r)
			r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			r.offset_right = -30
			b.focus_entered.connect(_wall_card.bind(about, e, e.id == now.get("id", "")))
			list.add_child(b)
			if first == null or e.id == now.get("id", ""):
				first = b
		_gap(list, 14)
	_gap(box, 14)
	var out := Style.button("Close", _resume, 34)
	box.add_child(out)
	if first:
		first.grab_focus.call_deferred()
	else:
		about.add_child(Style.label("There's nothing on it yet", 32, "BarlowCond", Style.DIM))
		out.grab_focus.call_deferred()


## Everything about one row.
func _wall_card(into: VBoxContainer, e: Dictionary, on: bool) -> void:
	for c in into.get_children():
		into.remove_child(c)
		c.queue_free()
	var line := func(t: String, size_: int, face: String, c: Color, parent: Container) -> Label:
		var l := Style.label(t, size_, face, c)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(l)
		return l
	line.call(e.title, 46, "Oswald", Color(e.tint), into)
	line.call(e.about, 30, "BarlowCond", Style.PALE, into)
	_gap(into, 12)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	into.add_child(grid)
	for f: Array in e.facts:
		var k := Style.label(f[0], 30, "BarlowCondBold", Style.DIM)
		k.custom_minimum_size.x = 150
		k.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid.add_child(k)
		line.call(f[1], 30, "BarlowCond", Style.PALE, grid)
	if not e.steps.is_empty():
		_gap(into, 14)
		line.call("How", 32, "BarlowCondBold", Style.SODIUM, into)
		for i: int in e.steps.size():
			line.call("%d.  %s" % [i + 1, e.steps[i]], 30, "BarlowCond", Style.PALE, into)
	if e.go != "":
		_gap(into, 14)
		line.call("This is what you do next" if on else "Click or press %s: %s" % ["A" if Game.using_pad else "Enter", str(e.go).to_lower()], 30, "BarlowCondBold", Style.SODIUM, into)


## Last night's paper. Whatever comes after it is called when it is put away.
func paper(p: Dictionary, after: Callable) -> void:
	if p.is_empty():
		after.call()
		return
	clear()
	back_to = Callable()
	var f := FrontPage.new(p)
	page = f
	add_child(f)
	f.closed.connect(func() -> void:
		page = null
		after.call())


## The fight ring: get in, put money on somebody else, or stand about.
func ring() -> void:
	Game.set_mode(Game.Mode.PAUSE)
	_ring_page("")


func _ring_page(said: String) -> void:
	var j := Game.world.mission.jobs
	var p := Game.world.player
	var box := _new_page(0.78)
	back_to = _resume
	box.add_child(Style.label("Fight ring", 84, "Oswald"))
	box.add_child(Style.label("$%s in your pocket" % Style.money(Save.cash), 30, "BarlowCond", Style.DIM))
	if said != "":
		box.add_child(Style.label(said, 30, "BarlowCond"))
	_gap(box, 14)
	box.add_child(Style.label("Get in", 32, "BarlowCondBold", Style.SODIUM))
	box.add_child(Style.button("Fight with your fists. $%d for the first man, up to $%d for the fourth" % [Jobs.PURSES[0], Jobs.PURSES[-1]], func() -> void:
		var s: Dictionary = j.near
		_resume()
		j._start_fight(s), 30))
	box.add_child(Style.button("Fight a man with a crowbar. $%d" % Jobs.BAR_PURSE, func() -> void:
		var s: Dictionary = j.near
		_resume()
		j._start_fight(s, true), 30))
	_gap(box, 14)
	box.add_child(Style.label("Next up: %s against %s" % [j.card[0].name, j.card[1].name], 32, "BarlowCondBold", Style.SODIUM))
	if Save.cash < Jobs.STAKES[0]:
		box.add_child(Style.label("Bets start at $%d" % Jobs.STAKES[0], 30, "BarlowCond", Style.DIM))
	else:
		if j.stake > Save.cash:
			j.next_stake()
		box.add_child(Style.button("Stake: $%d. Change it" % j.stake, func() -> void:
			j.next_stake()
			_ring_page(""), 30))
		for i in 2:
			box.add_child(Style.button("Bet on %s, pays $%d" % [j.card[i].name, roundi(j.stake * float(j.card[i].pays) / 5.0) * 5], func() -> void:
				_resume()
				j.bet(i), 30))
	_gap(box, 14)
	box.add_child(Style.label("Ringside", 32, "BarlowCondBold", Style.SODIUM))
	if p.hp < 99.0 and Save.cash >= Jobs.PATCH:
		box.add_child(Style.button("Get patched up. $%d" % Jobs.PATCH, func() -> void:
			j.patch_up()
			_ring_page("Tape, ice, and he doesn't ask how you feel."), 30))
	else:
		box.add_child(Style.label("Get patched up: $%d%s" % [Jobs.PATCH, ", but there's nothing to patch" if p.hp >= 99.0 else ""], 30, "BarlowCond", Style.DIM))
	if Save.cash >= Jobs.DRINK:
		box.add_child(Style.button("Have a drink. $%d. Blows hurt less for a while" % Jobs.DRINK, func() -> void:
			j.drink()
			_ring_page("It burns all the way down."), 30))
	box.add_child(Style.button("Ask around", func() -> void: _ring_page(j.ask_around()), 30))
	_gap(box, 18)
	box.add_child(Style.button("Leave", _resume, 34))
	_focus(box)


func _resume() -> void:
	clear()
	Game.set_mode(Game.Mode.PLAY)
	resume.emit()


func _restart() -> void:
	if Game.world.mission.roaming():
		choose.emit(0)
		return
	start.emit(Game.world.mission.checkpoint())


## A line under each way a night can go wrong.
const WHY := {
	"TOO MANY DENTS": "He said clean. He looked at it once and walked away.",
	"YOU WRECKED THE CAR": "Nobody pays for a car in that state.",
	"THE CAR IS SCRAP": "Nobody pays for a car in that state.",
	"YOUR TRUCK IS DEAD": "No truck, no job.",
	"THEY'LL REMEMBER YOU NOW": "Three guards, and every one of them could draw you.",
	"THAT'S NOT KOWALSKI": "Kowalski is five foot six. Somebody was bound to notice.",
	"THAT WAS THE CONTAINER": "It went down with the doors open. So did the plan.",
	"THERE'S NO MONEY LEFT": "You threw all of it. It worked, in a way.",
	"TOO LATE": "He didn't wait.",
	"YOU LOST HIM": "One wrong light and he was gone.",
	"DANNY SAW YOU": "He knows your headlights better than anyone.",
	"HE GOT AWAY": "One more block and you had him.",
	"IT GOT AWAY": "Four tons of money, and you lost sight of it.",
	"TOO MUCH FELL OFF": "It's all over the avenue. People are helping themselves.",
	"YOU LOST THE BOOK": "Somebody will find it. Not you.",
	"THE CAKE IS ON THE STREET": "Three tiers. The pigeons got there before you did.",
	"YOU LOOKED IN THE TRUNK": "Now you know. That was the one thing.",
	"ONE OF THEM GOT AWAY": "He'll have told everybody by breakfast.",
	"THE GARBAGE TRUCK GOT THERE FIRST": "It's under two tons of coffee grounds now.",
	"THEY TOOK THE PLACE APART": "The safe, the phone, the coffee machine. All of it.",
	"THEY'D RATHER WALK": "In this weather, too.",
	"RUTH GOT OUT AND WALKED": "She said she'd had better rides from ambulances.",
	"DANNY NEEDED A GENTLER DRIVER": "He made it as far as the hospital. Somebody else drove him.",
	"DANNY'S RIBS DISAGREED": "He asked you to pull over. He asked twice.",
	"YOU HURT HIM": "That was the one rule tonight.",
	"HE BEAT YOU": "He's telling somebody about it right now.",
	"HE KNOWS THAT TRUCK": "It has your name on the door.",
	"HIS TRAIN LEFT": "He waited on the platform as long as he could.",
	"THE PATROL CAR FOUND THEM": "Three men on a ball court, and one of them could talk.",
	"THE MANAGER CAME BACK": "He counted the crates. Then he counted you.",
	"THE RAID GOT THERE FIRST": "Everybody on the floor. Some of them already were.",
	"THE POLICE GOT THERE FIRST": "The bags are evidence now.",
	"THE CAR IS GONE": "Hard to do the job without it.",
	"THEY TOOK THE BUS": "Exact change, three ski masks.",
	"ONE OF THEM WENT DOWN": "The other two didn't wait to ask who was driving.",
	"THEY GAVE UP ON YOU": "A getaway driver has one job.",
	"NOBODY GETS AWAY IN THAT": "It stopped. The sirens didn't.",
	"THEY KEPT YOUR SHARE": "They said it was for the chiropractor.",
	"YOU LEFT THEM IN THE CAR": "Three men, three bags, no driver.",
	"THE TRUCK IS GONE": "And everything in it.",
	"THE LOAD IS ALL OVER THE STREET": "Nobody's buying it off the pavement.",
	"YOU CAN SMELL IT FROM HERE": "Four hundred pounds of fish. It was fresh once.",
	"IT DIED IN THE WRONG PLACE": "An accident needs a place to happen.",
	"THEY FOUND YOU SITTING IN IT": "Hard to call it stolen with you behind the wheel.",
	"SOMEBODY SAW YOU WALK AWAY": "She described the jacket, the hat and the limp.",
	"THE LAST CABLE SNAPPED": "The machine is still in the wall. The alarm works fine.",
	"NOBODY PAYS FOR A WRECK": "He said keep it.",
}


func failed(dead: bool) -> void:
	var box := _new_page(0.55)
	var text := "YOU'RE DEAD" if dead else "ARRESTED"
	if dead and Game.world.mission.fail_text != "":
		text = Game.world.mission.fail_text
	box.add_child(Style.label(text, 132, "Oswald", Style.BLOOD if dead else Style.COP_BLUE))
	var free := Game.world.mission.roaming()
	if free:
		var lost := roundi(Save.cash * (0.1 if dead else 0.25))
		Save.earn(-lost)
		box.add_child(Style.label("It cost you $%s." % Style.money(lost) if lost > 0 else "You had nothing on you worth taking.", 32, "BarlowCond", Style.DIM))
	else:
		var why: String = _why(Game.world.mission.fail_text) if dead else ""
		if why == "":
			why = "Nobody comes looking for a tow driver."
		box.add_child(Style.label(why if dead else "Danny isn't going to make your bail.", 32, "BarlowCond", Style.DIM))
	_gap(box, 48)
	box.add_child(Style.button("Back on the street" if free else "Try again", _restart))
	box.add_child(Style.button("Quit to title", func() -> void: to_title.emit()))
	_focus(box)


## The dry line under a failure. The ones with a name in them share theirs.
static func _why(text: String) -> String:
	if WHY.has(text):
		return WHY[text]
	for end: Array in [["GOT OUT", "You left the door open and went for a walk."], ["'S DOWN", "You were supposed to bring them back standing up."], ["SAW YOU", "He turned around once. That was enough."]]:
		if text.ends_with(end[0]):
			return end[1]
	return ""


func ended() -> void:
	var box := _new_page(0.72)
	var night := Game.night
	var last := night >= Nights.count()
	var name_ := night in [40, Nights.count()] # the end of a story, not only of a night
	var owed := Nights.owed(night + 1)
	var head: String = "Dead Hook" if name_ else "$%s to go" % Style.money(owed) if owed > 0 else "Paid in full" if night in Nights.PAID_UP else Nights.LIST[night - 1].title
	box.add_child(Style.label(head, 120, "Oswald", Style.SODIUM))
	if night == 10:
		box.add_child(Style.label("End of the first part. Sal is paid. Somebody else has been counting.", 34, "BarlowCondBold"))
	box.add_child(Style.label(Nights.LIST[night - 1].over, 34, "BarlowCond", Style.DIM))
	_gap(box, 34)
	var s := Game.stats
	for row: Array in [["Time on the street", "%d:%02d" % [int(s.time) / 60, int(s.time) % 60]], ["Cars taken", str(s.cars)], ["People put down", str(s.knockouts)], ["Worst heat", "%d of 3" % s.peak]] + ([["Paid into your pocket", "$%s" % Style.money(Save.last_pay)]] if Save.last_pay > 0 else []):
		var h := HBoxContainer.new()
		var k := Style.label(row[0], 28, "BarlowCond", Style.DIM)
		k.custom_minimum_size.x = 280
		h.add_child(k)
		h.add_child(Style.label(row[1], 28, "BarlowCondBold"))
		box.add_child(h)
	_gap(box, 40)
	if last:
		box.add_child(Style.label("Thanks for playing. The city is still out there in Free Roam. So is the bank, and so is the phone.", 28, "BarlowCond", Style.DIM))
		_gap(box, 12)
	else:
		box.add_child(Style.button("Next night: %s" % Nights.LIST[night].title, func() -> void: choose.emit(night + 1)))
	box.add_child(Style.button("Stay out tonight", func() -> void: keep_driving.emit()))
	box.add_child(Style.button("Quit to title", func() -> void: to_title.emit()))
	_focus(box)


func controls(back: Callable) -> void:
	var box := _new_page(0.78)
	back_to = back
	box.add_child(Style.label("Controls", 60, "Oswald"))
	_gap(box, 4)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 48)
	grid.add_theme_constant_override("v_separation", 0)
	box.add_child(grid)
	for row: Array in [["", "Keyboard and mouse", "Gamepad"], ["Walk / steer", "W A S D", "Left stick"], ["Look", "Mouse", "Right stick"], ["Sprint", "Shift", "Left stick press"], ["Jump", "Space", "A"], ["Punch", "Left mouse", "Right trigger"], ["Block", "Right mouse", "Left trigger"], ["Shove", "F", "X"], ["Heavy hit", "Hold left mouse, let go", "Hold right trigger, let go"], ["Counter", "Block just before it lands, then punch", "Same"], ["Crowbar out or away (always on you)", "X", "D-pad down"], ["Use, break in, get in or out", "E", "Y"], ["Pick up people or trash, load, open trunks", "E", "Y"], ["Open or shut a door or trunk (point at its handle)", "Left mouse", "Right trigger"], ["Throw trash or people / close a trunk", "Left mouse / F", "Right trigger / X"], ["Free Roam: take a job, pay, sell a car", "F", "X"], ["Accelerate / brake", "W / S", "Right / left trigger"], ["Hard brake (add steering to drift)", "Space", "A"], ["Tow truck: hook a car, or drop it (even on the move)", "F", "X"], ["Headlights, or flashlight on foot", "L", "D-pad left"], ["Pockets: food, first aid", "G", "B (on foot)"], ["City map", "M", "D-pad up"], ["Camera views (3 on foot, 6 in a car)", "1 to 6, or C", "View"], ["Look behind", "Q", "Right stick press"], ["Horn / radio", "H / R", "B / D-pad right"], ["Pause", "Esc", "Menu"]]:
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
	_slider(box, "Light glare", "glare", 0, 2, 0.1)
	_slider(box, "Camera shake", "shake", 0, 1.5, 0.1)
	_choice(box, "Invert look", "invert_y", [false, true], ["Off", "On"])
	_choice(box, "Motion blur", "motion_blur", [false, true], ["Off", "On"])
	_choice(box, "Film grain", "grain", [false, true], ["Off", "On"])
	_choice(box, "Subtitles", "subtitles", [false, true], ["Off", "On"])
	_choice(box, "Hints for new things", "hints", [false, true], ["Off", "On"])
	_choice(box, "Look for updates", "updates", [false, true], ["Off", "On"])
	_gap(box, 22)
	if Game.mode != Game.Mode.PAUSE:
		box.add_child(Style.button("Check for updates", update))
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
