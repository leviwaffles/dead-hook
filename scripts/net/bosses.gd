class_name Bosses extends Node
## Danny has up to four bosses now, and every one of them is Nick. What he thinks of that. He says it on the PC that has him, and whoever stands
## near hears it, like everything else that is said out loud (see hear).
const LINES := {
	"taken": ["I'm with the other boss tonight. The other Nick.", "Nick got me first. Not you. The other Nick.", "There's one of me and four of Nick. You do the math, boss.", "I can't. I said yes to Nick. No, not that one."],
	"wait": ["I'll do that next. Nick asked first. The other one.", "There's a list now. You're on it. You're all on it.", "I wrote it down. Nick wants this. Nick wants that.", "You just told me the opposite. Was that you?"],
	"two": ["Good evening, Nick. Nick.", "My mother asks who I work for. I say Nick. She says, which one?", "When somebody yells Nick, I don't even turn around any more.", "I got one birthday card for all of you. It says Nick.", "Which one of you pays me? I'm asking for a friend. The friend is me.", "You should wear numbers. Like horses.", "Somebody took the last coffee. It was Nick. That doesn't help.", "Two of you asked me for the same thing. I did it once."],
	"many": ["You're all named Nick. Who told your mothers that was fine?", "I put out another chair. Now I'm out of chairs.", "Too many Nicks. I counted twice. I'm not even drunk.", "The dog likes one of you best. I'm not saying which one."],
	"raid": ["Nick's at the gate! Nick's on the stairs! Somebody be specific!", "Stay behind me, Nick! All of you, stay behind me, Nick!"],
	"new": ["Another one. Hello, Nick.", "You look different. Oh. You are different."],
	"go": ["Tell Nick I went with Nick.", "All right, Nick. Don't tell Nick."],
	"back": ["I'm back, Nick. Nick says hello.", "Nick drives worse than you. Don't tell Nick."],
	"down": ["Nick's down! The other one! No, the other other one!", "Somebody help Nick! Not you, Nick, you're fine!"],
}
static var me: Bosses
var net: Net
var used := {}
var wait := 40.0                 # until he has something to say about it again
var beat := 0.0
var met := {}                    # whom he has said hello to
var raid := false
var downs := {}
var quiet := false               # heard from somebody else: not told on


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


func _ready() -> void:
	net.told.connect(_told)
	net.left.connect(func(who: int) -> void: met.erase(who); downs.erase(who))


func _him() -> Npc:
	var h := Helper.me
	if h == null or not Helper.hired() or not is_instance_valid(h.man) or h.man.ghost or h.man.state == Npc.S.DOWN:
		return null
	return h.man


## One he hasn't said yet, or not for the longest time.
func say(what: String, least := 25.0) -> void:
	var n := _him()
	if n == null or Net.me == null:
		return
	var left_: Array = LINES[what].filter(func(t: String) -> bool: return not used.has(t))
	if left_.is_empty():
		for t: String in LINES[what]:
			used.erase(t)
		left_ = LINES[what]
	var t: String = left_.pick_random()
	used[t] = true
	wait = least + randf() * 30.0
	Game.shout(n, t, 2.8)


func _process(dt: float) -> void:
	wait -= dt
	beat -= dt
	if beat > 0.0:
		return
	beat = 0.5
	var n := _him()
	if n == null or Game.world == null or Game.world.player == null:
		return
	var here: Array = []
	if n.global_position.distance_to(Game.player_pos()) < 9.0:
		here.append(net.id)
	for k: Nick in net.nicks.values():
		if k.buf.is_empty():
			continue
		var gap := k.where().distance_to(n.global_position)
		if k.down != downs.get(k.id, false):
			downs[k.id] = k.down
			if k.down and gap < 25.0:
				say("down", 40.0)
				return
		if gap < 9.0:
			here.append(k.id)
	var now: bool = Hideout.me != null and Hideout.me.guests != null and Hideout.me.guests.raid > 0.0
	if now != raid:
		raid = now
		if raid and net.nicks.size() > 0:
			say("raid", 40.0)
			return
	if raid or here.is_empty():
		return
	for who: int in here:
		if not met.has(who):
			met[who] = true
			if met.size() > 1 and who != net.id:
				say("new", 40.0)
				return
	if wait <= 0.0 and here.size() >= 2:
		say("two" if here.size() == 2 else ["two", "many", "many"].pick_random(), 80.0)


# ---------------------------------------------------------------- what is said out loud

## Told to whoever is close enough to hear it. Called for every line somebody in the street says here.
func loud(n: Npc, text: String, seconds: float, who: String) -> void:
	if quiet or n == null or not n.has_meta("ent") or n.ghost:
		return
	for k: Nick in net.nicks.values():
		if not k.buf.is_empty() and k.where().distance_to(n.global_position) < 26.0:
			net.tell(k.id, "line", [int(n.get_meta("ent")), text, seconds, who])


func _told(_from: int, what: String, a: Array) -> void:
	if what != "line" or net.share == null:
		return
	var e: Ent = net.share.ents.get(a[0])
	var n: Npc = e.node as Npc if e and is_instance_valid(e.node) and not e.car else null
	if n and n.global_position.distance_to(Game.player_pos()) < 30.0:
		quiet = true
		Game.shout(n, str(a[1]).left(200), clampf(float(a[2]), 0.5, 8.0), str(a[3]).left(24))
		quiet = false
