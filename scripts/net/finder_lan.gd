class_name LanFinder extends Node
## Finds games on the network, and lets a game be found. It asks out loud, and whoever hosts answers. It runs only while the page that
## lists the games is open, or a game is being hosted.
const PORT := 24198
signal changed
var u := PacketPeerUDP.new()
var games := {}                  # "address:port" -> {name, players, most, version, locked, at}
var net: Net                     # set when this is the one that answers
var clock := 0.0


func _init(host: Net = null) -> void:
	net = host
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	u.set_broadcast_enabled(true)
	if net:
		u.bind(PORT)
	else:
		u.bind(0)


func _exit_tree() -> void:
	u.close()


## Every way out of this PC, and this PC itself.
static func ways() -> Array[String]:
	var out: Array[String] = ["255.255.255.255", "127.0.0.1"]
	for a: String in IP.get_local_addresses():
		var q := a.split(".")
		if q.size() == 4 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append("%s.%s.%s.255" % [q[0], q[1], q[2]])
	return out


func _process(dt: float) -> void:
	if net == null:
		clock -= dt
		if clock <= 0.0:
			clock = 1.0
			for a in ways():
				u.set_dest_address(a, PORT)
				u.put_packet("DEADHOOK?".to_utf8_buffer())
			for k: String in games.keys():
				if Net.now() - float(games[k].at) > 4000.0:
					games.erase(k)
					changed.emit()
	while u.get_available_packet_count() > 0:
		var b := u.get_packet()
		var ip := u.get_packet_ip()
		var port := u.get_packet_port()
		if net:
			if b.get_string_from_utf8() == "DEADHOOK?":
				u.set_dest_address(ip, port)
				u.put_packet(("DEADHOOK!" + JSON.stringify({"name": net.title, "players": net.cards.size(), "most": Net.MOST, "version": Net.version(), "port": net.port, "locked": net.password != ""})).to_utf8_buffer())
			continue
		if b.size() > 600:
			continue
		var s := b.get_string_from_utf8()
		if not s.begins_with("DEADHOOK!"):
			continue
		var d: Variant = JSON.parse_string(s.substr(9))
		if not d is Dictionary or not d.has("name") or not d.has("port"):
			continue
		var key := "%s:%d" % [ip, int(d.port)]
		if ip != "127.0.0.1" and games.has("127.0.0.1:%d" % int(d.port)) and games["127.0.0.1:%d" % int(d.port)].name == str(d.name): # this PC, heard twice
			continue
		var was: Dictionary = games.get(key, {})
		var e := {"name": str(d.name).left(32), "players": int(d.get("players", 1)), "most": int(d.get("most", 4)), "version": str(d.get("version", "?")).left(12), "locked": bool(d.get("locked", false)), "ip": ip, "port": int(d.port)}
		var fresh := was.duplicate()
		fresh.erase("at")
		var new_ := fresh != e
		e.at = Net.now()
		games[key] = e
		if new_:
			changed.emit()
