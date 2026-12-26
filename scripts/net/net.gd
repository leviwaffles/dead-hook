class_name Net extends Node
## A game on the local network. It exists only while one is being played: alone, Net.me is null and nothing in here runs.
## The host is number 1. Everybody is connected to the host, which passes on what the others send each other.
signal joined(id: int)
signal left(id: int)
signal lost(why: String)
signal told(from: int, what: String, args: Array)

const PORT := 24199
const MOST := 4
static var me: Net

var mp := SceneMultiplayer.new()
var id := 0
var hosting := false
var ready_ := false
var share: Share
var ledger: Ledger
var finder: LanFinder
var title := ""
var password := ""
var port := PORT
var told_no := Callable()        # whether the host has something against a package: see Ask
var salts := {}
var sworn := false
var names := {}                  # of everybody who has been here, for a last word about them
var nicks := {}                  # number -> Nick, the others
var cards := {}                  # number -> {name, color, look}, everybody
var card := {"name": "Nick", "color": Color(0.95, 0.72, 0.25), "look": 0}
var offset := {}                 # number -> the shortest way a packet took, clock differences included
var rtt := {}
var pinged := 0.0
var newcomers: Array[int] = []
var named := {}                 # parking places the computer in the office has named: told by the host
var world := {}                 # what a joiner has to know before his city is put together
# for tests: every packet that arrives waits this long, and this share of the unreliable ones never arrives
var slow_ms := 0.0
var jitter_ms := 0.0
var loss := 0.0
var late: Array = []             # [when, from, bytes]
var last_at := {}                # number -> when the last reliable one is let through, so that they stay in order
var out_bytes := 0
var in_bytes := 0
var out_n := 0


## Said once the packet has been dealt with: whoever hears it closes the line, and that can't be done while it is being read.
func _lose(text: String) -> void:
	lost.emit.call_deferred(text)


static func on() -> bool:
	return me != null


static func now() -> float:
	return Time.get_ticks_usec() * 0.001


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -20
	mp.root_path = NodePath("/root")
	mp.server_relay = true
	mp.auth_callback = _papers
	mp.auth_timeout = 6.0
	mp.peer_authenticating.connect(_at_the_door)
	mp.peer_authentication_failed.connect(func(who: int) -> void: if who == 1 and not hosting: _lose("turned away"))
	mp.peer_connected.connect(_connected)
	mp.peer_disconnected.connect(_gone)
	mp.connected_to_server.connect(_in)
	mp.connection_failed.connect(func() -> void: _lose("no answer"))
	mp.server_disconnected.connect(func() -> void: _lose("host left"))
	mp.peer_packet.connect(_packet)


static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version"))


## Not alone, and not the one whose garage it is.
static func guest() -> bool:
	return me != null and not me.hosting


# ---------------------------------------------------------------- at the door

func _at_the_door(who: int) -> void:
	if hosting:
		salts[who] = str(randi()) + str(Time.get_ticks_usec())
		mp.send_auth(who, var_to_bytes([salts[who], version()]))


func _papers(who: int, b: PackedByteArray) -> void:
	var a: Variant = bytes_to_var(b)
	if not a is Array or a.is_empty():
		return
	if hosting:
		var no := ""
		if a.size() < 2 or str(a[0]) != version():
			no = "This game is version %s, and yours is %s. Everybody needs the same one" % [version(), str(a[0]).left(12)]
		elif password != "" and str(a[1]) != (password + str(salts.get(who, ""))).sha256_text():
			no = "That is not the password"
		elif cards.size() >= MOST:
			no = "Four are playing already"
		mp.send_auth(who, var_to_bytes([no]))
		if no == "":
			mp.complete_auth(who)
		return
	if a.size() == 2:
		mp.send_auth(1, var_to_bytes([version(), (password + str(a[0])).sha256_text() if password != "" else ""]))
	elif str(a[0]) == "":
		mp.complete_auth(1)
	else:
		sworn = true
		_lose(str(a[0]))


func kick(who: int) -> void:
	tell(who, "bye", ["The host has taken you out of the game"])
	await get_tree().create_timer(0.3, true, false, true).timeout
	if mp.multiplayer_peer and mp.get_peers().has(who):
		mp.disconnect_peer(who)


func host(on_port := PORT) -> int:
	var e := ENetMultiplayerPeer.new()
	port = on_port
	var err := e.create_server(port, MOST, 4) # one more than fits, so that he can be told so
	if err != OK:
		return err
	mp.multiplayer_peer = e
	hosting = true
	id = 1
	_begin()
	return OK


func join(address: String, on_port := PORT) -> int:
	port = on_port
	var e := ENetMultiplayerPeer.new()
	var err := e.create_client(address, port, 4)
	if err != OK:
		return err
	mp.multiplayer_peer = e
	return OK


func _begin() -> void:
	me = self
	ready_ = true
	cards[id] = card
	share = Share.new()
	share.net = self
	add_child(share)
	if hosting:
		finder = LanFinder.new(self)
		add_child(finder)


func _in() -> void:
	id = mp.get_unique_id()
	_begin()


## What a guest has on himself is kept by the host under his name, for when he comes back.
var had := {}
func pockets(now_ := false) -> void:
	if hosting or Save.house.is_empty():
		return
	var d := {}
	for k: String in ["carry", "shots", "wear"]:
		d[k] = Save.house.get(k)
	if now_ or d != had:
		had = d.duplicate(true)
		tell(1, "pockets", [had])


## Once the session is there: from here on, what is changed in Save is everybody's.
func open_books() -> void:
	if ledger:
		ledger.queue_free()
	ledger = Ledger.new()
	ledger.net = self
	if hosting:
		for e: Dictionary in Save.garage + Save.yard:
			Garage.tag(e)
	add_child(ledger)
	add_child(Ask.new())
	var homes := Homes.new()
	homes.net = self
	add_child(homes)
	var bosses := Bosses.new()
	bosses.net = self
	add_child(bosses)
	var kennel := Kennel.new()
	kennel.net = self
	add_child(kennel)
	var holdup := Holdup.new()
	holdup.net = self
	add_child(holdup)
	var wharf := Wharf.new()
	wharf.net = self
	add_child(wharf)
	var bench := Bench.new()
	bench.net = self
	add_child(bench)
	var loads := Loads.new()
	loads.net = self
	add_child(loads)
	var mates := Mates.new()
	mates.net = self
	add_child(mates)
	var below := Below.new()
	below.net = self
	add_child(below)
	var joint := Joint.new()
	joint.net = self
	add_child(joint)
	var law := Law.new()
	law.net = self
	add_child(law)
	for who: int in cards:
		if who != id:
			share.met(who)


func close() -> void:
	if mp.multiplayer_peer:
		mp.multiplayer_peer.close()
	mp.multiplayer_peer = null
	if me == self:
		me = null


func _exit_tree() -> void:
	close()


func _connected(who: int) -> void:
	if not ready_: # a joiner hears of the others at the same moment as of the host
		await get_tree().process_frame
	tell(who, "card", [card])


func _gone(who: int) -> void:
	if share:
		share.left(who)
	if nicks.has(who):
		nicks[who].queue_free()
		nicks.erase(who)
	cards.erase(who)
	offset.erase(who)
	last_at.erase(who)
	late = late.filter(func(e: Array) -> bool: return e[1] != who)
	left.emit(who)


# ---------------------------------------------------------------- sending

## Something that has to arrive, in order. To 0 means everybody else.
func tell(to: int, what: String, args: Array = []) -> void:
	_send(var_to_bytes([what, args]), to, MultiplayerPeer.TRANSFER_MODE_RELIABLE, 1)


## A message that may get lost: the next one says it again.
func fling(to: int, what: String, args: Array = []) -> void:
	_send(var_to_bytes([what, args]), to, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, 3)


## Steady state: what gets lost is replaced by the next one.
func stream(to: int, bytes: PackedByteArray) -> void:
	_send(bytes, to, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, 2)


func _send(b: PackedByteArray, to: int, mode: int, channel: int) -> void:
	if mp.multiplayer_peer == null or mp.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var head := PackedByteArray([1 if mode == MultiplayerPeer.TRANSFER_MODE_RELIABLE else 2 if channel == 3 else 0])
	head.append_array(b)
	out_bytes += head.size() * (maxi(1, mp.get_peers().size()) if to == 0 else 1)
	out_n += 1
	if to != 0 and not mp.get_peers().has(to):
		return
	mp.send_bytes(head, to, mode, channel)


# ---------------------------------------------------------------- receiving

func _packet(from: int, b: PackedByteArray) -> void:
	in_bytes += b.size()
	if slow_ms <= 0.0 and loss <= 0.0:
		_open(from, b)
		return
	var sure := b[0] == 1
	var at := now() + slow_ms + randf() * jitter_ms
	if randf() < loss:
		if not sure:
			return
		at += slow_ms * 2.0 + 30.0 # sent again after the answer stays out
	if sure:
		at = maxf(at, float(last_at.get(from, 0.0)))
		last_at[from] = at
	late.append([at, from, b])


func _open(from: int, b: PackedByteArray) -> void:
	if b[0] == 0:
		if share:
			share.hear(from, b)
		return
	var m: Variant = bytes_to_var(b.slice(1))
	if not (m is Array and m.size() == 2 and m[0] is String and m[1] is Array):
		return
	match m[0]:
		"ping":
			tell(from, "pong", m[1])
		"pong":
			var t := now() - float(m[1][0])
			rtt[from] = t if not rtt.has(from) else lerpf(rtt[from], t, 0.2)
		"look":
			cards[from] = m[1][0]
			if nicks.has(from):
				nicks[from].dress(m[1][0])
		"card":
			cards[from] = m[1][0]
			names[from] = str(m[1][0].get("name", "Nick"))
			joined.emit(from)
			if hosting:
				newcomers.append(from)
			if share:
				share.met(from)
		"hello":
			world = m[1][0]
			named = world.named
			told.emit(from, "hello", m[1])
		"took":
			if Game.world and Game.world.traffic:
				Game.world.traffic.took_there(m[1][0], m[1][1], m[1][2])
		"package", "booked", "refused", "ledger":
			if ledger:
				ledger.hear(from, m[0], m[1])
		"pockets":
			if hosting and names.has(from):
				if not Save.house.has("mates"):
					Save.house.mates = {}
				Save.house.mates[names[from]] = m[1][0]
				Save.keep()
		"ask", "answer":
			if Ask.me:
				Ask.me.hear(from, m[0], m[1])
		"bye":
			if from == 1:
				_lose(str(m[1][0]))
		_:
			if share:
				share.told(from, m[0], m[1])
			told.emit(from, m[0], m[1])


## What stands at a parking place.
func parked(k: Vector2i, i: int, r: RandomNumberGenerator, longest: float) -> String:
	if named.has([k, i]):
		return named[[k, i]]
	var kind := "sedan"
	for n in 14:
		kind = Traffic._draw_kind(Traffic.PARKED, r)
		if not Mat.car_data.has(kind) or Mat.car_data[kind].length <= longest:
			break
	return kind


## Which parked cars have been taken, how often, and how long ago.
func _took() -> Array:
	var t := Game.world.traffic
	return t.taken.keys().map(func(s: Array) -> Array: return [s[0], s[1], t.taken[s].n, Time.get_ticks_msec() * 0.001 - float(t.taken[s].at)])


func _greet() -> void:
	if newcomers.is_empty() or Game.world == null or Game.world.mission == null or ledger == null:
		return
	for who in newcomers:
		tell(who, "hello", [{"salt": Game.world.traffic.salt, "bikes": BikeSpots.me.salt if BikeSpots.me else 7, "signal": Game.world.city.signal_time, "named": named, "took": _took(), "save": ledger.state() if ledger else {}, "mates": Save.house.get("mates", {}).get(str(cards.get(who, {}).get("name", "")), {}), "rules": Lobby.me.rules() if Lobby.me else []}])
	newcomers.clear()


## What the clock of somebody else shows at this moment, as far as can be told from here.
## One clock for everybody, in milliseconds: the host's.
static func common() -> float:
	return now() if me == null or me.hosting else me.clock_of(1)


func clock_of(who: int) -> float:
	return now() - float(offset.get(who, 0.0)) + float(rtt.get(who, 0.0)) * 0.5


func heard_clock(who: int, sent: float) -> void:
	var d := now() - sent
	offset[who] = d if not offset.has(who) else minf(d, float(offset[who]) + 0.02) # creeps up, in case a clock runs differently


func _physics_process(_dt: float) -> void:
	if mp.multiplayer_peer == null:
		return
	mp.poll()
	var t := now()
	if not late.is_empty():
		var due := late.filter(func(e: Array) -> bool: return e[0] <= t)
		if not due.is_empty():
			late = late.filter(func(e: Array) -> bool: return e[0] > t)
			due.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
			for e: Array in due:
				_open(e[1], e[2])
	_greet()
	if ready_ and t - pinged > 500.0:
		pinged = t
		if ledger:
			pockets()
		for p in mp.get_peers():
			tell(p, "ping", [t])
