class_name Closet
## What Nick wears in Free Roam. Witnesses remember the clothes, not the man, so a change of clothes is worth something.
const OUTFITS := {
	"work": {"name": "Work clothes", "model": "hood", "opts": {"tint": Color(0.30, 0.31, 0.36)}, "price": 0, "seen": "a gray hood"},
	"black": {"name": "The other hood, black", "model": "hood", "opts": {"tint": Color(0.13, 0.13, 0.14)}, "price": 60, "seen": "a black hood"},
	"green": {"name": "Army surplus", "model": "hood", "opts": {"tint": Color(0.24, 0.29, 0.17)}, "price": 90, "seen": "an army jacket"},
	"denim": {"name": "Denim jacket", "model": "denim", "opts": {}, "price": 120, "seen": "a denim jacket"},
	"brown": {"name": "Brown leather jacket", "model": "brown", "opts": {}, "price": 180, "seen": "a brown jacket"},
	"coat": {"name": "Long coat, nearly new", "model": "coat", "opts": {}, "price": 260, "seen": "a long coat"},
	"yellow": {"name": "Road crew overalls", "model": "worker", "opts": {}, "price": 140, "seen": "work overalls"},
}


static func wear() -> String:
	var q: String = Hideout.data().wear
	return q if OUTFITS.has(q) else "work"


## The story knows him in his work clothes.
static func dress(p: Player, roam: bool) -> void:
	var o: Dictionary = OUTFITS[wear() if roam else "work"]
	p.dress(o.model, o.opts)


## How well the police know what he has on now, 0 to 1.
static func burnt() -> float:
	return clampf(float(Hideout.data().seen_in.get(wear(), 0.0)), 0.0, 1.0)


static func seen(by := 0.12) -> void:
	var d := Hideout.data()
	d.seen_in[wear()] = minf(1.0, float(d.seen_in.get(wear(), 0.0)) + by)


static func fade(by: float) -> void:
	var d := Hideout.data()
	for q: String in d.seen_in.keys():
		d.seen_in[q] = maxf(0.0, float(d.seen_in[q]) - by)
		if d.seen_in[q] <= 0.0:
			d.seen_in.erase(q)


static func page() -> void:
	var d := Hideout.data()
	var rows := []
	for q: String in d.clothes:
		var o: Dictionary = OUTFITS[q]
		var hot := float(d.seen_in.get(q, 0.0))
		rows.append(["%s%s" % [o.name, ". They are looking for this" if hot > 0.5 else ". Somebody remembers it" if hot > 0.15 else ""], null if q == wear() else put_on.bind(q)])
	Hideout.page("Closet", "You have on: %s. Dry Goods & Workwear sells more: same block as the garage, on the far side, next to the Blue Comet Diner" % str(OUTFITS[wear()].name).to_lower(), rows)


static func put_on(q: String) -> void:
	Hideout.data().wear = q
	dress(Game.world.player, true)
	if Game.wanted > 0 and not Game.world.police.sees_player:
		Game.set_wanted(0)
	Save.keep()
	if Game.mode == Game.Mode.PAUSE:
		page()


static func buy(q: String) -> bool:
	var d := Hideout.data()
	if q in d.clothes or Save.cash < int(OUTFITS[q].price):
		return false
	d.clothes.append(q)
	Save.earn(-int(OUTFITS[q].price))
	return true
