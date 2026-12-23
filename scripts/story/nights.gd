class_name Nights
## The story as data: ten nights, each a list of steps that Mission plays in order.
## Places are given as a block (x, z) plus an offset from its centre. The kerb lanes run at z = +-35.25, street centres at +-40.
const DEBT := 36000
const KERB_Z := 35.25


static func at(cx: int, cz: int, x: float, z: float) -> Vector3:
	return City.cell_pos(Vector2i(cx, cz)) + Vector3(x, 0, z)


## A car standing at the kerb of a block. side 1 is its south street, -1 its north street.
static func kerb(kind: String, cx: int, cz: int, x: float, side: int, color: Color, opts := {}) -> Dictionary:
	return {"kind": kind, "at": Transform3D(Basis(Vector3.UP, PI * 0.5 * side), at(cx, cz, x, side * KERB_Z) + Vector3.UP * 0.05), "color": color, "opts": opts}


static func count() -> int:
	return LIST.size()


## What is still owed before a night starts.
static func owed(night: int) -> int:
	var left := DEBT
	for i in mini(night - 1, LIST.size()):
		left -= LIST[i].pay
	return left


const LIST: Array[Dictionary] = [
	{"title": "Collateral", "pay": 4500, "weather": "rain", "card": "Danny owes thirty-six thousand dollars.", "over": "Same phone. Tomorrow night."},
	{"title": "Repossession", "pay": 2500, "weather": "drizzle", "card": "Finally, something you have a license for.", "over": "The man in the bathrobe took down your plate."},
	{"title": "Clean Delivery", "pay": 3500, "weather": "after", "card": "Not a scratch. Not a minute late.", "over": "Nobody asked what was in the trunk. You didn't either."},
	{"title": "Collections", "pay": 3000, "weather": "fog", "card": "Three men, one envelope.", "over": "Your knuckles will close up by Thursday."},
	{"title": "Tail Lights", "pay": 2000, "weather": "overcast", "card": "Follow the little car. Don't get close.", "over": "Danny didn't see you. You wish you hadn't seen him."},
	{"title": "Cash on Delivery", "pay": 4500, "weather": "storm", "card": "Two hundred stereos in a truck that won't do fifty.", "over": "Costa knows somebody took his truck."},
	{"title": "Shopping List", "pay": 5000, "weather": "drizzle", "card": "A buyer in Jersey, a boat at six.", "over": "Three cars, one boat. Nobody waved."},
	{"title": "The Bagman", "pay": 4000, "weather": "fog", "card": "He carries Costa's book. He drives like he stole it.", "over": "The debt in the book has a line through it. Dated March."},
	{"title": "Blue and White", "pay": 7000, "weather": "storm", "card": "Last one, Sal says. He means it this time.", "over": "Paid in full. Sal says there's interest."},
	{"title": "Dead Hook", "pay": 0, "weather": "rain", "card": "Danny calls. He never calls.", "over": "Paid in full."},
]


static func cars(night: int) -> Dictionary:
	match night:
		2:
			return {"mark": kerb("luxury", 3, -1, 8.0, 1, Color(0.012, 0.012, 0.016), {"age": 0.02})}
		3:
			return {"mark": kerb("euro", 2, -3, -20.0, 1, Color(0.16, 0.165, 0.17), {"age": 0.0, "open": true})}
		5:
			return {"danny": {"kind": "compact", "at": Transform3D(Basis(Vector3.UP, PI * 0.5), at(1, 0, -20.0, 38.2) + Vector3.UP * 0.05), "color": Color(0.20, 0.15, 0.09), "opts": {"age": 0.7}, "driver": ["denim", {}]}}
		6:
			return {"mark": kerb("step", 3, -4, 0.0, 1, Color(0.36, 0.30, 0.18), {"age": 0.4, "color2": Color(0.10, 0.02, 0.02)})}
		7:
			return {
				"wagon": kerb("wagon", 4, -3, 10.0, 1, Color(0.20, 0.17, 0.12), {"age": 0.1, "color2": Color(0.085, 0.042, 0.018)}),
				"sports": kerb("sports", -2, 3, -14.0, -1, Color(0.40, 0.40, 0.39), {"age": 0.0, "alarm": true}),
				"muscle": kerb("muscle", -3, -2, 6.0, 1, Color(0.26, 0.06, 0.01), {"age": 0.05, "alarm": true}),
			}
		8:
			return {
				"loan": kerb("coupe", 0, -1, 30.0, 1, Color(0.012, 0.013, 0.016), {"age": 0.3, "open": true}),
				"bag": {"kind": "sports", "at": Transform3D(Basis(Vector3.UP, -PI * 0.5), at(2, -2, 0.0, 41.8) + Vector3.UP * 0.05), "color": Color(0.42, 0.42, 0.41), "opts": {"age": 0.0}, "driver": ["brown", {"beanie": true}]},
			}
		9:
			return {"mark": kerb("sedan", 0, 0, -8.0, 1, Color(0.62, 0.64, 0.66), {"police": true, "age": 0.15, "color2": Police.BLUE, "open": true})}
		10:
			return {"sal": kerb("luxury", -2, 0, 14.0, 1, Color(0.10, 0.012, 0.014), {"age": 0.0})}
	return {}


static func steps(night: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match night:
		1:
			out = [
				{"do": "call", "lines": [["SAL", "Nick. Good, you're up."], ["NICK", "I'm working, Sal. What."], ["SAL", "Your brother came to see me again. Danny's into us for thirty-six thousand."], ["NICK", "He told me nineteen."], ["SAL", "He tells everybody nineteen."], ["SAL", "Red coupe on Mercer, outside Lucky 9. Bring it to Delancey Auto Glass, in the alley. No scratches."], ["NICK", "And we're square?"], ["SAL", "We're closer."]]},
				{"do": "goto", "car_at": "mark", "r": 15.0, "text": "Find the red coupe outside Lucky 9 Liquor", "end": [["NICK", "There she is. Quick and quiet."]], "cp": true},
				{"do": "steal", "car": "mark", "text": "Break into the coupe", "owner": true, "wanted": 2, "end": [["NICK", "Somebody called it in. Move."]]},
				{"do": "lose", "car": "mark", "name": "the coupe"},
				{"do": "deliver", "min_hp": 40.0, "car": "mark", "name": "the coupe", "at": Vector3(0, 0, 2), "text": "Deliver the coupe to Delancey Auto Glass", "begin": [["NICK", "Okay. Okay. The alley, off Delancey."]]},
				{"do": "end", "lines": [["SAL", "Look at that. She's beautiful."], ["NICK", "That's it. Danny's done."], ["SAL", "That's forty-five hundred. Leaves thirty-one five."], ["NICK", "You said..."], ["SAL", "I said closer. Same phone tomorrow night, Nick."]]},
			]
		2:
			out = [
				{"do": "call", "lines": [["SAL", "You still got that truck?"], ["NICK", "It's how I eat, Sal."], ["SAL", "Fella outside the hotel, up past Doyer. Black town car. Four months behind with a friend of mine."], ["NICK", "So it's a repo. An actual repo."], ["SAL", "See? I'm practically legitimate. Hook it, bring it to your yard."]]},
				{"do": "enter", "car": "tow", "text": "Get in your tow truck", "cp": true},
				{"do": "hook", "car": "mark", "text": "Find the black town car and hook it up", "hint": "Back up to either end of the car and stop", "end": [["OWNER", "Hey! HEY! That's my car!"], ["NICK", "Take it up with the bank."]], "owner": true},
				{"do": "drop", "car": "mark", "at": Vector3(17, 0, -19), "text": "Tow it back to your yard", "cp": {"truck": "hooked"}, "begin": [["NICK", "Easy on the corners. She swings wide."]]},
				{"do": "end", "lines": [["SAL", "Clean job. You ought to do this for a living."], ["NICK", "Funny."], ["SAL", "Twenty-nine to go. You hear from Danny?"], ["NICK", "No."], ["SAL", "Huh. Me neither."]]},
			]
		3:
			out = [
				{"do": "call", "lines": [["SAL", "Silver import, by the picture house. Keys are in it."], ["NICK", "Who leaves keys in a car like that?"], ["SAL", "Somebody who was told to. Take it to the Tillary towers. Man's got a train to catch."], ["SAL", "He's particular, Nick. Dent it and he won't take it. Be late and he won't be there."]]},
				{"do": "goto", "car_at": "mark", "r": 14.0, "text": "Get to the silver import by the cinema", "cp": true},
				{"do": "steal", "car": "mark", "text": "Take the import. The keys are in it"},
				{"do": "deliver", "min_hp": 80.0, "car": "mark", "name": "the import", "at": at(-4, 1, 0, 37.6), "clock": 120.0, "text": "Get to the Tillary towers. Keep it clean", "cp": {"in": "mark"}, "begin": [["NICK", "Two minutes, clear across town. Sure."]]},
				{"do": "end", "lines": [["BUYER", "You're the driver? You're wet."], ["NICK", "It's New York."], ["BUYER", "Tell Sal the trunk was heavier than he said."], ["NICK", "I don't look in trunks."], ["BUYER", "Smart. Stay that way."]]},
			]
		4:
			out = [
				{"do": "call", "lines": [["SAL", "There's three gentlemen at the ball court, west side of Clinton. They're holding an envelope for me."], ["NICK", "Then send somebody they're scared of."], ["SAL", "I'm sending somebody who's got a reason."], ["NICK", "I tow cars, Sal."], ["SAL", "So tow these three out of my way."]]},
				{"do": "goto", "at": at(3, 2, 0, 33), "r": 26.0, "text": "Drive to the ball court", "cp": true},
				{"do": "beat", "who": [[at(3, 2, -4, 32), "thug"], [at(3, 2, 2, 32.4), "thug"], [at(3, 2, 6, 31.8), "thug"]], "text": "Get the envelope from the three men", "begin": [["MAN", "Lot of nerve, coming here on your own."], ["NICK", "I get that a lot."]], "end": [["NICK", "Envelope. Thank you."]], "cp": {"at": at(3, 2, -26, 32), "yaw": -PI * 0.5}},
				{"do": "goto", "at": at(-2, 0, 14, 38), "r": 8.0, "stop": true, "text": "Take the envelope to Sal's warehouse", "begin": [["NICK", "It's light. It's always light."]], "cp": {"at": at(3, 2, 0, 32), "yaw": PI}},
				{"do": "end", "lines": [["SAL", "You're bleeding on my floor."], ["NICK", "Some of it's theirs."], ["SAL", "This is short."], ["NICK", "It was short when I got it."], ["SAL", "I know. I counted it before they did. Wanted to see if you'd tell me."]]},
			]
		5:
			out = [
				{"do": "call", "lines": [["SAL", "Your brother drives a brown compact, right? Rust on the door?"], ["NICK", "What about it."], ["SAL", "It's by the park, east of you, and it's about to move. I want to know where it goes."], ["NICK", "You want me to follow my own brother."], ["SAL", "I want you to be the one who does it. Think about the alternative."]]},
				{"do": "enter", "car": "", "text": "Get in a car. Any car", "cp": true},
				{"do": "goto", "car_at": "danny", "r": 42.0, "text": "Find Danny's brown compact by the park"},
				{"do": "tail", "car": "danny", "text": "Follow Danny. Not too close", "stops": [[1, 0], [1, 2], [-2, 2], [-2, -2], [-4, -2]], "begin": [["NICK", "Come on, Danny. Go home."]], "end": [["NICK", "That's Costa's place. What are you doing at Costa's place?"]]},
				{"do": "beat", "who": [[Vector3.INF, "thug"], [Vector3.INF, "thug"]], "text": "Deal with Costa's men", "begin": [["COSTA'S MAN", "Hey. You. You lost?"]], "end": [["NICK", "Danny's gone. In the back door like he owns it."]]},
				{"do": "goto", "at": Vector3(5.6, 0, -39), "r": 9.0, "stop": true, "text": "Get back to the payphone"},
				{"do": "end", "lines": [["SAL", "Well?"], ["NICK", "Lost him. The fog."], ["SAL", "There's no fog tonight, Nick."], ["NICK", "Then I'm getting old."], ["SAL", "Two thousand, for trying. And Nick? Don't get old."]]},
			]
		6:
			out = [
				{"do": "call", "lines": [["SAL", "Costa's got a delivery truck by the cold storage. Two hundred car stereos."], ["NICK", "Whose cars?"], ["SAL", "Some of them yours, probably."], ["SAL", "It goes to the building site on Pike. It's slow and it's loud, so don't be proud. Use the side streets."]]},
				{"do": "goto", "car_at": "mark", "r": 16.0, "text": "Find Costa's delivery truck", "cp": true},
				{"do": "steal", "car": "mark", "text": "Steal the delivery truck", "guards": 2, "wanted": 2, "end": [["NICK", "There goes the neighborhood."]]},
				{"do": "lose", "car": "mark", "name": "the truck", "cp": {"in": "mark", "wanted": 2}},
				{"do": "deliver", "min_hp": 40.0, "car": "mark", "name": "the truck", "at": at(-1, 4, 0, 37.6), "text": "Take the truck to the building site"},
				{"do": "end", "lines": [["FOREMAN", "You drove that? In this?"], ["NICK", "It mostly drove me."], ["FOREMAN", "Sal says you're good for it now. Says you've got one more brother than you've got sense."], ["NICK", "Sal says a lot."]]},
			]
		7:
			out = [
				{"do": "call", "lines": [["SAL", "Got a pencil? Wagon with the wood sides. White sports car. Orange muscle car, old one, loud."], ["NICK", "Three. In one night."], ["SAL", "Boat leaves at six. They all go to the alley."], ["NICK", "And after that?"], ["SAL", "After that you're on the home stretch, kid."]]},
				{"do": "steal", "car": "wagon", "text": "1 of 3: the wagon with wood sides", "cp": true},
				{"do": "deliver", "min_hp": 40.0, "car": "wagon", "name": "the wagon", "at": Vector3(0, 0, 2), "text": "1 of 3: bring the wagon to the alley", "leave": true, "end": [["NICK", "One."]]},
				{"do": "steal", "car": "sports", "text": "2 of 3: the white sports car", "wanted": 1, "owner": true, "cp": {"truck": "yard"}},
				{"do": "deliver", "min_hp": 40.0, "car": "sports", "name": "the sports car", "at": Vector3(0, 0, 2), "text": "2 of 3: bring the sports car to the alley", "leave": true, "end": [["NICK", "Two."]]},
				{"do": "steal", "car": "muscle", "text": "3 of 3: the orange muscle car", "wanted": 2, "owner": true, "cp": {"truck": "yard"}, "end": [["NICK", "Whole street heard that."]]},
				{"do": "deliver", "min_hp": 40.0, "car": "muscle", "name": "the muscle car", "at": Vector3(0, 0, 2), "text": "3 of 3: bring the muscle car to the alley"},
				{"do": "end", "lines": [["SAL", "Three for three. The man in Jersey sends his love."], ["NICK", "Eleven thousand left."], ["SAL", "Listen to you. Counting."], ["NICK", "Somebody has to."]]},
			]
		8:
			out = [
				{"do": "call", "lines": [["SAL", "Costa's bagman does his rounds tonight. White sports car. He keeps the book on the passenger seat."], ["NICK", "What do you want with Costa's book?"], ["SAL", "Reading. I left you something quick outside your yard."], ["SAL", "Run him off the road, Nick. Politely."]]},
				{"do": "enter", "car": "loan", "text": "Take the black coupe outside your yard", "cp": true},
				{"do": "goto", "car_at": "bag", "r": 48.0, "text": "Find the bagman's white sports car", "need": "any"},
				{"do": "ram", "car": "bag", "text": "Ram the bagman until his car gives out", "begin": [["NICK", "Evening."]], "cp": {"in": "loan", "near": "bag"}, "end": [["BAGMAN", "Do you know whose book that is?"], ["NICK", "I'm told it's a good read."]]},
				{"do": "beat", "who": [], "text": "Take the book from the bagman", "end": [["NICK", "Costa, Costa... Danny. Paid. March the ninth."], ["NICK", "Paid. He's been paid since March."]]},
				{"do": "lose", "text": "Lose the police"},
				{"do": "goto", "at": at(-2, 0, 14, 38), "r": 8.0, "stop": true, "text": "Take the book to Sal's warehouse"},
				{"do": "end", "lines": [["SAL", "You read it?"], ["NICK", "I don't look in trunks. I don't read books."], ["SAL", "That's what I like about you."], ["NICK", "Seven left."], ["SAL", "One more job and you never hear this phone again."]]},
			]
		9:
			out = [
				{"do": "call", "lines": [["SAL", "I need a police car."], ["NICK", "No you don't."], ["SAL", "There's a pair of them eats pie at the Blue Comet, every night, half past two. Keys in it. Who'd steal it?"], ["NICK", "Nobody. Nobody would steal it, Sal."], ["SAL", "Seven thousand. That's all of it. That's Danny, free and clear."]]},
				{"do": "goto", "car_at": "mark", "r": 12.0, "text": "Find the police car on Mercer", "cp": true},
				{"do": "steal", "car": "mark", "text": "Steal the police car", "wanted": 3, "end": [["RADIO", "All units. All units. Somebody just... took Paulie's car."], ["NICK", "Oh, that's everybody."]]},
				{"do": "lose", "car": "mark", "name": "the police car", "text": "Lose every cop in the city", "cp": {"in": "mark", "wanted": 3}},
				{"do": "deliver", "min_hp": 40.0, "car": "mark", "name": "the police car", "at": Vector3(0, 0, 2), "text": "Bring the police car to the alley", "begin": [["NICK", "I'm never doing that again. I'm never doing any of this again."]]},
				{"do": "end", "lines": [["NICK", "That's thirty-six thousand. We're done."], ["SAL", "That's the thirty-six. Then there's the interest."], ["NICK", "Danny paid you in March. I saw the book."], ["SAL", "I thought you didn't read, Nick."], ["SAL", "Go home. Phone rings tomorrow, you pick it up. Same as always."]]},
			]
		10:
			out = [
				{"do": "call", "lines": [["DANNY", "Nicky? It's me. Don't hang up."], ["NICK", "Where are you?"], ["DANNY", "Rivington towers, by the hotel. Sal's guys are downstairs. He knows you read it."], ["DANNY", "I paid him, Nicky. I sold everything. I thought he told you."], ["NICK", "Stay off the street. I'm bringing the truck."]]},
				{"do": "enter", "car": "tow", "text": "Get in your tow truck", "cp": true},
				{"do": "goto", "at": at(1, -3, 0, 36), "r": 24.0, "text": "Get to Danny at the towers"},
				{"do": "beat", "who": [[at(1, -3, -7, 32), "thug"], [at(1, -3, 4, 32.4), "thug"], [at(1, -3, 9, 31.8), "thug"]], "text": "Deal with Sal's men", "begin": [["SAL'S MAN", "It's the brother. The other one."]], "cp": {"truck": at(1, -3, -24, 37), "at": at(1, -3, -24, 32), "yaw": -PI * 0.5}},
				{"do": "board", "who": at(1, -3, 1, 31.4), "look": ["denim", {}], "car": "tow", "text": "Pick up Danny in the tow truck", "end": [["DANNY", "You look terrible."], ["NICK", "Where's Sal keep his car?"], ["DANNY", "Outside the warehouse. Why?"], ["NICK", "I've got his book. I'm going to leave it on his front seat."]]},
				{"do": "hook", "car": "sal", "text": "Hook up Sal's burgundy town car", "hint": "Back up to either end of the car and stop", "guards": 2, "wanted": 2, "end": [["DANNY", "Nicky, that's Sal's car. That's SAL'S CAR."], ["NICK", "It's in a tow zone."]]},
				{"do": "drop", "car": "sal", "at": at(5, 0, 0, 38), "r": 14.0, "hot": true, "text": "Leave it outside the 7th Precinct", "cp": {"truck": "hooked", "danny": true, "wanted": 2}, "begin": [["DANNY", "Where are we taking it?"], ["NICK", "The police want something to look at."]]},
				{"do": "end", "lines": [["DANNY", "That's it? We just leave it?"], ["NICK", "Costa's book on the seat, Sal's name on the papers, two hundred stereos to explain."], ["DANNY", "They'll come looking for us."], ["NICK", "They'll be busy."], ["DANNY", "...I'm sorry, Nicky."], ["NICK", "I know. You hungry? Blue Comet's open."]]},
			]
	return out
