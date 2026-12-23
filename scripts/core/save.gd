class_name Save
## Progress between sittings: how far the story has got, and the cash made in Free Roam. Kept in user://progress.cfg.
const PATH := "user://progress.cfg"
static var reached := 1      # highest night unlocked; one past the last means the story is finished
static var cash := 0
static var truck := {}       # upgrades paid for: engine, winch, armor, ram, each 0 to 3, and the snatch hook, 0 or 1
static var garage: Array = [] # cars kept in the yard: kind, color, opts, hp
static var yard: Array = []   # cars left standing in the tow yard: kind, color, opts, hp, at, yaw, paid
static var known := 0.0      # how well the city knows the tow truck, 0 to 1
static var beaten := 0       # how many of Costa's crews have come off worst
static var read := false


static func _test() -> bool:
	return Settings.user_args.has("test") and not Settings.user_args.has("savefile")


static func _path() -> String: # tests may name a file of their own, never the player's
	return "user://%s.cfg" % Settings.user_args.savefile if Settings.user_args.has("savefile") else PATH


static func fetch() -> void:
	if read:
		return
	read = true
	var c := ConfigFile.new()
	if not _test() and c.load(_path()) == OK:
		reached = clampi(int(c.get_value("story", "reached", 1)), 1, Nights.count() + 1)
		cash = maxi(0, int(c.get_value("roam", "cash", 0)))
		truck = c.get_value("roam", "truck", {})
		garage = c.get_value("roam", "garage", []).filter(func(e: Variant) -> bool: return e is Dictionary and CarSpecs.ALL.has(e.get("kind", "")))
		yard = c.get_value("roam", "yard", []).filter(func(e: Variant) -> bool: return e is Dictionary and CarSpecs.ALL.has(e.get("kind", "")) and e.get("at") is Vector3)
		known = clampf(float(c.get_value("city", "known", 0.0)), 0.0, 1.0)
		beaten = int(c.get_value("city", "beaten", 0))


static func keep() -> void:
	if _test():
		return
	var c := ConfigFile.new()
	c.set_value("story", "reached", reached)
	c.set_value("roam", "cash", cash)
	c.set_value("roam", "truck", truck)
	c.set_value("roam", "garage", garage)
	c.set_value("roam", "yard", yard)
	c.set_value("city", "known", known)
	c.set_value("city", "beaten", beaten)
	c.save(_path())


static func night_done(night: int) -> void:
	reached = maxi(reached, night + 1)
	keep()


static func earn(amount: int) -> void:
	cash = maxi(0, cash + amount)
	keep()
