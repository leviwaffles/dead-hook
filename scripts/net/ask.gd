class_name Ask extends Node
## Some things belong too much to the host to be done without him: what is marked "keep", and a lot of money at once.
## He sees a small question, and one key answers it. No answer in 21 seconds is a no.
const TIME := 21.0
static var me: Ask
var open_: Array = []            # {from, text, t, yes}
var asked := {}                  # as a guest: number -> what to do on a yes
var serial := 0
var ok := {}                     # who -> [until when, up to how much]


func _enter_tree() -> void:
	me = self


func _exit_tree() -> void:
	if me == self:
		me = null


## The last word on a package that has come in: nothing to say against it, or a short reason.
static func refuses(from: int, ops: Array) -> String:
	var spent := 0
	for op: Array in ops:
		if op[1] == "add" and op[0] == ["cash"] and op[2] < 0:
			spent -= int(op[2])
	if spent > Lobby.me.ask_from:
		var y: Array = me.ok.get(from, [0.0, 0]) if me else [0.0, 0]
		if Net.now() > y[0] or spent > y[1]:
			return "The host has to agree to that first"
		me.ok.erase(from)
	return ""


## Does it at once when nobody has to be asked, or later when he says yes. True when it was done right away.
static func first(cost: int, text: String, then: Callable, kept := false) -> bool:
	if not Net.guest() or (cost <= Lobby.me.ask_from and not kept):
		then.call()
		return true
	if me == null:
		return false
	me.serial += 1
	me.asked[me.serial] = then
	Net.me.tell(1, "ask", [me.serial, text, cost])
	Game.notice.emit("Asking the host")
	return false


func hear(from: int, what: String, a: Array) -> void:
	if what == "ask" and Net.me.hosting:
		open_.append({"from": from, "no": a[0], "text": str(a[1]).left(120), "cost": int(a[2]), "t": TIME})
		Sfx.ui("ui", -10.0, 1.1)
	elif what == "answer" and from == 1 and asked.has(a[0]):
		var f: Callable = asked[a[0]]
		asked.erase(a[0])
		if a[1]:
			if f.is_valid():
				f.call()
		else:
			Game.notice.emit("The host said no" if a[2] else "The host didn't answer")


func _process(dt: float) -> void:
	if Net.me == null or open_.is_empty():
		return
	var q: Dictionary = open_[0]
	q.t -= dt
	if not Net.me.cards.has(q.from):
		open_.pop_front()
	elif q.t <= 0.0:
		_answer(false, false)
	elif Game.mode == Game.Mode.PLAY and not Controls.muted:
		if Input.is_action_just_pressed("yes"):
			_answer(true, true)
		elif Input.is_action_just_pressed("no"):
			_answer(false, true)


func _answer(yes: bool, by_hand: bool) -> void:
	var q: Dictionary = open_.pop_front()
	if yes:
		ok[q.from] = [Net.now() + 8000.0, q.cost]
	Net.me.tell(q.from, "answer", [q.no, yes, by_hand])


## The question as it stands on the host's screen.
func words() -> String:
	if open_.is_empty():
		return ""
	var q: Dictionary = open_[0]
	return "%s wants to %s.  Y yes, N no  (%d)" % [Lobby.me.name_of(q.from), q.text, ceili(q.t)]
