class_name Radio extends Node
## The car radio: three stations that keep playing whether anybody listens or not, so turning the dial back finds the same record further on.
const STATIONS := [
	{"name": "Nite Line 91.7", "tracks": ["nite_0", "nite_1", "nite_2", "nite_3", "nite_4"]},
	{"name": "The Blue Room 88.3", "tracks": ["blue_0", "blue_1", "blue_2", "blue_3", "blue_4"]},
	{"name": "Fuse 104.9", "tracks": ["fuse_0", "fuse_1", "fuse_2", "fuse_3", "fuse_4"]},
]
static var lists: Array = []       # per station: [stream, start in seconds, length], songs and announcers in turn
static var lengths: Array[float] = []
static var skew: Array[float] = [] # where each station was when the game started

var station := 0
var speaker: AudioStreamPlayer3D
var item := -1


static func _announcer(i: int) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	var f := FileAccess.open("res://assets/audio/radio/announcer.txt", FileAccess.READ)
	if f == null:
		return out
	while not f.eof_reached():
		var l := f.get_line()
		if l.begins_with("%d " % i):
			var s := Sfx.line_stream("DJ%d" % i, l.substr(2).strip_edges())
			if s:
				out.append(s)
	return out


static func _build() -> void:
	if not lists.is_empty():
		return
	for i in STATIONS.size():
		var list := []
		var t := 0.0
		var talk := _announcer(i)
		var n := 0
		for name_: String in STATIONS[i].tracks:
			for s: AudioStream in ([talk[n % talk.size()]] if not talk.is_empty() else []) + [Sfx.stream("radio/" + name_)]:
				if s == null:
					continue
				list.append([s, t, s.get_length()])
				t += s.get_length() + 0.25
			n += 1
		lists.append(list)
		lengths.append(t)
		skew.append(randf() * t)


func _init(i: int, car: Node3D) -> void:
	_build()
	station = i
	speaker = AudioStreamPlayer3D.new()
	speaker.bus = "Radio"
	speaker.unit_size = 7.0
	speaker.max_distance = 28.0
	speaker.volume_db = 0.0
	add_child(speaker)
	car.add_child(self)
	_process(0.0)


func _process(_dt: float) -> void:
	if lengths[station] <= 0.0:
		return
	var car := get_parent() as Node3D
	speaker.global_position = car.global_position if car else Vector3.ZERO
	speaker.volume_db = move_toward(speaker.volume_db, -11.0 if Sfx.talking() else 0.0, _dt * 30.0)
	var now := fmod(Time.get_ticks_msec() * 0.001 + skew[station], lengths[station])
	var list: Array = lists[station]
	for i in list.size():
		if now >= list[i][1] and now < list[i][1] + list[i][2]:
			if i != item:
				item = i
				speaker.stream = list[i][0]
				speaker.play(now - list[i][1])
			return
	item = -1
