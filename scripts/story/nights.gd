class_name Nights
## The story as data: forty-five nights in four chapters, each night a list of steps that Mission plays in order. The nights themselves are in
## ChapterOne to ChapterFour.
## Places are given as a block (x, z) plus an offset from its centre. The kerb lanes run at z = +-35.25, street centres at +-40.
const DEBTS := [["Sal", 36000, 1, 10], ["Costa", 55000, 14, 24]] # to whom, how much, and the nights that pay it off
const CHAPTERS := [["Sal", 1, 10], ["Costa", 11, 25], ["The long tow", 26, 40], ["One more call", 41, 45]]
const PAID_UP := [10, 24, 40]                 # the nights that end with it
const CASH_FROM := 26                         # from here on a night pays into the player's own pocket, the first time
const KERB_Z := 35.25


static func at(cx: int, cz: int, x: float, z: float) -> Vector3:
	return City.cell_pos(Vector2i(cx, cz)) + Vector3(x, 0, z)


## A car standing at the kerb of a block. side 1 is its south street, -1 its north street.
static func kerb(kind: String, cx: int, cz: int, x: float, side: int, color: Color, opts := {}) -> Dictionary:
	return {"kind": kind, "at": Transform3D(Basis(Vector3.UP, PI * 0.5 * side), at(cx, cz, x, side * KERB_Z) + Vector3.UP * 0.05), "color": color, "opts": opts}


static func count() -> int:
	return LIST.size()


## The debt that counts before a night starts: [to whom, how much is left, how much it was]. Nothing left means nobody is owed.
static func debt(night: int) -> Array:
	var d: Array = DEBTS[0] if night <= 13 else DEBTS[1]
	var left: int = d[1]
	for i in range(int(d[2]) - 1, mini(night - 1, int(d[3]))):
		left -= LIST[i].pay
	return [d[0], maxi(0, left), d[1]]


static func owed(night: int) -> int:
	return debt(night)[1]


## One line about it, for the menus.
static func owed_text(night: int) -> String:
	var d := debt(night)
	return "$%s of $%s still to pay %s" % [Style.money(d[1]), Style.money(d[2]), d[0]] if d[1] > 0 else "Paid in full"


static func chapter(night: int) -> Array:
	for c: Array in CHAPTERS:
		if night <= c[2]:
			return c
	return CHAPTERS[-1]


static func _of(night: int) -> GDScript:
	return ChapterOne if night <= 10 else ChapterTwo if night <= 25 else ChapterThree if night <= 40 else ChapterFour


static func cars(night: int) -> Dictionary:
	return _of(night).cars(night)


static func steps(night: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.assign(_of(night).steps(night))
	return out


## Who is in a night besides the player: name -> {look, role, at or in: [car, where], out: already out cold}.
static func people(night: int) -> Dictionary:
	return _of(night).people(night) if night > 0 else {}


## What there is to carry: name -> {id, n, at or in: [car, where], name, tint}.
static func goods(night: int) -> Dictionary:
	return _of(night).goods(night) if night > 0 else {}


## Police checkpoints: [block x, block z, offset, way, options].
static func checks(night: int) -> Array:
	return _of(night).checks(night) if night > 0 else []


const LIST: Array[Dictionary] = [
	{"title": "Collateral", "pay": 4500, "weather": "rain", "card": "Danny owes thirty-six thousand dollars.", "over": "Same phone. Tomorrow night."},
	{"title": "Repossession", "pay": 2500, "weather": "drizzle", "card": "Finally, something you have a license for.", "over": "The man in the bathrobe took down your plate."},
	{"title": "Clean Delivery", "pay": 3500, "weather": "after", "card": "Not a scratch. Not a minute late.", "over": "Nobody asked what was in the trunk. You didn't either."},
	{"title": "Collections", "pay": 3000, "weather": "fog", "card": "Three men, one envelope.", "over": "Your knuckles will close up by Thursday."},
	{"title": "Tail Lights", "pay": 2000, "weather": "overcast", "card": "Follow the little car. Don't get close.", "over": "Danny didn't see you. You wish you hadn't seen him."},
	{"title": "Cash on Delivery", "pay": 4500, "weather": "storm", "card": "Two hundred stereos in a truck that won't do fifty.", "over": "Costa knows somebody took his truck."},
	{"title": "Shopping List", "pay": 5000, "weather": "drizzle", "card": "A buyer in Jersey, a boat at six.", "over": "Three cars, one boat. Nobody waved.", "lend": true},
	{"title": "The Bagman", "pay": 4000, "weather": "fog", "card": "He carries Costa's book. He drives like he stole it.", "over": "The debt in the book has a line through it. Dated March."},
	{"title": "Blue and White", "pay": 7000, "weather": "storm", "card": "Last one, Sal says. He means it this time.", "over": "Paid in full. Sal says there's interest."},
	{"title": "Dead Hook", "pay": 0, "weather": "rain", "card": "Danny calls. He never calls.", "over": "Paid in full."},
	{"title": "Interest", "pay": 0, "weather": "drizzle", "card": "Danny's first day. He brought his own pencil.", "over": "Costa would like his book back. He asked nicely."},
	{"title": "Evidence", "pay": 0, "weather": "fog", "card": "Box seven, one, four, one.", "over": "You stole it from the police. That part was easy.", "lend": true},
	{"title": "The Price", "pay": 0, "weather": "storm", "card": "Every corner has a flashlight on it.", "over": "Somebody read it. Fifty-five thousand dollars."},
	{"title": "Dead Weight", "pay": 3000, "weather": "fog", "card": "A large trunk. People appreciate the room.", "over": "He got out at Bayard and thanked you. That was the worst part."},
	{"title": "Cash Machine", "pay": 3500, "weather": "rain", "card": "It won't fit in the truck.", "over": "There's a groove in the street from Harlan to your door."},
	{"title": "Total Loss", "pay": 4000, "weather": "drizzle", "card": "A dentist, a roadster and a very bad road.", "over": "The form said accident. The form was happy."},
	{"title": "Moving Day", "pay": 4000, "weather": "overcast", "card": "Thirteen crates. The manager's back at three.", "over": "Accordions. All of them."},
	{"title": "Courtesy Tow", "pay": 4500, "weather": "after", "card": "Danny had an idea.", "over": "You have a court date. So does the judge's car."},
	{"title": "Lights Out", "pay": 5000, "weather": "storm", "card": "It's her ninetieth. Don't brake hard.", "over": "She says it leans."},
	{"title": "Spare Parts", "pay": 5000, "weather": "rain", "card": "Three cars by sunrise. Then none.", "over": "There was one piece left over. There's always one."},
	{"title": "Shell Game", "pay": 5500, "weather": "fog", "card": "Three black town cars. One of them did it.", "over": "They're still sitting on the wrong one."},
	{"title": "The Regulars", "pay": 6000, "weather": "drizzle", "card": "Five shops. You eat at one of them.", "over": "The usual, from now on, is on you."},
	{"title": "Perishable", "pay": 7000, "weather": "storm", "card": "Cigarettes. He said cigarettes.", "over": "There will be soup.", "lend": true},
	{"title": "Paid Up", "pay": 7500, "weather": "fog", "card": "Danny hasn't come to work.", "over": "Paid in full. He has his own coat hook."},
	{"title": "March the Ninth", "pay": 0, "weather": "storm", "card": "He's the one who told him. Not like that. Exactly like that.", "over": "Nobody owes anybody. Nobody believes it."},
	{"title": "House Call", "pay": 600, "weather": "rain", "card": "They know the way. They've parked here.", "over": "Returned to sender."},
	{"title": "Visiting Hours", "pay": 700, "weather": "overcast", "card": "Eight cars, one ledger, and Sal on the line.", "over": "It was never a loose jack."},
	{"title": "Passenger Side", "pay": 800, "weather": "fog", "card": "She gets sick. Drive accordingly.", "over": "She held on to her lunch. She held on to everything."},
	{"title": "Keep It Running", "pay": 900, "weather": "rain", "card": "Three amateurs and a green door.", "over": "One of them was a dentist. It shows."},
	{"title": "Trash Night", "pay": 1000, "weather": "drizzle", "card": "He puts it out at the curb.", "over": "Sixty-two thousand dollars, and a chicken."},
	{"title": "Last Stop", "pay": 1100, "weather": "after", "card": "Eleven men, no driver.", "over": "One of them asked for a transfer."},
	{"title": "The Purse", "pay": 1200, "weather": "storm", "card": "Three markers, three men, one pair of hands.", "over": "He couldn't read the rules."},
	{"title": "Pink Slips", "pay": 1300, "weather": "after", "card": "He'll race anybody. He won't pay anybody.", "over": "It's the thought.", "lend": true},
	{"title": "Hard Money", "pay": 1500, "weather": "rain", "card": "Seven tons, two men, two hundred envelopes.", "over": "No payroll, no army."},
	{"title": "Standing Room", "pay": 1500, "weather": "drizzle", "card": "Five seats, six people.", "over": "Whose foot was it?", "house": true},
	{"title": "Special Delivery", "pay": 1700, "weather": "storm", "card": "It comes with something in the trunk.", "over": "He was in the wall."},
	{"title": "Every Bridge", "pay": 1800, "weather": "fog", "card": "They have your picture. It's a bad picture.", "over": "He only went for coffee."},
	{"title": "Carry", "pay": 2000, "weather": "rain", "card": "You carried him before. He was nine.", "over": "Two ribs and a lump."},
	{"title": "The Long Tow", "pay": 2500, "weather": "storm", "card": "The one in the middle.", "over": "He always thought he was in the middle.", "lend": true},
	{"title": "Closing Time", "pay": 3000, "weather": "rain", "card": "One last car.", "over": "It rang for a while. Then it stopped."},
	{"title": "One More Call", "pay": 2000, "weather": "after", "card": "It rang again. This time he picked it up.", "over": "Three guards. Nobody ever counts the manager."},
	{"title": "Blue Suit", "pay": 2200, "weather": "drizzle", "card": "The alarm plans are in a drawer. The drawer is in the 7th Precinct.", "over": "He told you about both knees."},
	{"title": "High Street", "pay": 2400, "weather": "fog", "card": "Over the roofs. Danny is fine with heights.", "over": "Danny is not fine with heights."},
	{"title": "Slow Boat", "pay": 2500, "weather": "storm", "card": "One container, no questions. Well, two questions.", "over": "The Dorothea sails on Friday. She isn't in a hurry."},
	{"title": "The Big Tow", "pay": 5000, "weather": "rain", "card": "Twelve bags, three ways in, one truck.", "over": "Still ringing.", "house": true},
]
