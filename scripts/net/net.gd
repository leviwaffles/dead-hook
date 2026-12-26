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


static func on() -> bool:
	return me != null


static func now() -> float:
	return Time.get_ticks_usec() * 0.001


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -20
	mp.root_path = NodePath("/root")
	mp.server_relay = true
	mp.peer_connected.connect(_connected)
	mp.peer_disconnected.connect(_gone)
	mp.connected_to_server.connect(_in)
	mp.connection_failed.connect(func() -> void: lost.emit("no answer"))
	mp.server_disconnected.connect(func() -> void: lost.emit("host left"))
	mp.peer_packet.connect(_packet)


func host(port := PORT) -> int:
	var e := ENetMultiplayerPeer.new()
	var err := e.create_server(port, MOST - 1, 4)
	if err != OK:
		return err
	mp.multiplayer_peer = e
	hosting = true
	id = 1
	_begin()
	return OK


func join(address: String, port := PORT) -> int:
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


func _in() -> void:
	id = mp.get_unique_id()
	_begin()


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


## Steady state: what gets lost is replaced by the next one.
func stream(to: int, bytes: PackedByteArray) -> void:
	_send(bytes, to, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE, 2)


func _send(b: PackedByteArray, to: int, mode: int, channel: int) -> void:
	if mp.multiplayer_peer == null or mp.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var head := PackedByteArray([1 if mode == MultiplayerPeer.TRANSFER_MODE_RELIABLE else 0])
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
		"card":
			cards[from] = m[1][0]
			joined.emit(from)
			if hosting:
				newcomers.append(from)
			if share:
				share.met(from)
		"hello":
			world = m[1][0]
			named = world.named
			told.emit(from, "hello", m[1])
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


func _greet() -> void:
	if newcomers.is_empty() or Game.world == null or Game.world.mission == null:
		return
	for who in newcomers:
		tell(who, "hello", [{"salt": Game.world.traffic.salt, "bikes": BikeSpots.me.salt if BikeSpots.me else 7, "signal": Game.world.city.signal_time, "named": named}])
	newcomers.clear()


## What the clock of somebody else shows at this moment, as far as can be told from here.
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
		for p in mp.get_peers():
			tell(p, "ping", [t])
