class_name ChapterFour
## Nights 41 to 45: Nick finally picks up the phone. Costa's money sits in the Mercer Savings Bank and pays for the people who will have him out by
## Monday. Four nights of getting ready, one night of doing it. See Nights for how places and steps are written down.
const PHONE := Vector3(5.6, 0.0, -36.0)       # the street in front of the payphone


static func at(cx: int, cz: int, x: float, z: float) -> Vector3:
	return Nights.at(cx, cz, x, z)


static func kerb(kind: String, cx: int, cz: int, x: float, side: int, color: Color, opts := {}) -> Dictionary:
	return Nights.kerb(kind, cx, cz, x, side, color, opts)


static func cars(night: int) -> Dictionary:
	match night:
		41:
			return {"boss": {"kind": "yacht", "at": Transform3D(Basis(Vector3.UP, PI * 0.5), at(3, 0, -14.0, -41.8) + Vector3.UP * 0.05), "color": Color(0.10, 0.12, 0.10), "opts": {"age": 0.2}, "driver": ["coat", {}]}}
		42:
			return {"mark": kerb("sedan", 4, 0, 8.0, 1, Color(0.62, 0.64, 0.66), {"police": true, "age": 0.15, "color2": Police.BLUE, "open": true})}
		44:
			return {
				"plow": kerb("garbage", 2, 1, 0.0, 1, Color(0.55, 0.30, 0.04), {"age": 0.7}),
				"spare": kerb("euro", -2, 1, 6.0, 1, Color(0.05, 0.06, 0.09), {"age": 0.1, "alarm": true}),
			}
	return {}


static func people(night: int) -> Dictionary:
	var danny := {"look": ["denim", {}], "at": Vector3(14.5, 0.1, -20.5), "yaw": -PI * 0.5}
	match night:
		41, 42, 44: return {"danny": danny}
		43: return {"danny": {"look": ["denim", {}], "at": Bank.at(-12.0, -1.6), "yaw": PI}}
		45: return {
			"danny": {"look": ["denim", {}], "at": Bank.at(14.6, 16.4), "yaw": 0.0},
			"sal": {"look": ["brown", {"tint": Color(0.75, 0.70, 0.62)}], "at": Bank.at(12.0, 11.2), "yaw": PI},
			"ruth": {"look": ["woman2", {}], "at": Vector3(-20.0, 0.05, Waterfront.PAD_Z - 9.0), "yaw": PI, "woman": true}}
	return {}


static func goods(_night: int) -> Dictionary:
	return {}


static func checks(night: int) -> Array:
	match night:
		42: return [[4, 1, Vector3(0, 0, -36), Vector3.RIGHT]]
	return []


static func steps(night: int) -> Array:
	match night:
		41:
			return [
				{"do": "call", "lines": [["NICK", "What."], ["RUTH", "You took your time. I've been ringing since Tuesday."], ["NICK", "I was enjoying it."], ["RUTH", "Costa will be out by Monday, Nick."], ["NICK", "He had nine years coming."], ["RUTH", "He has eleven lawyers. They cost more than the Holland Tunnel. The money's in the Mercer Savings Bank, in cash, under another man's name."], ["NICK", "And if it isn't there?"], ["RUTH", "Then the lawyers go home. So does he. Eventually. In a van."], ["NICK", "No."], ["DANNY", "We're in."], ["NICK", "I said no."], ["RUTH", "He sounds sure."]]},
				{"do": "goto", "at": Bank.at(12.0, -5.0, 0.0), "r": 34.0, "text": "Drive to the Mercer Savings Bank", "cp": true, "begin": [["DANNY", "I'll wear my good jacket."], ["NICK", "You have a jacket."]]},
				{"do": "crime", "crime": "scout", "opts": {}, "text": "Look the bank over", "cp": {"at": Bank.at(9.0, -3.0, 0.0), "yaw": 0.0}, "tip": "Stand in the hall and look at things. Don't touch anybody"},
				{"do": "enter", "car": "", "not_tow": false, "text": "Get in a car. The manager's going home", "cp": true, "begin": [["DANNY", "That's him. Gray coat. He locks the door twice and then he tries it."]]},
				{"do": "tail", "car": "boss", "name": "the manager", "text": "Follow the manager home. Not too close", "cp": true, "stops": [[3, 0], [1, 0], [1, 2], [-1, 2]], "begin": [["NICK", "Let's see what you do all night."]], "end": [["DANNY", "He stopped at a red light. There's nobody here. He stopped anyway."], ["NICK", "Lights off at ten. Alarm's all he's got after that."]]},
				{"do": "end", "lines": [["RUTH", "Well?"], ["NICK", "One vault. The manager goes home at nine and he's asleep by ten."], ["RUTH", "And the alarm?"], ["NICK", "Rings at the 7th Precinct."], ["DANNY", "So we need to know where the wires go."], ["NICK", "The plans are in a drawer."], ["DANNY", "That's good."], ["NICK", "The drawer's in the 7th Precinct."]]},
			]
		42:
			return [
				{"do": "call", "lines": [["RUTH", "Records room. Ground floor, on the right. The file says Alarms, Banks."], ["NICK", "And I ask nicely?"], ["RUTH", "You wear blue and you look tired. You already look tired."]]},
				{"do": "goto", "at": Halls.station(6.4, 17.0, 0.0) + City.cell_pos(Halls.STATION), "r": 26.0, "text": "Go round the back of the 7th Precinct", "cp": true, "begin": [["DANNY", "They do their laundry out the back. I've seen it. I've been arrested there."]]},
				{"do": "crime", "crime": "blue", "opts": {}, "text": "Get a uniform", "cp": true},
				{"do": "steal", "car": "mark", "cop": true, "text": "Now the car. There's one outside the diner on the next block", "cp": true, "end": [["RADIO", "Car nine, are you moving?"], ["NICK", "Car nine's stretching its legs."]]},
				{"do": "deliver", "car": "mark", "cop": true, "min_hp": 40.0, "name": "the police car", "at": Badge.ground(Halls.STATION, Halls.station(12.0, -7.0, 0.0)), "text": "Park the police car in front of the precinct", "cp": {"in": "mark"}, "begin": [["DANNY", "Can I do the siren?"], ["NICK", "You're not here, Danny."], ["DANNY", "Right. Sorry. I'm not here."]]},
				{"do": "crime", "crime": "blue", "cop": true, "opts": {"part": "desk"}, "text": "Get the alarm plans", "cp": {"at": Badge.ground(Halls.STATION, Halls.station(12.0, -3.4, 0.0)), "yaw": PI}},
				{"do": "goto", "at": Vector3(17, 0, -19), "r": 13.0, "need": "any", "cop": true, "text": "Bring the plans to the yard", "cp": true, "begin": [["NICK", "He told me about both of them. The left one and the right one."]]},
				{"do": "end", "lines": [["DANNY", "What's this one? This line?"], ["NICK", "That's the alarm. It goes out over the roof."], ["DANNY", "So somebody has to go up on the roof."], ["NICK", "Two somebodies. One holds the lamp."], ["DANNY", "How high's the roof?"], ["NICK", "Low."], ["DANNY", "You're using the voice."]]},
			]
		43:
			return [
				{"do": "call", "lines": [["NICK", "It's foggy."], ["RUTH", "Good. Nobody looks up in fog."], ["NICK", "Nobody looks down either. Danny's asked twice."]]},
				{"do": "goto", "at": Bank.at(-12.0, -4.0, 0.0), "r": 24.0, "text": "Meet Danny in the street by the bank", "cp": true},
				{"do": "crime", "crime": "high", "opts": {}, "text": "Cross the roofs to the bank", "cp": {"at": Bank.at(-10.0, -3.0, 0.0), "yaw": PI, "folk": ["danny"]}, "begin": [["DANNY", "It's fine. I'm fine. How many floors is fine?"]], "tip": "There are ladders and fire escapes in the yards behind the houses"},
				{"do": "end", "lines": [["DANNY", "I'm never doing that again."], ["NICK", "Two nights. You're holding the rope."], ["DANNY", "What rope?"]]},
			]
		44:
			return [
				{"do": "call", "lines": [["RUTH", "There's a ship on Friday. The Dorothea. She's slow, but she doesn't ask."], ["NICK", "Where's she going?"], ["RUTH", "Away. By way of a man who owes me a favor and owns a lot of envelopes."]]},
				{"do": "goto", "car_at": "plow", "r": 34.0, "text": "Find something heavy. There's a garbage truck south of here", "cp": true},
				{"do": "steal", "car": "plow", "text": "Steal the garbage truck", "cp": true, "owner": true, "end": [["DANNY", "What's it for?"], ["NICK", "For standing in the road."]]},
				{"do": "deliver", "car": "plow", "name": "the garbage truck", "min_hp": 25.0, "at": at(3, 0, -10.0, 37.5), "text": "Leave the garbage truck in the street behind the bank", "cp": {"in": "plow"}, "end": [["NICK", "Nobody moves a garbage truck. Nobody wants to be the one who asks."]]},
				{"do": "goto", "car_at": "spare", "r": 40.0, "text": "Now something fast, for afterward. West of the yard", "cp": true},
				{"do": "steal", "car": "spare", "text": "Steal the getaway car", "cp": true, "owner": true, "end": [["DANNY", "It's got a cup holder. Nicky. It's got two."]]},
				{"do": "deliver", "car": "spare", "name": "the car", "min_hp": 30.0, "at": Vector3(Waterfront.GATE, 0.0, Waterfront.WALL + 14.0), "text": "Drive it to the pier, in one piece", "cp": {"in": "spare"}, "pier": true},
				{"do": "crime", "crime": "boat", "opts": {}, "pier": true, "text": "Get a container on the ship", "cp": true},
				{"do": "end", "lines": [["DANNY", "So the money goes in the box. The box goes on the boat. And the car's for us."], ["NICK", "That's right."], ["DANNY", "But the car's in the box."], ["NICK", "..."], ["DANNY", "Nicky?"], ["NICK", "We'll take the truck."]]},
			]
		45:
			return [
				{"do": "call", "lines": [["RUTH", "He's been measured for a suit. He's getting out in it."], ["NICK", "What color?"], ["RUTH", "Gray."], ["NICK", "It'll keep."], ["RUTH", "Good luck, Nick. I'll be at the pier with the list."]]},
				{"do": "crime", "crime": "plan", "opts": {}, "text": "Choose the way in", "cp": true},
				{"do": "goto", "at": Bank.at(12.0, 16.0, 0.0), "r": 40.0, "text": "Drive the tow truck to the bank", "need": "any", "cp": true, "begin": [["DANNY", "Do we synchronize watches?"], ["NICK", "Do you have a watch?"], ["DANNY", "No."]]},
				{"do": "crime", "crime": "bank", "opts": {"part": "in"}, "bring": ["danny", "sal"], "text": "Get into the vault", "cp": {"at": Bank.at(20.5, 18.0, 0.0), "yaw": 0.0}},
				{"do": "talk", "bring": ["sal", "danny"], "lines": [["SAL", "Shut the door, there's a draft."], ["NICK", "...Sal."], ["SAL", "Nicky. You got old."], ["NICK", "You got out."], ["SAL", "Tuesday. Good behavior. I came straight here. Twelve bags, and I can't lift one. It's my back."], ["DANNY", "Is that SAL? Is that Sal? Why is there a Sal?"], ["SAL", "I open it. I sit down. I think. And who comes in? You need hands. I need a truck."], ["NICK", "I don't need you."], ["SAL", "Count the bags. Count the hands. Listen to the sirens."], ["NICK", "...Thirds."], ["SAL", "Thirds."], ["DANNY", "I'm not happy. I want everybody to know that."]]},
				{"do": "crime", "crime": "bank", "opts": {"part": "load"}, "text": "Load the money", "cp": {"at": Bank.at(12.0, 9.0), "yaw": PI}},
				{"do": "crime", "crime": "bank", "opts": {"part": "run"}, "text": "Get the money to the pier", "cp": {"in": "tow", "to": [Bank.at(12.0, 27.0, 0.05), 1]}},
				{"do": "crime", "crime": "bank", "opts": {"part": "ship"}, "pier": true, "text": "Get the money on the ship", "cp": {"in": "tow", "to": [Vector3(Waterfront.GATE, 0.05, Waterfront.WALL + 16.0), 0]}},
				{"do": "talk", "bring": ["ruth", "danny"], "cp": true, "lines": [["RUTH", "There she goes."], ["DANNY", "Where does it go now?"], ["RUTH", "To a man with a table and nine hundred envelopes. The dry cleaner. The two sisters with the bakery. Mr. Pappas. I kept a list of everybody he squeezed, and how much."], ["NICK", "All of them?"], ["RUTH", "To the dollar. I was always good at that job. I just never liked it."], ["DANNY", "And Sal?"], ["RUTH", "Somebody has to lick the stamps."], ["NICK", "There's a bag left on the truck."], ["RUTH", "I didn't see a bag."], ["NICK", "Costa?"], ["RUTH", "His lawyers have just stopped returning his calls. Good night, Nick. Get some sleep."]]},
				{"do": "goto", "at": PHONE, "r": 15.0, "need": "any", "stop": true, "text": "Go home", "cp": {"in": "tow", "to": [Vector3(Waterfront.GATE, 0.05, Waterfront.WALL + 5.0), 0]}, "wanted": 0, "on": [{"t": 1.0, "mate": true, "weather": "after", "say": [["DANNY", "He's going to be all right in there, isn't he? He's got a car."], ["NICK", "He's got two cup holders."]]}, {"gone": 260.0, "say": [["DANNY", "What do we do with one bag?"], ["NICK", "Fix the door. Pay the light. Buy you a watch."]]}, {"gone": 430.0, "say": [["DANNY", "It's getting light."]]}, {"left": 130.0, "ring": true, "say": [["DANNY", "Phone's ringing."], ["NICK", "I can hear it."]]}]},
				{"do": "crime", "crime": "phone", "opts": {}, "text": "The phone is ringing", "cp": {"in": "tow", "to": [PHONE + Vector3(-18.0, 0.05, -2.0), 1]}},
				{"do": "end", "lines": [["DANNY", "It's still ringing."], ["NICK", "I know."], ["DANNY", "What if it's important?"], ["NICK", "Then they'll call back."]]},
			]
	return []
