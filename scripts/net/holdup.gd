class_name Holdup extends Node
## A store held up by several. It is worked out on the PC of whoever began; the others in there see the same drawers, the same people and the
## same locked door, and what they do counts. When he walks out first, one of those still inside goes on with it.
static var me: Holdup
var net: Net
var on := {}                     # who runs one: number -> how it stands


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	net.told.connect(_told)
	net.left.connect(_left)


## Coming into a store that is being held up: in on it from the first step.
func _physics_process(_dt: float) -> void:
	if on.is_empty() or Rooms.me == null or Rooms.me.here == "" or Rooms.me.job != null or Rooms.me.people.is_empty():
		return
	var p := Game.world.player if Game.world else null
	if p == null or p.car or Rooms.me.inside(p.global_position) != Rooms.me.here:
		return
	for who: int in on:
		var s: Dictionary = on[who]
		if s.id == Rooms.me.here and Net.now() - float(s.heard) < 4000.0:
			Rooms.me.job = Robbery.new(Rooms.me, who)
			Rooms.me.job.wear(s)
			net.tell(who, "rob do", ["in", []])
			Game.notice.emit("%s is holding this place up" % Lobby.me.name_of(who))
			return


func _left(who: int) -> void:
	on.erase(who)
	var j: Robbery = Rooms.me.job if Rooms.me else null
	if j:
		j.gone_away(who)


func _told(from: int, what: String, a: Array) -> void:
	if what not in ["rob", "rob over", "rob do", "rob lead", "room run"] or Rooms.me == null:
		return
	var j: Robbery = Rooms.me.job
	match what:
		"rob":
			var s: Dictionary = a[0]
			s.heard = Net.now()
			on[from] = s
			if j and j.id == s.id:
				if j.lead == 0 and from < net.id: # both at the same moment
					j.lead = from
				if j.lead == from:
					j.wear(s)
		"rob over":
			on.erase(from)
		"rob do":
			if j and j.lead == 0:
				j.helped(from, a[0], a[1])
		"rob lead":
			if j and j.lead == from:
				on.erase(from)
				j.take_over(a[0])
		"room run": # somebody has frightened everybody out of a store
			if Rooms.me.here == a[0] and not Rooms.me.upset and j == null:
				Rooms.me.hush = true
				Rooms.me.panic()
				Rooms.me.hush = false
