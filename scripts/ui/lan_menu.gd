class_name LanMenu extends RefCounted
## The pages for playing on the local network: hosting, finding a game, and who is in it.
var m: Menus
var seeker: LanFinder
var address := ""
var password := ""
var said := ""


func _init(menus: Menus) -> void:
	m = menus


func _me(box: Container) -> void:
	var h := m._row(box, "Your name")
	var e := _line(h, Settings.lan_name, "Nick", 14)
	e.text_changed.connect(func(t: String) -> void: Settings.lan_name = t)
	m._choice(box, "Your color", "lan_color", range(Lobby.COLORS.size()), Lobby.COLOR_NAMES)
	m._choice(box, "Your jacket", "lan_look", range(Lobby.LOOKS.size()), Lobby.LOOKS.map(func(q: String) -> String: return Closet.OUTFITS[q].name.get_slice(",", 0)))


func _line(into: Container, text: String, hint: String, most: int, hidden := false) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.placeholder_text = hint
	e.max_length = most
	e.secret = hidden
	e.custom_minimum_size = Vector2(360, 46)
	e.add_theme_font_override("font", Style.font("BarlowCond"))
	e.add_theme_font_size_override("font_size", 28)
	into.add_child(e)
	return e


# ---------------------------------------------------------------- hosting

func host() -> void:
	var box := m._new_page(0.78)
	m.back_to = _home
	box.add_child(Style.label("Host a LAN game", 84, "Oswald"))
	box.add_child(_words("Up to four on one network, all in your Free Roam, with your garage and your money. A copy of your save is put aside before the first time."))
	m._gap(box, 14)
	_me(box)
	m._gap(box, 10)
	var h := m._row(box, "Password")
	var p := _line(h, password, "None needed", 20, true)
	p.text_changed.connect(func(t: String) -> void: password = t)
	m._choice(box, "Hurting each other", "lan_hurt", [false, true], ["Off", "On"])
	m._choice(box, "Ask me before spending", "lan_ask", ASK, ASK_NAMES)
	m._gap(box, 18)
	var note := _words(said)
	box.add_child(Style.button("Open the game", func() -> void:
		Settings.save()
		said = ""
		var no: String = await Lobby.me.host("%s's garage" % Lobby.card().name, password)
		if no != "":
			said = no
			host(), 46))
	box.add_child(Style.button("Back", m.back_to))
	box.add_child(note)
	m._focus(box)

const ASK := [1000, 5000, 20000, 100000, 1 << 30]
const ASK_NAMES := ["Over $1,000", "Over $5,000", "Over $20,000", "Over $100,000", "Never"]


func _words(t: String) -> Label:
	var l := Style.label(t, 28, "BarlowCond", Style.DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = 860
	return l


func _home() -> void:
	Settings.save()
	_quit_looking()
	Lobby.me.stop()
	m.title()


func _quit_looking() -> void:
	if is_instance_valid(seeker):
		seeker.queue_free()
	seeker = null


# ---------------------------------------------------------------- joining

func join() -> void:
	var box := m._new_page(0.78)
	m.back_to = _home
	if not is_instance_valid(seeker):
		seeker = LanFinder.new()
		m.add_child(seeker)
	box.add_child(Style.label("Join a LAN game", 84, "Oswald"))
	_me(box)
	m._gap(box, 14)
	box.add_child(Style.label("Games on this network", 32, "BarlowCondBold", Style.SODIUM))
	var list := VBoxContainer.new()
	list.custom_minimum_size.y = 190
	box.add_child(list)
	var show := func() -> void:
		if not is_instance_valid(list):
			return
		for c in list.get_children():
			c.queue_free()
		if seeker == null or seeker.games.is_empty():
			list.add_child(_words("Looking. A game shows up here a second or two after somebody opens it"))
			return
		for g: Dictionary in seeker.games.values():
			var ok: bool = g.version == Net.version()
			var words := "%s.  %d of %d%s%s" % [g.name, g.players, g.most, ", password" if g.locked else "", "" if ok else ".  Version %s, yours is %s" % [g.version, Net.version()]]
			var b := Style.button(words, func() -> void: _go(g.ip, g.port), 32)
			list.add_child(b)
	seeker.changed.connect(show)
	show.call()
	var h := m._row(box, "Or its address")
	var a := _line(h, Settings.lan_address, "192.168.1.20", 40)
	a.text_changed.connect(func(t: String) -> void: Settings.lan_address = t)
	var go := func(_t := "") -> void:
		var q := Settings.lan_address.strip_edges()
		if q == "":
			return
		var port := Net.PORT
		if q.count(":") == 1:
			port = int(q.get_slice(":", 1))
			q = q.get_slice(":", 0)
		_go(q, port)
	a.text_submitted.connect(go)
	h.add_child(Style.button("  Join", go, 30))
	h = m._row(box, "Password")
	var p := _line(h, password, "If it has one", 20, true)
	p.text_changed.connect(func(t: String) -> void: password = t)
	m._gap(box, 12)
	box.add_child(_note())
	box.add_child(Style.button("Back", m.back_to))


var note_: Label
func _note() -> Label:
	note_ = _words(said)
	note_.custom_minimum_size.y = 70
	note_.add_theme_color_override("font_color", Style.SODIUM)
	return note_


func _go(ip: String, port: int) -> void:
	if Lobby.me.busy:
		return
	Settings.save()
	if not Lobby.me.news.is_connected(_news):
		Lobby.me.news.connect(_news)
	Lobby.me.join(ip, port, password)


func _news(t: String) -> void:
	said = t
	if is_instance_valid(note_):
		note_.text = t


# ---------------------------------------------------------------- in the game

## Who is in it, from the pause menu.
func players() -> void:
	var box := m._new_page(0.70)
	m.back_to = m._pause_page
	var net := Net.me
	if net == null:
		m._pause_page()
		return
	box.add_child(Style.label("Players", 84, "Oswald"))
	if net.hosting:
		box.add_child(_words("The others find this game by itself, or at %s" % ", ".join(PackedStringArray(addresses()))))
	m._gap(box, 14)
	for who: int in net.cards:
		var h := HBoxContainer.new()
		var l := Style.label(net.cards[who].name + ("  (you)" if who == net.id else "  (host)" if who == 1 else ""), 32, "BarlowCondBold", net.cards[who].color)
		l.custom_minimum_size.x = 420
		h.add_child(l)
		if net.hosting and who != net.id:
			h.add_child(Style.button("Take out of the game", func() -> void:
				await net.kick(who)
				players(), 28))
		elif who != net.id and net.rtt.has(who):
			h.add_child(Style.label("%d ms" % roundi(net.rtt[who]), 28, "BarlowCond", Style.DIM))
		box.add_child(h)
	m._gap(box, 14)
	if net.hosting:
		var lob := Lobby.me
		box.add_child(Style.button("Hurting each other: %s" % ("on" if lob.hurting else "off"), func() -> void:
			lob.set_rule("hurt", not lob.hurting)
			players()))
		box.add_child(Style.button("Ask me before spending: %s" % ASK_NAMES[maxi(0, ASK.find(lob.ask_from))].to_lower(), func() -> void:
			lob.set_rule("ask", ASK[(ASK.find(lob.ask_from) + 1) % ASK.size()])
			players()))
	else:
		box.add_child(_words("Hurting each other is %s" % ("on" if Lobby.me.hurting else "off")))
	box.add_child(Style.button("Back", m.back_to))
	m._focus(box)


static func addresses() -> Array:
	var out := []
	for a: String in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	return out
