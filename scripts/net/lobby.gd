class_name Lobby extends Node
## Opens and closes games on the network: from the title into one, and out of it again, whoever ends it. It does nothing while alone.
signal news(text: String)
static var me: Lobby
const COLORS := [Color(0.95, 0.72, 0.25), Color(0.38, 0.72, 0.95), Color(0.55, 0.85, 0.45), Color(0.95, 0.48, 0.42), Color(0.78, 0.62, 0.95), Color(0.93, 0.93, 0.90)]
const COLOR_NAMES := ["Amber", "Blue", "Green", "Red", "Violet", "White"]
const LOOKS := ["work", "navy", "maroon", "tan", "green", "black"] # hoods to start out in, before anything is bought
const WAIT := 12.0
var main: Node
var net: Net
var why := ""                    # what the title says when it was ended from outside
var busy := false
var hurting := false             # whether they can hurt each other: the host's switch
var ask_from := 5000             # and what may be spent at once without asking him
var beds := {}                   # who wants to sleep
var ending := false


func _init(m: Node) -> void:
	main = m
	me = self
	process_mode = Node.PROCESS_MODE_ALWAYS


static func card() -> Dictionary:
	var n := Settings.lan_name.strip_edges()
	return {"name": n if n != "" else "Nick", "color": COLORS[Settings.lan_color % COLORS.size()], "wear": LOOKS[Settings.lan_look % LOOKS.size()]}


func _open() -> void:
	shut()
	why = ""
	net = Net.new()
	net.card = card()
	main.add_child(net)
	net.lost.connect(_lost)
	net.told.connect(_told)
	net.left.connect(_left)
	net.joined.connect(_joined)


# ---------------------------------------------------------------- hosting

func host(title: String, password: String, port := Net.PORT) -> String:
	Save.put_by()
	_open()
	net.title = title
	net.password = password
	if net.host(port) != OK:
		shut()
		return "Port %d is taken on this PC. Another game is probably being hosted on it already" % port
	_rules()
	await main.play_lan()
	return ""


# ---------------------------------------------------------------- joining

func join(address: String, port: int, password: String) -> void:
	_open()
	net.password = password
	busy = true
	var t := 0.0
	if net.join(address, port) != OK:
		_no("\"%s\" is not an address. It looks like 192.168.1.20" % address)
		return
	news.emit("Calling %s" % address)
	while busy and t < WAIT and net and net.world.is_empty():
		await get_tree().create_timer(0.1, true, false, true).timeout
		t += 0.1
		if net and net.ready_ and t > 1.0:
			news.emit("They have answered. Waiting for the city")
	if not busy or net == null:
		return
	if net.world.is_empty():
		_no(no_answer(address, port))
		return
	busy = false
	Ledger.take_on(net.world.save)
	for k: String in net.world.get("mates", {}):
		Save.house[k] = net.world.mates[k]
	if not Save.house.get("wear", "work") in Save.house.clothes:
		Save.house.wear = net.card.wear
	_rules(net.world.get("rules", []))
	await main.play_lan()


static func no_answer(address: String, port: int) -> String:
	return "Nobody answers at %s. Check three things: both PCs are on the same network, the firewall on the host's PC lets Dead Hook through, and port %d (UDP) is open there" % [address, port]


func _no(text: String) -> void:
	busy = false
	shut()
	news.emit(text)


## Called off while it was still ringing.
func stop() -> void:
	busy = false
	shut()


# ---------------------------------------------------------------- once the city stands

func begun() -> void:
	if net == null:
		return
	net.open_books()
	net.told_no = Ask.refuses if net.hosting else Callable()
	var n := net.cards.size() - 1
	if net.hosting:
		Game.notice.emit("Your game is open. The others find it under Join a LAN game")
	elif n > 0:
		Game.notice.emit("You are in. %s to talk" % "Enter")
	Game.player().place(spot(net.id), 0.0 if net.hosting else PI)
	wear()


## Beside each other in front of the office.
func spot(who: int) -> Vector3:
	var all: Array = net.cards.keys()
	all.sort()
	return Vector3(14.6, 0.05, -15.0) + [Vector3.ZERO, Vector3(1.3, 0, 0.4), Vector3(-1.3, 0, 0.4), Vector3(0.2, 0, 1.5)][maxi(0, all.find(who)) % 4]


## Only he starts over, in the yard. For the others nothing has happened.
func back_home() -> void:
	var p := Game.player()
	if p.haul.who or p.haul.thing:
		p.haul.drop()
	if p.car:
		p._exit_car()
	p.hp = 100.0
	p.arrest = 0.0
	p.locked_input = false
	p.state = Player.State.FOOT
	Game.set_wanted(0)
	p.place(spot(net.id), 0.0)
	Game.set_mode(Game.Mode.PLAY)


## What he has on, told to everybody.
func wear() -> void:
	if net == null:
		return
	net.card.wear = Closet.wear()
	net.tell(0, "look", [net.card])


func _joined(who: int) -> void:
	if net.hosting:
		say("", "%s is here" % name_of(who))


func _left(who: int) -> void:
	beds.erase(who)
	if net and net.hosting and not ending:
		say("", "%s has left" % net.names.get(who, "Somebody"))


func name_of(who: int) -> String:
	if net == null:
		return "Nick"
	return str(net.cards.get(who, {}).get("name", net.names.get(who, "Nick")))


func _lost(text: String) -> void:
	if ending:
		return
	match text:
		"no answer":
			if busy:
				_no(no_answer("that address", net.port))
			return
		"host left":
			why = "The host is gone. Everything up to then is saved on their PC"
		_:
			why = text
	if busy:
		_no(why if why != "turned away" else "They didn't let you in")
		return
	if net and net.sworn:
		return
	leave.call_deferred()


## Back to the title, by choice or not.
func leave() -> void:
	if ending:
		return
	ending = true
	if net and net.hosting:
		Garage.last_look()
		if net.ledger:
			net.ledger.look(true)
		Save.keep()
		net.tell(0, "bye", ["%s has closed the game. Everything is saved there" % net.card.name])
		net.mp.poll()
		await get_tree().create_timer(0.25, true, false, true).timeout
	elif net and net.ledger:
		net.ledger.look(true)
		net.pockets(true)
		net.mp.poll()
		await get_tree().create_timer(0.15, true, false, true).timeout
	var was_guest := net != null and not net.hosting
	Controls.mute(false)
	shut()
	if was_guest:
		Save.come_home()
	ending = false
	main.show_title(false)


func shut() -> void:
	if net:
		net.close()
		net.queue_free()
		net = null
	beds.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and net:
		if net.hosting:
			if net.ledger:
				net.ledger.look(true)
			Save.keep()
			net.tell(0, "bye", ["%s has closed the game. Everything is saved there" % net.card.name])
		elif net.ledger:
			net.ledger.look(true)
			net.pockets(true)
		net.mp.poll()


# ---------------------------------------------------------------- rules, words, beds

func _rules(list: Array = []) -> void:
	if list.size() >= 2:
		hurting = bool(list[0])
		ask_from = int(list[1])
	else:
		hurting = Settings.lan_hurt
		ask_from = Settings.lan_ask


func rules() -> Array:
	return [hurting, ask_from]


## The host has changed one of them.
func set_rule(what: String, v: Variant) -> void:
	if what == "hurt":
		hurting = v
		Settings.lan_hurt = v
	else:
		ask_from = v
		Settings.lan_ask = v
	Settings.save()
	net.tell(0, "rules", rules())


signal said(who: String, color: Color, text: String)


func say(who: String, text: String) -> void:
	if net == null:
		return
	net.tell(0, "say", [who, text])
	said.emit(who, net.card.color, text)


func _told(from: int, what: String, a: Array) -> void:
	match what:
		"say":
			var c: Color = net.cards.get(from, {}).get("color", Color.WHITE)
			said.emit(str(a[0]).left(20), c, str(a[1]).left(160))
			if str(a[0]) != "":
				Sfx.ui("ui", -18.0, 1.5)
		"rules":
			if from == 1:
				_rules(a)
		"note":
			Game.notice.emit(str(a[0]))
		"bed":
			beds[from] = a[0]
			if a[0]:
				Game.notice.emit("%s wants to sleep. The bed is on the upper floor" % name_of(from))
			_night()
		"night":
			main.lan_night(a[0])


## Everybody has to agree before the night goes by.
func bed(on: bool) -> void:
	beds[net.id] = on
	net.tell(0, "bed", [on])
	if on and not _night():
		Game.notice.emit("The others have to lie down too. %d of %d so far" % [beds.values().count(true), net.cards.size()])


func _night() -> bool:
	if beds.values().count(true) < net.cards.size():
		return false
	beds.clear()
	if net.hosting:
		main.lan_sleep()
	return true
