class_name Save
## Progress between sittings: how far the story has got, and the cash made in Free Roam. Kept in user://progress.cfg.
const PATH := "user://progress.cfg"
static var reached := 1      # highest night unlocked; one past the last means the story is finished
static var cash := 0
static var truck := {}       # upgrades paid for: engine, winch, armor, ram, each 0 to 3, and the snatch hook, 0 or 1
static var garage: Array = [] # cars kept in the yard: kind, color, opts, hp
static var yard: Array = []   # cars left standing in the tow yard: kind, color, opts, hp, at, yaw
static var house := {}         # the warehouse, everything in it, and everything 3.0 brought: see Hideout.FRESH
static var known2 := 0.0     # and the spare one
static var known := 0.0      # how well the city knows the tow truck, 0 to 1
static var beaten := 0       # how many of Costa's crews have come off worst
static var heat := {}         # how hot each kind of work is, 0 to 1
static var blocks := {}       # blocks under protection: "x,z" -> {rate, missed}
static var parts: Array = []  # car parts on the bench: name, worth
static var waiting: Array = [] # owners of towed cars who still have to come to the office
static var armored_rest := 0.0 # seconds until the next armored car
static var last_pay := 0     # what the night that just ended paid into the pocket
static var read := false
static var guest := false     # playing in somebody else's game: his save is his, and this one stays as it is


static func _test() -> bool:
	return Settings.user_args.has("test") and not Settings.user_args.has("savefile")


static func _path() -> String: # tests may name a file of their own, never the player's
	return "user://%s.cfg" % Settings.user_args.savefile if Settings.user_args.has("savefile") else PATH


## Back from somebody else's game: one's own again, read from the start.
static func come_home() -> void:
	guest = false
	read = false
	reached = 1
	cash = 0
	known = 0.0
	known2 = 0.0
	beaten = 0
	armored_rest = 0.0
	last_pay = 0
	truck = {}
	house = {}
	heat = {}
	blocks = {}
	garage = []
	yard = []
	parts = []
	waiting = []
	fetch()


## A copy from before the first game on the network, made once and never written again.
static func put_by() -> void:
	var to := _path().replace(".cfg", "_before_lan.cfg")
	if not _test() and FileAccess.file_exists(_path()) and not FileAccess.file_exists(to):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(_path()), ProjectSettings.globalize_path(to))


## With several playing, 5.0 to 5.1.2 could write a car down a second time when it came back into sight of the host: the very same one, down to
## the dents, with its health rounded. The second one goes.
static func _twins() -> void:
	var had := {}
	var list := garage + yard
	for e: Dictionary in list:
		var o: Dictionary = e.get("opts", {})
		var st: Dictionary = e.get("st", {})
		if not o.has("seed") or st.is_empty():
			continue
		var key := var_to_str([e.kind, o.seed, e.get("color"), st.get("dents")])
		if not had.has(key):
			had[key] = e
		elif float(e.get("hp", 0.0)) == roundf(float(e.get("hp", 0.0))) and absf(float(had[key].get("hp", 0.0)) - float(e.get("hp", 0.0))) <= 0.5 and int(had[key].get("id", 0)) != int(e.get("id", 0)):
			for l: Array in [garage, yard]:
				for i in range(l.size() - 1, -1, -1):
					if is_same(l[i], e):
						l.remove_at(i)


static func fetch() -> void:
	if read:
		return
	read = true
	var c := ConfigFile.new()
	if not FileAccess.file_exists(_path()) and FileAccess.file_exists(_path() + ".new"): # it went dark between the two
		DirAccess.rename_absolute(_path() + ".new", _path())
	if not _test() and c.load(_path()) == OK:
		reached = clampi(int(c.get_value("story", "reached", 1)), 1, Nights.count() + 1)
		cash = maxi(0, int(c.get_value("roam", "cash", 0)))
		truck = c.get_value("roam", "truck", {})
		garage = c.get_value("roam", "garage", []).filter(func(e: Variant) -> bool: return e is Dictionary and CarSpecs.knows(e.get("kind", "")))
		yard = c.get_value("roam", "yard", []).filter(func(e: Variant) -> bool: return e is Dictionary and CarSpecs.knows(e.get("kind", "")) and e.get("at") is Vector3)
		_twins()
		known = clampf(float(c.get_value("city", "known", 0.0)), 0.0, 1.0)
		known2 = clampf(float(c.get_value("city", "known2", 0.0)), 0.0, 1.0)
		beaten = int(c.get_value("city", "beaten", 0))
		heat = c.get_value("crime", "heat", {})
		blocks = c.get_value("crime", "blocks", {})
		parts = c.get_value("crime", "parts", [])
		waiting = c.get_value("crime", "waiting", []).filter(func(e: Variant) -> bool: return e is Dictionary and CrimeScam.SORTS.has(e.get("sort", "")))
		armored_rest = float(c.get_value("crime", "armored_rest", 0.0))
		house = c.get_value("house", "all", {})
		Hideout.data()


static func keep() -> void:
	if _test() or guest:
		return
	var c := ConfigFile.new()
	c.set_value("story", "reached", reached)
	c.set_value("roam", "cash", cash)
	c.set_value("roam", "truck", truck)
	c.set_value("roam", "garage", garage)
	c.set_value("roam", "yard", yard)
	c.set_value("city", "known", known)
	c.set_value("city", "known2", known2)
	c.set_value("city", "beaten", beaten)
	c.set_value("crime", "heat", heat)
	c.set_value("crime", "blocks", blocks)
	c.set_value("crime", "parts", parts)
	c.set_value("crime", "waiting", waiting)
	c.set_value("crime", "armored_rest", armored_rest)
	c.set_value("house", "all", house)
	if c.save(_path() + ".new") == OK: # whole first, and then in the place of the old one: a power cut can't leave half a save
		DirAccess.rename_absolute(_path() + ".new", _path())


static func night_done(night: int) -> void:
	last_pay = 0
	if night == reached and night >= Nights.CASH_FROM: # own money now, and only the first time
		last_pay = Nights.LIST[night - 1].pay
		cash += last_pay
	reached = maxi(reached, night + 1)
	keep()


static func earn(amount: int, why := "") -> void:
	Till.said(amount if amount > 0 else maxi(amount, -cash), why)
	cash = maxi(0, cash + amount)
	keep()
