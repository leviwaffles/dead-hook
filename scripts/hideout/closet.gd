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
	"navy": {"name": "Navy hood", "model": "hood", "opts": {"tint": Color(0.10, 0.14, 0.26)}, "price": 55, "seen": "a blue hood"},
	"maroon": {"name": "Maroon hood, college nobody went to", "model": "hood", "opts": {"tint": Color(0.30, 0.08, 0.10)}, "price": 55, "seen": "a dark red hood"},
	"tan": {"name": "Tan hood", "model": "hood", "opts": {"tint": Color(0.52, 0.42, 0.28)}, "price": 50, "seen": "a tan hood"},
	"bomber": {"name": "Hooded jacket", "model": "jacket", "opts": {}, "price": 150, "seen": "a hooded jacket"},
	"bomber2": {"name": "Hooded jacket, dark red", "model": "jacket", "opts": {"tint": Color(0.62, 0.26, 0.22)}, "price": 170, "seen": "a dark red jacket"},
	"denim2": {"name": "Black denim", "model": "denim", "opts": {"tint": Color(0.34, 0.34, 0.38)}, "price": 130, "seen": "black denim"},
	"dock": {"name": "Denim and a watch cap", "model": "denim", "opts": {"beanie": true, "cloth": Color(0.05, 0.07, 0.10)}, "price": 135, "seen": "denim and a wool cap"},
	"brown2": {"name": "Black leather jacket", "model": "brown", "opts": {"tint": Color(0.36, 0.34, 0.34)}, "price": 220, "seen": "a black leather jacket"},
	"long": {"name": "Leather and a red cap", "model": "brown", "opts": {"beanie": true, "cloth": Color(0.26, 0.04, 0.03)}, "price": 195, "seen": "a leather jacket and a red cap"},
	"camel": {"name": "Long coat, tweed", "model": "coat", "opts": {"tint": Color(1.0, 0.82, 0.58)}, "price": 290, "seen": "a tweed coat"},
	"night": {"name": "Long coat, black", "model": "coat", "opts": {"tint": Color(0.40, 0.40, 0.44)}, "price": 290, "seen": "a long black coat"},
	"capped": {"name": "Long coat and a wool cap", "model": "coat", "opts": {"beanie": true, "cloth": Color(0.10, 0.10, 0.11)}, "price": 275, "seen": "a long coat and a cap"},
	"crew": {"name": "Work shirt and a cap, washed out", "model": "worker", "opts": {"tint": Color(0.55, 0.57, 0.62)}, "price": 120, "seen": "a pale work shirt and a cap"},
	"moss": {"name": "Army surplus and a cap", "model": "hood", "opts": {"tint": Color(0.22, 0.26, 0.15), "beanie": true, "cloth": Color(0.08, 0.10, 0.05)}, "price": 100, "seen": "an army jacket and a cap"},
	"uniform": {"name": "Police uniform, somebody else's", "model": "cop", "opts": {}, "price": 0, "seen": "a police uniform", "found": true},
}


static func wear() -> String:
	var q: String = Hideout.data().wear
	return q if OUTFITS.has(q) else "work"


## The story knows him in his work clothes.
static func dress(p: Player, roam: bool) -> void:
	var o: Dictionary = OUTFITS[wear() if roam else "work"]
	p.dress(o.model, o.opts)


## What a store has on the rack.
static func sold() -> Array:
	return OUTFITS.keys().filter(func(q: String) -> bool: return not OUTFITS[q].has("found"))


## How well the police know what he has on now, 0 to 1.
static func burnt() -> float:
	return clampf(float(Hideout.data().seen_in.get(wear(), 0.0)), 0.0, 1.0)


static func seen(by := 0.12) -> void:
	var d := Hideout.data()
	d.seen_in[wear()] = minf(1.0, float(d.seen_in.get(wear(), 0.0)) + by * (0.6 if Goods.has("scarf") else 1.0))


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
	if not Badge.owned():
		rows.append(["A police uniform isn't sold anywhere. The 7th Precinct has its laundry done in the yard behind it", null])
	Hideout.page("Closet", "You have on: %s. Dry Goods & Workwear sells more: same block as the garage, on the far side, next to the Blue Comet Diner" % str(OUTFITS[wear()].name).to_lower(), rows)


static func put_on(q: String) -> void:
	Hideout.data().wear = q
	dress(Game.world.player, true)
	if Net.me:
		Lobby.me.wear()
	if Game.wanted > 0 and not Game.world.police.sees_player:
		Game.set_wanted(0)
	Save.keep()
	if Game.mode == Game.Mode.PAUSE:
		page()


static func buy(q: String) -> bool:
	var d := Hideout.data()
	if q in d.clothes or OUTFITS[q].has("found") or Save.cash < int(OUTFITS[q].price):
		return false
	d.clothes.append(q)
	Save.earn(-int(OUTFITS[q].price), "Clothes: %s" % str(OUTFITS[q].name).to_lower())
	return true
