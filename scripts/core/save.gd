class_name Save
## Progress between sittings: how far the story has got, and the cash made in Free Roam. Kept in user://progress.cfg.
const PATH := "user://progress.cfg"
static var reached := 1      # highest night unlocked; one past the last means the story is finished
static var cash := 0
static var read := false


static func _test() -> bool:
	return Settings.user_args.has("test")


static func fetch() -> void:
	if read:
		return
	read = true
	var c := ConfigFile.new()
	if not _test() and c.load(PATH) == OK:
		reached = clampi(int(c.get_value("story", "reached", 1)), 1, Nights.count() + 1)
		cash = maxi(0, int(c.get_value("roam", "cash", 0)))


static func keep() -> void:
	if _test():
		return
	var c := ConfigFile.new()
	c.set_value("story", "reached", reached)
	c.set_value("roam", "cash", cash)
	c.save(PATH)


static func night_done(night: int) -> void:
	reached = maxi(reached, night + 1)
	keep()


static func earn(amount: int) -> void:
	cash = maxi(0, cash + amount)
	keep()
