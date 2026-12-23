class_name ChapterOne
## Nights 1 to 10: Danny's debt to Sal. See Nights for how places and steps are written down.
const KERB_Z := Nights.KERB_Z


static func at(cx: int, cz: int, x: float, z: float) -> Vector3:
	return Nights.at(cx, cz, x, z)


static func kerb(kind: String, cx: int, cz: int, x: float, side: int, color: Color, opts := {}) -> Dictionary:
	return Nights.kerb(kind, cx, cz, x, side, color, opts)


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
				"muscle": {"kind": "muscle", "at": Transform3D(Basis(Vector3.UP, -PI * 0.5), at(-3, -2, 6.0, 41.8) + Vector3.UP * 0.05), "color": Color(0.26, 0.06, 0.01), "opts": {"age": 0.05}, "driver": ["jacket", {}]},
			}
		8:
			return {
				"loan": kerb("coupe", 0, -1, 30.0, 1, Color(0.012, 0.013, 0.016), {"age": 0.3, "open": true}),
				"donor": kerb("hatch", 0, -1, 38.5, 1, Color(0.24, 0.25, 0.26), {"age": 0.6}),
				"bag": {"kind": "sports", "at": Transform3D(Basis(Vector3.UP, -PI * 0.5), at(2, -2, 0.0, 41.8) + Vector3.UP * 0.05), "color": Color(0.42, 0.42, 0.41), "opts": {"age": 0.0}, "driver": ["brown", {"beanie": true}]},
			}
		9:
			return {"mark": kerb("sedan", 0, 0, -8.0, 1, Color(0.62, 0.64, 0.66), {"police": true, "age": 0.15, "color2": Police.BLUE, "open": true})}
		10:
			return {"sal": kerb("luxury", -2, 0, 14.0, 1, Color(0.10, 0.012, 0.014), {"age": 0.0})}
	return {}


static func steps(night: int) -> Array:
	match night:
		1:
			return [
				{"do": "call", "lines": [["SAL", "Nick. Good, you're up."], ["NICK", "I'm working, Sal. What."], ["SAL", "Your brother came to see me again. Danny's into us for thirty-six thousand."], ["NICK", "He told me nineteen."], ["SAL", "He tells everybody nineteen."], ["SAL", "Red coupe on Mercer, outside Lucky 9. Bring it to Delancey Auto Glass, in the alley. No scratches."], ["NICK", "And we're square?"], ["SAL", "We're closer."]]},
				{"do": "goto", "car_at": "mark", "r": 15.0, "text": "Find the red coupe outside Lucky 9 Liquor", "end": [["NICK", "There she is. Quick and quiet."]], "cp": true},
				{"do": "steal", "car": "mark", "text": "Break into the coupe", "owner": true, "wanted": 2, "end": [["NICK", "Somebody called it in. Move."]]},
				{"do": "hide", "t": 9.0, "car": "mark", "text": "Pull into an alley or a yard and turn the lights off", "cp": {"in": "mark", "wanted": 2}, "tip": "Off the street, standing still, lights off: they can drive right past you", "on": [{"t": 6.0, "say": [["RADIO", "Red coupe, Mercer. Driver's wearing a coat. In the rain. Narrows it down."]]}], "end": [["NICK", "Forty feet from them. I didn't even hold my breath."], ["NICK", "I held it a little."]]},
				{"do": "deliver", "min_hp": 40.0, "car": "mark", "name": "the coupe", "at": Vector3(0, 0, 2), "text": "Deliver the coupe to Delancey Auto Glass", "begin": [["NICK", "Okay. The alley, off Delancey."]], "cp": {"in": "mark"}},
				{"do": "end", "lines": [["SAL", "Look at that. She's beautiful."], ["NICK", "That's it. Danny's done."], ["SAL", "That's forty-five hundred. Leaves thirty-one five."], ["NICK", "You said..."], ["SAL", "I said closer. Same phone tomorrow night, Nick."]]},
			]
		2:
			return [
				{"do": "call", "lines": [["SAL", "You still got that truck?"], ["NICK", "It's how I eat, Sal."], ["SAL", "Fella outside the hotel, up past Doyer. Black town car. Four months behind with a friend of mine."], ["NICK", "So it's a repo. An actual repo."], ["SAL", "See? I'm practically legitimate. Hook it, bring it to your yard."]]},
				{"do": "enter", "car": "tow", "text": "Get in your tow truck", "cp": true},
				{"do": "hook", "car": "mark", "text": "Find the black town car and hook it up", "hint": "Back up to either end of the car and stop", "end": [["OWNER", "Hey! HEY! That's my car!"], ["NICK", "Take it up with the bank."]]},
				{"do": "unload", "what": "suitcase", "car": "mark", "at": at(3, -1, 8, 31.4), "r": 5.0, "skip": 42.0, "bring": ["owner"], "safe": ["owner"], "text": "Give him his suitcase out of the trunk, or drive off", "tip": "Stand behind a car to open its trunk", "cp": {"truck": "hooked"}, "begin": [["OWNER", "My suitcase! It's in the trunk! You can't repossess a suitcase!"], ["NICK", "He's right about that one."]], "end": [["OWNER", "You people are animals."], ["NICK", "You're welcome."]], "skip_say": [["OWNER", "MY SUITCASE! MY PANTS ARE IN THERE!"], ["NICK", "Somebody's pants, then."]]},
				{"do": "drop", "car": "mark", "at": Vector3(17, 0, -19), "text": "Tow it back to your yard", "cp": {"truck": "hooked"}, "begin": [["NICK", "Easy on the corners. She swings wide."]], "on": [{"gone": 160.0, "say": [["RADIO", "Got a man in a bathrobe on W 94. Says a tow truck stole his evening."]], "patrol": 1}]},
				{"do": "end", "lines": [["SAL", "Clean job. You ought to do this for a living."], ["NICK", "Funny."], ["SAL", "Twenty-nine to go. You hear from Danny?"], ["NICK", "No."], ["SAL", "Huh. Me neither."]]},
			]
		3:
			return [
				{"do": "call", "lines": [["SAL", "Silver import, by the picture house. Keys are in it."], ["NICK", "Who leaves keys in a car like that?"], ["SAL", "Somebody who was told to. Take it to the Tillary towers. Man's got a train to catch."], ["SAL", "He's particular, Nick. Dent it and he won't take it. Be late and he won't be there."]]},
				{"do": "goto", "car_at": "mark", "r": 14.0, "text": "Get to the silver import by the cinema", "cp": true},
				{"do": "steal", "car": "mark", "text": "Take the import. The keys are in it"},
				{"do": "deliver", "min_hp": 80.0, "car": "mark", "name": "the import", "at": at(-4, 1, 0, 37.6), "clock": 135.0, "late": "HIS TRAIN LEFT", "text": "Get to the Tillary towers. Keep it clean", "cp": {"in": "mark"}, "begin": [["NICK", "Two minutes, clear across town. Sure."]], "mustnt_open": "mark", "on": [{"gone": 260.0, "bang": "mark", "say": [["NICK", "No."], ["NICK", "No, no. That's a loose jack. That's what that is."]]}, {"gone": 340.0, "bang": "mark", "every": 14.0}, {"gone": 390.0, "radio": true, "say": [["NICK", "Let's have some music."]]}]},
				{"do": "end", "lines": [["BUYER", "You're the driver? You're wet."], ["NICK", "It's New York."], ["BUYER", "Tell Sal the trunk was heavier than he said."], ["NICK", "I don't look in trunks."], ["BUYER", "Smart. Stay that way."]]},
			]
		4:
			return [
				{"do": "call", "lines": [["SAL", "There's three gentlemen at the ball court, west side of Clinton. They're holding an envelope for me."], ["NICK", "Then send somebody they're scared of."], ["SAL", "I'm sending somebody who's got a reason."], ["NICK", "I tow cars, Sal."], ["SAL", "So tow these three out of my way."]]},
				{"do": "goto", "at": at(3, 2, 0, 33), "r": 26.0, "text": "Drive to the ball court", "cp": true},
				{"do": "beat", "who": [[at(3, 2, -4, 32), {"name": "lefty"}], [at(3, 2, 2, 32.4), {"name": "ray"}], [at(3, 2, 6, 31.8), {"name": "third"}]], "text": "Get the envelope from the three men", "tip": "Block just before he hits you, then punch: he won't be ready for it", "begin": [["MAN", "Lot of nerve, coming here on your own."], ["NICK", "I get that a lot."]], "end": [["NICK", "Envelope. Thank you."], ["RADIO", "Car nine, noise complaint at the ball court. One minute out."]], "cp": {"at": at(3, 2, -26, 32), "yaw": -PI * 0.5}},
				{"do": "load", "who": ["lefty", "ray", "third"], "in": "any", "clock": 80.0, "late": "THE PATROL CAR FOUND THEM", "text": "Get all three out of sight, in a car or a dumpster", "cp": {"at": at(3, 2, 0, 32)}, "begin": [["NICK", "Three of them. On a sidewalk. Under a light."]], "on": [{"loaded": 2, "say": [["NICK", "What do they feed you people?"]]}], "end": [["NICK", "Nobody here but me, officer."]]},
				{"do": "goto", "at": at(-2, 0, 14, 38), "r": 8.0, "stop": true, "text": "Take the envelope to Sal's warehouse", "begin": [["NICK", "It's light. It's always light."]], "on": [{"t": 2.0, "patrol": 1}], "cp": {"at": at(3, 2, 0, 32), "yaw": PI}},
				{"do": "end", "lines": [["SAL", "You're bleeding on my floor."], ["NICK", "Some of it's theirs."], ["SAL", "Where are they?"], ["NICK", "Out of your way."], ["SAL", "This is short."], ["NICK", "It was short when I got it."], ["SAL", "I know. I counted it before they did. Wanted to see if you'd tell me."]]},
			]
		5:
			return [
				{"do": "call", "lines": [["SAL", "Your brother drives a brown compact, right? Rust on the door?"], ["NICK", "What about it."], ["SAL", "It's by the park, east of you, and it's about to move. I want to know where it goes."], ["NICK", "You want me to follow my own brother."], ["SAL", "I want you to be the one who does it. Think about the alternative."]]},
				{"do": "enter", "car": "", "not_tow": true, "text": "Get in a car. Not the truck, he knows the truck", "cp": true},
				{"do": "goto", "car_at": "danny", "r": 42.0, "text": "Find Danny's brown compact by the park"},
				{"do": "tail", "car": "danny", "text": "Follow Danny. Not too close", "stops": [[1, 0], [1, 2], [-2, 2], [-2, -2], [-4, -2]], "not_tow": true, "cp": true, "dark": 1, "dark_say": [["NICK", "Nobody else on this street. He'll see my lights."]], "begin": [["NICK", "Come on, Danny. Go home."]], "end": [["NICK", "That's Costa's place. What are you doing at Costa's place?"]]},
				{"do": "beat", "who": [[Vector3.INF, "thug"], [Vector3.INF, "thug"]], "text": "Deal with Costa's men", "cp": true, "begin": [["COSTA'S MAN", "Hey. You. You lost?"]], "end": [["NICK", "Danny's gone. In the back door like he owns it."]]},
				{"do": "goto", "at": Vector3(5.6, 0, -39), "r": 9.0, "stop": true, "text": "Get back to the payphone"},
				{"do": "end", "lines": [["SAL", "Well?"], ["NICK", "Lost him. The fog."], ["SAL", "There's no fog tonight, Nick."], ["NICK", "Then I'm getting old."], ["SAL", "Two thousand, for trying. And Nick? Don't get old."]]},
			]
		6:
			return [
				{"do": "call", "lines": [["SAL", "Costa's got a delivery truck by the cold storage. Two hundred car stereos."], ["NICK", "Whose cars?"], ["SAL", "Some of them yours, probably."], ["SAL", "It goes to the building site on Pike. It's slow and it's loud, so don't be proud. Use the side streets."]]},
				{"do": "goto", "car_at": "mark", "r": 16.0, "text": "Find Costa's delivery truck", "cp": true},
				{"do": "beat", "who": [[at(3, -4, -7, 31.6), {"name": "guard"}], [at(3, -4, 5, 31.8), {"name": "other"}]], "text": "Deal with the two men at the truck", "begin": [["COSTA'S MAN", "Danny? You're early."], ["COSTA'S MAN", "You're not Danny."]], "end": [["NICK", "Half of it's still on the sidewalk. Of course it is."]]},
				{"do": "load", "what": "stereos", "in": "mark", "text": "Load the stereos into the truck", "tip": "Pick a box up, and put it in at the open back", "cp": {"at": at(3, -4, -10, 32)}, "on": [{"loaded": 4, "say": [["NICK", "Four car stereos, and my car doesn't have one."]]}]},
				{"do": "load", "who": ["guard"], "in": "mark", "text": "Somebody will find him there. Put him in with the stereos", "begin": [["NICK", "You too, pal."]]},
				{"do": "steal", "car": "mark", "text": "Steal the delivery truck", "wanted": 2, "end": [["NICK", "There goes the neighborhood."]]},
				{"do": "lose", "car": "mark", "name": "the truck", "cp": {"in": "mark", "wanted": 2}},
				{"do": "deliver", "min_hp": 40.0, "car": "mark", "name": "the truck", "at": at(-1, 4, 0, 37.6), "text": "Take the truck to the building site", "cp": {"in": "mark"}, "on": [{"gone": 120.0, "wake": "guard", "say": [["COSTA'S MAN", "Hello? Why am I with the stereos?"], ["NICK", "Go back to sleep."]]}]},
				{"do": "end", "lines": [["FOREMAN", "You drove that? In this?"], ["NICK", "It mostly drove me."], ["FOREMAN", "There's a man in here."], ["NICK", "He came with the stereos."], ["FOREMAN", "Sal says you're good for it now. Says you've got one more brother than you've got sense."], ["NICK", "Sal says a lot."]]},
			]
		7:
			return [
				{"do": "call", "lines": [["SAL", "Got a pencil? Wagon with the wood sides. White sports car. Orange muscle car, old one, loud."], ["NICK", "Three. In one night."], ["SAL", "Boat leaves at six. They all go to the alley."], ["NICK", "And after that?"], ["SAL", "After that you're on the home stretch, kid."]]},
				{"do": "steal", "car": "wagon", "text": "1 of 3: the wagon with wood sides", "cp": true},
				{"do": "deliver", "min_hp": 40.0, "car": "wagon", "name": "the wagon", "at": Vector3(0, 0, 2), "text": "1 of 3: bring the wagon to the alley", "leave": true, "end": [["NICK", "One."]]},
				{"do": "steal", "car": "sports", "text": "2 of 3: the white sports car", "wanted": 1, "owner": true, "cp": {"truck": "yard"}},
				{"do": "deliver", "min_hp": 40.0, "car": "sports", "name": "the sports car", "at": Vector3(0, 0, 2), "text": "2 of 3: bring the sports car to the alley", "leave": true, "end": [["NICK", "Two."]]},
				{"do": "enter", "car": "tow", "text": "3 of 3: get your tow truck. The muscle car is out driving", "cp": true, "begin": [["SAL", "The orange one's moving. Kid took it out for cigarettes. I had a hook put on your truck. Borrowed. I want it back."], ["NICK", "Take it while he's driving it. Sure. Why not."]]},
				{"do": "snatch", "car": "muscle", "top": 10.0, "stops": [[-2, -1], [-2, 1], [0, 1], [0, -1]], "text": "Snatch the orange muscle car while it moves", "wanted": 2, "cp": {"in": "tow"}, "tip": "Get right in front of it at its speed. The hook does the rest", "end": [["DRIVER", "Hey! What the... HEY! I'm IN here!"], ["NICK", "Three. With a kid in it."]]},
				{"do": "drop", "car": "muscle", "at": Vector3(0, 0, 38), "r": 13.0, "text": "3 of 3: leave the muscle car outside the alley", "cp": {"truck": "hooked", "wanted": 2}, "on": [{"gone": 90.0, "say": [["DRIVER", "My dad's a lawyer!"], ["NICK", "Then he'll want the overtime."]]}]},
				{"do": "end", "lines": [["SAL", "Three for three. The man in Jersey sends his love."], ["NICK", "Eleven thousand left."], ["SAL", "Listen to you. Counting."], ["NICK", "Somebody has to."]]},
			]
		8:
			return [
				{"do": "call", "lines": [["SAL", "Costa's bagman does his rounds tonight. White sports car. He keeps the book on the passenger seat."], ["NICK", "What do you want with Costa's book?"], ["SAL", "Reading. I left you something quick outside your yard."], ["SAL", "Run him off the road, Nick. Politely."]]},
				{"do": "enter", "car": "loan", "text": "Take the black coupe outside your yard", "cp": true},
				{"do": "plates", "car": "loan", "from": "donor", "text": "Swap its plates for the ones on the gray hatchback behind it", "tip": "Stand behind a car and hold the key to take its plates off", "begin": [["NICK", "Costa's people know this car. Not tonight they don't."]], "end": [["NICK", "Now you're a dentist's car."]]},
				{"do": "goto", "car_at": "bag", "r": 48.0, "text": "Find the bagman's white sports car", "need": "any"},
				{"do": "ram", "car": "bag", "who": "bagman", "text": "Ram the bagman until his car gives out", "begin": [["NICK", "Evening."]], "cp": {"in": "loan", "near": "bag"}, "end": [["BAGMAN", "Do you know whose book that is?"], ["NICK", "I'm told it's a good read."]]},
				{"do": "beat", "who": [], "text": "Take the book from the bagman", "end": [["NICK", "Costa, Costa... Danny. Paid. March the ninth."], ["NICK", "Paid. He's been paid since March."]]},
				{"do": "load", "who": ["bagman"], "in": "any", "text": "He knows your face now. Put him in the trunk", "cp": true, "begin": [["NICK", "You're coming to dinner."]], "wanted": 1},
				{"do": "unload", "who": ["bagman"], "at": Vector3(-50, 0, 33), "r": 11.0, "keep": ["bagman"], "text": "Leave him at the Blue Comet", "cp": true, "on": [{"gone": 60.0, "wake": "bagman"}], "end": [["NICK", "Try the pie."]]},
				{"do": "goto", "at": at(-2, 0, 14, 38), "r": 8.0, "stop": true, "text": "Take the book to Sal's warehouse", "cp": true},
				{"do": "end", "lines": [["SAL", "You read it?"], ["NICK", "I don't look in trunks. I don't read books."], ["SAL", "That's what I like about you."], ["NICK", "Seven left."], ["SAL", "One more job and you never hear this phone again."]]},
			]
		9:
			return [
				{"do": "call", "lines": [["SAL", "I need a police car."], ["NICK", "No you don't."], ["SAL", "There's a pair of them eats pie at the Blue Comet, every night, half past two. Keys in it. Who'd steal it?"], ["NICK", "Nobody. Nobody would steal it, Sal."], ["SAL", "Seven thousand. That's all of it. That's Danny, free and clear."]]},
				{"do": "goto", "car_at": "mark", "r": 12.0, "text": "Find the police car on Mercer", "cp": true},
				{"do": "steal", "car": "mark", "text": "Steal the police car", "end": [["NICK", "They're still on the pie. Nice and slow."]]},
				{"do": "goto", "at": at(-3, 0, 20, 40), "r": 26.0, "need": "any", "text": "Get out of the neighborhood. Drive like a cop", "cp": {"in": "mark"}, "begin": [["NICK", "There's a checkpoint. Naturally there's a checkpoint."], ["NICK", "I'm a policeman. I'm a tired policeman."]], "wanted": 3, "end": [["RADIO", "All units. All units. Somebody just... took Paulie's car."], ["NICK", "Oh, that's everybody."]]},
				{"do": "lose", "car": "mark", "name": "the police car", "text": "Lose every cop in the city", "cp": {"in": "mark", "wanted": 3}},
				{"do": "deliver", "min_hp": 40.0, "car": "mark", "name": "the police car", "at": Vector3(0, 0, 2), "text": "Bring the police car to the alley", "cp": {"in": "mark"}, "begin": [["NICK", "I'm never doing that again. I'm never doing any of this again."]]},
				{"do": "end", "lines": [["NICK", "That's thirty-six thousand. We're done."], ["SAL", "That's the thirty-six. Then there's the interest."], ["NICK", "Danny paid you in March. I saw the book."], ["SAL", "I thought you didn't read, Nick."], ["SAL", "Go home. Phone rings tomorrow, you pick it up. Same as always."]]},
			]
		10:
			return [
				{"do": "call", "lines": [["DANNY", "Nicky? It's me. Don't hang up."], ["NICK", "Where are you?"], ["DANNY", "Rivington towers, by the hotel. Sal's guys are downstairs. He knows you read it."], ["DANNY", "I paid him, Nicky. I sold everything. I thought he told you."], ["NICK", "Stay off the street. I'm bringing the truck."]]},
				{"do": "enter", "car": "tow", "text": "Get in your tow truck", "cp": true},
				{"do": "goto", "at": at(1, -3, 0, 36), "r": 24.0, "text": "Get to Danny at the towers"},
				{"do": "beat", "who": [[at(1, -3, -7, 32), {"name": "tony"}], [at(1, -3, 4, 32.4), {"name": "mick"}], [at(1, -3, 9, 31.8), {"name": "otto"}]], "text": "Deal with Sal's men", "begin": [["SAL'S MAN", "It's the brother. The other one."]], "cp": {"truck": at(1, -3, -24, 37), "at": at(1, -3, -24, 32), "yaw": -PI * 0.5}},
				{"do": "load", "who": ["tony", "mick", "otto"], "in": "tow", "where": "bed", "text": "Load Sal's men onto the truck", "cp": true, "begin": [["NICK", "Up you go. We're all going together."]], "end": [["NICK", "Three. I'm getting good at this. That's not a good thing."]]},
				{"do": "board", "who": "danny", "car": "tow", "text": "Pick up Danny in the tow truck", "end": [["DANNY", "Why are there people on the truck?"], ["NICK", "They needed a lift."], ["DANNY", "You look terrible."], ["NICK", "Where's Sal keep his car?"], ["DANNY", "Outside the warehouse. Why?"], ["NICK", "I've got his book. I'm going to leave it on his front seat."]]},
				{"do": "hook", "car": "sal", "text": "Hook up Sal's burgundy town car", "hint": "Back up to either end of the car and stop", "guards": 2, "wanted": 2, "cp": true, "end": [["DANNY", "Nicky, that's Sal's car. That's SAL'S CAR."], ["NICK", "It's in a tow zone."]]},
				{"do": "drop", "car": "sal", "at": at(5, 0, 0, 38), "r": 14.0, "hot": true, "text": "Leave it outside the 7th Precinct", "cp": {"truck": "hooked", "danny": true, "wanted": 2}, "begin": [["DANNY", "Where are we taking it?"], ["NICK", "The police want something to look at."]], "on": [{"gone": 150.0, "wake": "mick", "say": [["DANNY", "Nicky. One of them's sitting up."], ["NICK", "Tell him to hold on."]]}]},
				{"do": "unload", "who": ["tony", "otto"], "at": at(5, 0, 0, 36), "r": 22.0, "text": "Leave Sal's men with the car", "cp": true, "begin": [["NICK", "Them too. It's a package."]]},
				{"do": "end", "lines": [["DANNY", "That's it? We just leave it?"], ["NICK", "Costa's book on the seat, Sal's name on the papers, two hundred stereos to explain."], ["DANNY", "They'll come looking for us."], ["NICK", "They'll be busy."], ["DANNY", "...I'm sorry, Nicky."], ["NICK", "I know. You hungry? Blue Comet's open."]]},
			]
	return []


static func people(night: int) -> Dictionary:
	match night:
		2: return {"owner": {"look": ["brown", {}], "at": at(3, -1, 11.5, 31.2), "yaw": PI * 0.6}}
		10: return {"danny": {"look": ["denim", {}], "at": at(1, -3, 1, 31.4), "yaw": PI}}
	return {}


static func goods(night: int) -> Dictionary:
	match night:
		2: return {"suitcase": {"id": "case", "n": 1, "in": ["mark", "back"], "name": "suitcase", "hot": false}}
		6: return {"stereos": {"id": "cardboard_box_01", "n": 8, "at": at(3, -4, 0.5, 31.0), "along": Vector3.RIGHT, "deep": Vector3.BACK, "name": "box of stereos"}}
	return {}


static func checks(night: int) -> Array:
	match night:
		9: return [[-1, 0, Vector3(0, 0, 40), Vector3(-1, 0, 0)]]
	return []
