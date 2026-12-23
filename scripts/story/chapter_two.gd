class_name ChapterTwo
## Nights 11 to 25: Costa wants his book back, and then he wants fifty-five thousand dollars. See Nights for how places and steps are written down.
const PORCH := Vector3(-534.5, 0, -191.8)     # the pavement outside Costa's office, W 96 St


static func at(cx: int, cz: int, x: float, z: float) -> Vector3:
	return Nights.at(cx, cz, x, z)


static func kerb(kind: String, cx: int, cz: int, x: float, side: int, color: Color, opts := {}) -> Dictionary:
	return Nights.kerb(kind, cx, cz, x, side, color, opts)


## A car on the road, facing east (1) or west (-1), with somebody at the wheel.
static func road(kind: String, cx: int, cz: int, x: float, way: int, color: Color, look: Array, opts := {}) -> Dictionary:
	return {"kind": kind, "at": Transform3D(Basis(Vector3.UP, -PI * 0.5 * way), at(cx, cz, x, 40.0 + 1.8 * way) + Vector3.UP * 0.05), "color": color, "opts": opts, "driver": look}


## A car standing in the tow yard, nose to the middle.
static func yard(kind: String, x: float, z: float, yaw: float, color: Color, opts := {}) -> Dictionary:
	return {"kind": kind, "at": Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0.05, z)), "color": color, "opts": opts}


static func cars(night: int) -> Dictionary:
	var black := Color(0.008, 0.008, 0.011)
	match night:
		11:
			return {
				"van": kerb("minivan", 2, 1, -36.0, -1, Color(0.10, 0.16, 0.20), {"age": 0.6, "open": true}),
				"one": yard("sedan", 7.4, -27.0, -PI * 0.5, Color(0.20, 0.16, 0.09), {"age": 0.8, "open": true}),
				"two": yard("yacht", 7.6, -23.6, -PI * 0.5, Color(0.05, 0.09, 0.07), {"age": 0.6, "open": true}),
				"three": yard("luxury", 7.6, -20.2, -PI * 0.5, black, {"age": 0.1, "open": true}),
				"four": yard("coupe", 7.4, -16.8, -PI * 0.5, Color(0.22, 0.03, 0.02), {"age": 0.7, "open": true}),
			}
		12:
			return {"van": road("van", 5, 0, -4.0, -1, Color(0.30, 0.31, 0.32), ["guard", {}], {"age": 0.2})}
		13:
			return {"loan": yard("sedan", 8.0, -24.0, -PI * 0.5, Color(0.11, 0.12, 0.10), {"age": 0.6, "open": true})}
		14:
			return {"loan": kerb("yacht", -2, 0, 8.0, 1, Color(0.06, 0.03, 0.02), {"age": 0.4, "open": true})}
		16:
			return {"dentist": kerb("roadster", 1, -3, 10.0, 1, Color(0.36, 0.02, 0.02), {"age": 0.0, "open": true})}
		17:
			return {"mover": kerb("boxtruck", 2, 2, 6.0, 1, Color(0.38, 0.36, 0.30), {"age": 0.5, "open": true})}
		19:
			return {"loan": yard("wagon", 8.2, -24.0, -PI * 0.5, Color(0.10, 0.11, 0.13), {"age": 0.5, "open": true})}
		20:
			return {
				"first": yard("sedan", 7.06, 19.6, 0.0, Color(0.16, 0.15, 0.13), {"age": 0.4, "open": true}),
				"second": yard("coupe", 13.7, 19.6, 0.0, Color(0.03, 0.06, 0.16), {"age": 0.2, "open": true}),
				"third": yard("exec", 20.34, 19.6, 0.0, Color(0.09, 0.10, 0.10), {"age": 0.0, "open": true}),
			}
		21:
			return {
				"wanted": kerb("luxury", 2, -1, -14.0, 1, black, {"age": 0.05, "open": true}),
				"clean": kerb("luxury", 2, -1, -5.0, 1, black, {"age": 0.05, "open": true}),
				"spare": kerb("luxury", 2, -1, 4.0, 1, black, {"age": 0.05, "open": true}),
			}
		24:
			return {"danny": {"kind": "compact", "at": Transform3D(Basis(Vector3.UP, PI * 0.5), at(1, 0, -20.0, 38.2) + Vector3.UP * 0.05), "color": Color(0.20, 0.15, 0.09), "opts": {"age": 0.7}, "driver": ["denim", {}]}}
		25:
			return {"danny": {"kind": "compact", "at": Transform3D(Basis(Vector3.UP, PI * 0.5), at(-4, -2, -14.0, -41.8) + Vector3.UP * 0.05), "color": Color(0.20, 0.15, 0.09), "opts": {"age": 0.7}, "driver": ["denim", {}]}}
	return {}


static func people(night: int) -> Dictionary:
	match night:
		11: return {
			"danny": {"look": ["denim", {}], "at": Vector3(14.5, 0.1, -20.5), "yaw": -PI * 0.5},
			"woman": {"look": ["woman", {}], "at": at(2, 1, -39.5, -31.6), "yaw": 0.0, "woman": true},
			"messenger": {"look": ["brown", {"beanie": true}], "at": Vector3(12.0, 0.1, -20.2), "yaw": -PI * 0.5}}
		13: return {"costa": {"look": ["coat", {}], "at": PORCH, "yaw": 0.0}}
		14: return {"vince": {"look": ["jacket", {}], "at": at(-2, 0, 3.0, 31.6), "out": true, "pinned": true}}
		16: return {"dentist": {"look": ["coat", {}], "at": at(1, -3, 14.0, 31.6), "yaw": PI * 0.5}}
		17: return {"danny": {"look": ["denim", {}], "at": at(2, 2, 12.5, 31.8), "yaw": PI * 0.5}}
		24: return {"danny": {"look": ["denim", {}], "at": at(-4, -2, 40.0, -31.8), "yaw": PI * 0.5}}
		25: return {"danny": {"look": ["denim", {}], "at": at(-4, 3, 0.0, 31.6)}}
	return {}


static func goods(night: int) -> Dictionary:
	match night:
		12: return {
			"book": {"id": "evidence", "n": 1, "in": ["van", "back"], "name": "evidence box 7141"},
			"boxes": {"id": "evidence", "n": 4, "in": ["van", "back"], "names": ["evidence box 7114", "evidence box 7411", "evidence box 1741", "evidence box 7144"]}}
		13: return {"pages": {"id": "book", "n": 1, "at": Vector3(13.4, 0.15, -10.2), "name": "Costa's book"}}
		17: return {"crates": {"id": "wooden_crate_01", "n": 13, "at": at(2, 2, -9.0, 31.0), "along": Vector3.RIGHT * 1.3, "deep": Vector3.BACK, "name": "crate"}}
		19: return {"cake": {"id": "cake", "n": 1, "at": Vector3(13.4, 0.15, -10.2), "name": "birthday cake", "hot": false}}
	return {}


static func checks(night: int) -> Array:
	match night:
		13: return [[-1, -1, Vector3(0, 0, 40), Vector3(-1, 0, 0), {"strict": true}], [-3, -2, Vector3(0, 0, 40), Vector3(-1, 0, 0)], [-2, -2, Vector3(-66, 0, 0), Vector3(0, 0, -1)]]
		21: return [[4, 0, Vector3(0, 0, -40), Vector3(1, 0, 0)]]
	return []


static func steps(night: int) -> Array:
	match night:
		11:
			return [
				{"do": "call", "lines": [["DANNY", "Kessler Towing, this is, uh. This is Danny."], ["NICK", "I know who it is. The office is thirty feet from this phone."], ["DANNY", "A lady broke down on Ludlow. By the corner fruit. I wrote it on my hand."], ["NICK", "Then get in the truck. Bring the hand."]]},
				{"do": "board", "who": "danny", "car": "tow", "text": "Pick Danny up in the yard", "cp": true, "end": [["DANNY", "First day. Do I get a jacket?"], ["NICK", "No."]]},
				{"do": "hook", "car": "van", "text": "Hook up the broken-down minivan", "hint": "Back up to either end of the car and stop", "bring": ["woman"], "end": [["WOMAN", "It made a noise like my mother-in-law."], ["NICK", "And then it stopped?"], ["WOMAN", "The car did."]]},
				{"do": "drop", "car": "van", "at": Vector3(17, 0, -19), "text": "Tow the minivan to the yard", "cp": {"truck": "hooked", "danny": true}, "begin": [["DANNY", "This is nice. A legal one."], ["NICK", "Enjoy it."]], "on": [{"gone": 140.0, "say": [["DANNY", "I parked four cars today. I only hit one of them."], ["NICK", "Which one?"], ["DANNY", "All right, two."]]}]},
				{"do": "search", "cars": ["one", "two", "three", "four"], "right": "two", "text": "Something is knocking in one of the parked cars. Find the trunk", "cp": {"at": Vector3(12, 0, -19)}, "begin": [["DANNY", "Nicky. One of the cars is knocking."], ["NICK", "Cars don't knock."], ["DANNY", "This one does."]], "on": [{"t": 2.0, "bang": "two", "every": 4.5}], "wrong": [["NICK", "A spare tire and a sandwich. Old sandwich."], ["NICK", "Bowling shoes. Two left ones."], ["NICK", "Nothing. That's the first empty trunk I've seen this year."]], "end": [["MESSENGER", "Good evening. Could you help me up? My leg's asleep."]]},
				{"do": "talk", "bring": ["messenger"], "lines": [["NICK", "How long were you in there?"], ["MESSENGER", "Since lunch. I got in myself."], ["NICK", "Why?"], ["MESSENGER", "Mr. Costa wanted to be sure you'd listen. People hang up. Nobody hangs up on a trunk."], ["MESSENGER", "He'd like his book back."], ["NICK", "The police have it."], ["MESSENGER", "He knows. He'd still like it."]]},
				{"do": "beat", "who": [[Vector3(15.0, 0, -33.5), {"name": "paulie"}], [Vector3(20.5, 0, -33.5), {"name": "gus"}]], "text": "Deal with Sal's men at the gate", "cp": {"at": Vector3(14, 0, -19)}, "safe": ["messenger"], "begin": [["SAL'S MAN", "Sal says hello. From inside. He gets one call a week, and it's about you."], ["DANNY", "I'm going to be in the office."]], "end": [["MESSENGER", "You're quick. He'll be pleased."], ["NICK", "I'm tired. There's a difference."]]},
				{"do": "end", "lines": [["DANNY", "So that's bad, right?"], ["NICK", "Which part?"], ["DANNY", "The man in the trunk."], ["NICK", "He was polite. That's the bad part."], ["DANNY", "Do I come in tomorrow?"], ["NICK", "Bring a pencil."]]},
			]
		12:
			return [
				{"do": "call", "lines": [["COSTA", "Mr. Kessler. This is Costa. Is it too late to call?"], ["NICK", "It's half past two."], ["COSTA", "Then I'll be brief. My book leaves the Seventh Precinct tonight, in a gray van with no writing on it."], ["COSTA", "Box seven, one, four, one. I'd write that down."], ["NICK", "And if I don't?"], ["COSTA", "Then you'd have to remember it."]]},
				{"do": "plates", "car": "tow", "any": true, "text": "Put other plates on your tow truck. Any parked car will do", "cp": true, "tip": "Take a set of plates off a parked car, then fit them to the back of the truck", "end": [["NICK", "Good evening, officer. I'm a florist."]]},
				{"do": "enter", "car": "tow", "text": "Get in your tow truck", "cp": true, "begin": [["NICK", "Costa's hook is on the truck. He sent it with a card. The card says thank you."]]},
				{"do": "goto", "car_at": "van", "r": 70.0, "text": "Find the gray van outside the 7th Precinct"},
				{"do": "snatch", "car": "van", "top": 9.5, "stops": [[5, 0], [5, 2], [2, 2], [2, 0]], "text": "Take the van while it moves", "wanted": 2, "cp": {"in": "tow"}, "begin": [["NICK", "One driver. Two coffees. All right."]], "end": [["DRIVER", "Dispatch, I'm... I think I'm being towed."], ["RADIO", "Say again?"], ["DRIVER", "I'm moving and I'm not doing it."]]},
				{"do": "hide", "t": 12.0, "car": "tow", "text": "Get off the street with the van and turn the lights off", "cp": {"truck": "hooked", "wanted": 2}, "on": [{"t": 25.0, "say": [["DRIVER", "I have two coffees in here, if anybody wants to talk about this."]]}], "end": [["NICK", "Now. Seven, one, something."]]},
				{"do": "take", "what": "book", "not": "boxes", "near": "van", "show": false, "text": "Find the right box in the back of the van", "cp": {"truck": "hooked"}, "wrong": [["NICK", "Somebody's shoes. Evidence of shoes."], ["NICK", "Forty wallets. None of them mine."], ["NICK", "A parrot cage. No parrot."], ["NICK", "Close. Not it."]], "end": [["NICK", "Seven, one, four, one. Hello again."]]},
				{"do": "load", "what": "book", "in": "tow", "text": "Put the box in your truck", "cp": true},
				{"do": "goto", "at": Vector3(17, 0, -19), "r": 11.0, "stop": true, "text": "Bring the book home to the yard", "on": [{"t": 2.0, "wanted": 1, "say": [["RADIO", "Be advised, the suspect may be a florist."]]}]},
				{"do": "end", "lines": [["DANNY", "Is that it? It's smaller than I remember."], ["NICK", "When did you see it?"], ["DANNY", "You showed me. In the truck."], ["NICK", "No I didn't."], ["DANNY", "...You talked about it a lot."]]},
			]
		13:
			return [
				{"do": "call", "lines": [["COSTA", "You have it. I heard it on the radio. You have a gift, Mr. Kessler."], ["NICK", "Come and get it."], ["COSTA", "I don't cross town in this weather. You do."], ["COSTA", "They've put men on the corners tonight. One lot looks in every trunk. I don't know which. Isn't that annoying?"]]},
				{"do": "load", "what": "pages", "in": "loan", "where": "back", "text": "Put Costa's book in the trunk of the green sedan", "cp": true, "tip": "Officers can see what lies on a seat. A closed trunk only gets opened if something makes them wonder"},
				{"do": "goto", "at": at(-4, -2, 0.0, -38.0), "r": 14.0, "stop": true, "need": "any", "cargo": ["pages", 1], "car": "loan", "lost": "YOU LOST THE BOOK", "text": "Take the book across town to Costa", "cp": {"in": "loan"}, "begin": [["DANNY", "Stay off W 94, Nicky. They're opening everything there."], ["NICK", "Who told you that?"], ["DANNY", "A guy."]], "on": [{"gone": 190.0, "crew": {"who": "SAL'S MAN", "say": "Sal wants that book worse than you do!", "kind": "yacht", "color": Color(0.10, 0.012, 0.014)}, "say": [["NICK", "Sal's still got friends. Two of them, by the look of it."]]}, {"gone": 420.0, "bolt": true, "say": [["RADIO", "All checkpoints. Weather's getting worse. Nobody's going home."]]}], "end": [["NICK", "Dry side up. Let's get this over with."]]},
				{"do": "take", "what": "pages", "text": "Take the book out of the trunk", "cp": true},
				{"do": "unload", "what": "pages", "at": PORCH, "r": 5.0, "bring": ["costa"], "text": "Give Costa his book"},
				{"do": "end", "lines": [["COSTA", "One hundred and eighty pages. Thank you."], ["COSTA", "Somebody read this."], ["NICK", "Somebody did."], ["COSTA", "Then you know what it cost me. The truck, the cars, the men. I make it fifty-five thousand dollars."], ["NICK", "I just finished paying thirty-six."], ["COSTA", "Yes. To Sal. I was sorry to hear that."], ["COSTA", "Say hello to your brother. Three sugars, isn't it?"]]},
			]
		14:
			return [
				{"do": "call", "lines": [["COSTA", "One of Sal's collectors has been collecting from my people. He's having a rest now, outside Sal's old warehouse."], ["NICK", "A rest."], ["COSTA", "I'd like him to wake up at the far end of Bayard. By then he'll have thought about it."], ["COSTA", "I left a car with a large trunk. I find people appreciate the room."]]},
				{"do": "goto", "at": at(-2, 0, 8, 36), "r": 16.0, "text": "Go to Sal's old warehouse", "cp": true},
				{"do": "load", "who": ["vince"], "in": "loan", "where": "back", "text": "Put the collector in the trunk of the brown sedan", "cp": {"at": at(-2, 0, 0, 32)}, "end": [["NICK", "I tow cars. I used to tow cars."]]},
				{"do": "goto", "at": at(4, -3, 0, 37.0), "r": 12.0, "stop": true, "need": "any", "keep": ["vince"], "text": "Drive him to the far end of Bayard Avenue", "cp": {"in": "loan"}, "tip": "If he wakes up, the radio covers some of the noise. Hard knocks wake him sooner", "on": [{"gone": 200.0, "check": 230.0, "say": [["RADIO", "Checkpoints until four. Bring a sandwich."]]}, {"gone": 330.0, "wake": "vince", "say": [["NICK", "Not now. Anytime but now."]]}, {"gone": 400.0, "say": [["NICK", "Two minutes, pal. I'm a very slow taxi."]]}]},
				{"do": "unload", "who": ["vince"], "at": at(4, -3, 0, 33.0), "r": 16.0, "text": "Let him out", "cp": true, "begin": [["NICK", "End of the line."]]},
				{"do": "end", "lines": [["COSTA", "Did he say anything?"], ["NICK", "Most of it was knocking."], ["COSTA", "Three thousand off what you owe. You see? With me it's arithmetic."], ["NICK", "Sal used to say we were closer."], ["COSTA", "Sal couldn't count."]]},
			]
		15:
			return [
				{"do": "call", "lines": [["COSTA", "There's a cash machine in the wall of a pawnshop on Harlan. The pawnshop owes me the wall."], ["NICK", "You want the money out of it."], ["COSTA", "I want it, Mr. Kessler. The whole thing. You have a cable."], ["NICK", "It won't fit in the truck."], ["COSTA", "Then it will have to keep up."]]},
				{"do": "enter", "car": "tow", "text": "Get in your tow truck", "cp": true},
				{"do": "crime", "crime": "rip", "cp": true, "opts": {"at": at(-1, 2, 22.8, -30.0), "out": Vector3(0, 0, -1), "sort": "machine", "name": "the cash machine", "sign": "MONEY 24 HRS", "worth": 1.0, "wanted": 2, "drag": Vector3(17, 0, -19), "drag_text": "Drag it home to the yard", "torn_say": [["NICK", "Oh, that's loud. That's very loud."], ["RADIO", "We have a report of a cash machine heading north."], ["RADIO", "Heading?"], ["RADIO", "North."]]}, "on": [{"gone": 1.0, "say": [["NICK", "Steady. Too soft and it stays, too hard and the cable goes."]]}]},
				{"do": "end", "lines": [["DANNY", "Nicky, there's a groove in the street. It goes all the way to our gate."], ["NICK", "It's raining. It'll fill up."], ["DANNY", "Somebody taped a note on this. Out of order since Tuesday."], ["NICK", "...Call Costa."], ["DANNY", "He says he knows. He says it's the principle."]]},
			]
		16:
			return [
				{"do": "call", "lines": [["COSTA", "I have a friend who is a dentist. He has a red roadster he can't afford, and good insurance."], ["NICK", "So he wants it stolen."], ["COSTA", "He wants it to have been an accident. You were never in it. Nobody was in it."], ["NICK", "Cars don't crash with nobody in them."], ["COSTA", "You'd be surprised what a form will accept."]]},
				{"do": "goto", "car_at": "dentist", "r": 16.0, "bring": ["dentist"], "text": "Meet the dentist by the Rivington towers", "cp": true, "end": [["DENTIST", "Be gentle with her. No. Don't. You know what I mean."]]},
				{"do": "steal", "car": "dentist", "text": "Take the dentist's roadster. The keys are in it", "cp": true},
				{"do": "crime", "crime": "insurance", "cp": {"in": "dentist"}, "opts": {"car": "dentist", "way": "place", "to": at(-1, 4, 0, 38.0), "place": "the building site on Pike, where the road is bad", "wreck_say": [["NICK", "Oops."]]}, "begin": [["DENTIST", "One more thing! My wife may have also hired somebody!"], ["NICK", "To do what?"], ["DENTIST", "The same thing!"]], "on": [{"gone": 130.0, "crew": {"who": "WIFE'S MAN", "say": "Lady paid me to wreck that car! Get out of my car!", "kind": "pickup", "color": Color(0.05, 0.10, 0.16)}, "say": [["NICK", "There he is. The competition."]]}]},
				{"do": "goto", "at": Vector3(5.6, 0, -39), "r": 9.0, "need": "any", "stop": true, "text": "Get another car and go back to the payphone", "cp": true},
				{"do": "end", "lines": [["COSTA", "He's very upset. He cried on the phone."], ["NICK", "Good crying?"], ["COSTA", "Eleven thousand dollars' worth. His wife wants to know who did it so well."], ["NICK", "Tell her the road was bad."], ["COSTA", "I told her that. She'd like your number."]]},
			]
		17:
			return [
				{"do": "call", "lines": [["DANNY", "Nicky, Costa called the office. Storage place on Ludlow. Thirteen crates, one truck, and the manager's back at three."], ["NICK", "Why didn't he call me?"], ["DANNY", "He had the office number. He just had it."], ["NICK", "What's in the crates?"], ["DANNY", "He said heavy."]]},
				{"do": "goto", "at": at(2, 2, 6, 38), "r": 18.0, "text": "Go to the storage building", "bring": ["danny"], "cp": true},
				{"do": "load", "what": "crates", "in": "mover", "text": "Load the crates into the box truck", "clock": 280.0, "late": "THE MANAGER CAME BACK", "cp": {"at": at(2, 2, 2, 32)}, "tip": "Carry them in at the open back. Shut it before you drive", "begin": [["DANNY", "I'd help, but my back."], ["NICK", "What's wrong with your back?"], ["DANNY", "Crates."]], "on": [{"loaded": 5, "say": [["DANNY", "You lift with your legs, right? I read that."]]}, {"loaded": 8, "clock": 85.0, "say": [["DANNY", "That's the manager's car. That's him. He's early!"], ["NICK", "How early?"], ["DANNY", "Now early!"]]}], "end": [["NICK", "Shut the back. Shut it properly."]]},
				{"do": "goto", "at": at(-3, -4, 0, 37.5), "r": 12.0, "stop": true, "need": "any", "car": "mover", "cargo": ["crates", 10], "text": "Take the crates uptown. Don't lose more than three", "wanted": 0, "cp": {"in": "mover"}, "on": [{"gone": 25.0, "wanted": 1, "say": [["RADIO", "Storage manager on Ludlow says somebody stole a room."]]}, {"gone": 300.0, "check": 180.0}]},
				{"do": "end", "lines": [["MAN", "Thirteen?"], ["NICK", "Count them."], ["MAN", "You didn't look inside?"], ["NICK", "I don't look in crates."], ["MAN", "Accordions. Mr. Costa likes accordions."], ["NICK", "...That's the worst thing I've ever carried."]]},
			]
		18:
			return [
				{"do": "call", "lines": [["DANNY", "I had an idea."], ["NICK", "No."], ["DANNY", "You know how we tow cars that are parked wrong? What if we tow the ones that are parked right?"], ["NICK", "Danny."], ["DANNY", "Costa likes it. He said it showed initiative."], ["NICK", "When did you talk to Costa?"], ["DANNY", "He called. The office. You were out."]]},
				{"do": "enter", "car": "tow", "text": "Get in your tow truck", "cp": true},
				{"do": "crime", "crime": "scam", "cp": true, "opts": {"spots": [[Transform3D(Basis(Vector3.UP, PI * 0.5), at(1, 0, -30, 35.25)), "sedan", Color(0.16, 0.18, 0.20)], [Transform3D(Basis(Vector3.UP, PI * 0.5), at(1, 0, -21, 35.25)), "wagon", Color(0.20, 0.17, 0.12)], [Transform3D(Basis(Vector3.UP, PI * 0.5), at(1, 0, -12, 35.25)), "luxury", Color(0.03, 0.04, 0.03)]], "owners": ["broke", "angry", "cop"], "names": {"broke": "NURSE", "angry": "OWNER", "cop": "JUDGE"}, "looks": {"broke": ["woman", {}], "angry": ["denim", {}], "cop": ["coat", {}]}, "lines": {"broke": "I'm a nurse. I start in twenty minutes. How much?", "angry": "I measured it! Eleven feet from the hydrant! I have a tape!", "cop": "Good evening. I'm Judge Halloran. I was at the opera."}, "cop_line": "Thank you. I'll see you in the morning. You'll be the one standing up.", "each": [["DANNY", "One! She never saw it coming. It was parked beautifully."], ["DANNY", "Two. This one had a ticket on it. Paid."], ["DANNY", "Three. Smells like cigars. Who keeps a robe in the car?"]], "text": "Tow the legally parked cars on Mercer"}, "begin": [["DANNY", "Low, fair, or outrageous. I made a sign."]]},
				{"do": "end", "lines": [["NICK", "A judge, Danny."], ["DANNY", "He was parked very well."], ["NICK", "We're not doing that again."], ["DANNY", "Costa says it's four and a half thousand for the week. He's got a system. First Friday, third Friday."], ["NICK", "You know a lot about his Fridays."], ["DANNY", "It was on the calendar. In the... he told me."]]},
			]
		19:
			return [
				{"do": "call", "lines": [["COSTA", "It's my mother's birthday. She's ninety. There is a cake at your office."], ["NICK", "I steal cars for you. Now I deliver cakes."], ["COSTA", "This is the important one. She's at the Tillary towers, and she stays up."], ["COSTA", "If it arrives in pieces, Mr. Kessler, I'll take it as a comment."]]},
				{"do": "load", "what": "cake", "in": "loan", "text": "Put the cake in the wagon", "cp": true},
				{"do": "goto", "at": at(-2, 0, -40, 40), "r": 30.0, "need": "any", "car": "loan", "cargo": ["cake", 1], "lost": "THE CAKE IS ON THE STREET", "text": "Drive the cake west to the Tillary towers", "cp": {"in": "loan"}, "end": [["NICK", "There go the lights. All of them."], ["RADIO", "Power's out from Market to Ridge. All cars, watch for looters. Watch for anything."]], "wanted": 0},
				{"do": "goto", "at": at(-3, 1, 0, 40), "r": 22.0, "need": "any", "car": "loan", "cargo": ["cake", 1], "lost": "THE CAKE IS ON THE STREET", "dark": true, "text": "Cross the blackout with your lights off", "tip": "Your headlights are the only ones for ten blocks. Turn them off", "cp": {"in": "loan"}, "on": [{"t": 0.0, "bolt": true, "power": false}, {"t": 6.0, "patrol": 1}, {"gone": 90.0, "patrol": 1, "say": [["NICK", "They've got spotlights. I've got a cake."]]}]},
				{"do": "hide", "t": 16.0, "text": "They're searching this street. Get off it and wait in the dark", "cp": {"in": "loan", "wanted": 1}, "begin": [["RADIO", "Wagon, no lights, westbound. Let's have a look at him."]], "on": [{"t": 0.0, "wanted": 1, "patrol": 1}, {"t": 8.0, "bolt": true}, {"t": 20.0, "say": [["NICK", "Nobody here. Just a wagon and a birthday."]]}]},
				{"do": "goto", "at": at(-4, 1, 0, 37.6), "r": 11.0, "stop": true, "need": "any", "car": "loan", "cargo": ["cake", 1], "lost": "THE CAKE IS ON THE STREET", "dark": true, "text": "Bring the cake to the towers", "cp": {"in": "loan"}},
				{"do": "take", "what": "cake", "text": "Take the cake out", "cp": true},
				{"do": "unload", "what": "cake", "at": at(-4, 1, 0, 32.0), "r": 6.0, "text": "Leave the cake at the door", "end": [["NICK", "Happy birthday, whoever you are."]]},
				{"do": "end", "lines": [["COSTA", "She says it leans."], ["NICK", "It's a city cake."], ["COSTA", "She ate three pieces by candlelight. She said it was like the old country."], ["COSTA", "Five thousand. You drive well in the dark, Mr. Kessler. Most people need to see where they're going."]]},
			]
		20:
			return [
				{"do": "call", "lines": [["COSTA", "There are three cars in your garage. By sunrise I'd like there to be none."], ["NICK", "Where'd they come from?"], ["COSTA", "Different people. Now they're going to different people. In boxes."], ["DANNY", "I got the tools out, Nicky! I labeled them!"], ["NICK", "Danny, get off the extension."]]},
				{"do": "goto", "at": Garage.DOOR, "r": 14.0, "text": "Go to the garage behind the office", "cp": true},
				{"do": "crime", "crime": "chop", "cp": true, "opts": {"cars": ["first", "second", "third"], "only": ["door", "wheel", "engine"], "most": 6, "text": "Strip the car", "back": "third", "arrive": [["DANNY", "Start with the sedan. Doors, wheels, engine, onto the bench."], ["DANNY", "Second one. Same again. You've got grease on your grease."], ["DANNY", "Last one's nice. Hardly any miles. There's a rosary on the mirror."]], "each": [["NICK", "One. Never liked that model."], ["NICK", "Two."], ["NICK", "Three."]], "back_say": [["DANNY", "Nicky. The papers in this one."], ["NICK", "What about them?"], ["DANNY", "It's Mrs. Costa's. The mother."], ["NICK", "..."], ["DANNY", "She's ninety, Nicky. He's scared of her. Everybody's scared of her."], ["NICK", "Put it back. Put it all back."]], "back_text": "Put Mrs. Costa's car back together", "whole_say": [["NICK", "That's every piece. I think that's every piece."], ["DANNY", "What's this one?"], ["NICK", "Put it in your pocket."]]}},
				{"do": "end", "lines": [["COSTA", "My mother says her car has never run better."], ["NICK", "She takes care of it."], ["COSTA", "She says there is a new rattle. She likes it. It keeps her company."], ["COSTA", "Two cars, five thousand. I won't ask about the third."], ["NICK", "I wouldn't."]]},
			]
		21:
			return [
				{"do": "call", "lines": [["COSTA", "I own three black town cars. The police are looking for one of them. My nephew was driving, and he's eleven."], ["NICK", "Which one is it?"], ["COSTA", "The first in the row. By the hotel, on W 94."], ["COSTA", "I'd like them to find it, Mr. Kessler. I'd just like it to be a different one."]]},
				{"do": "goto", "car_at": "wanted", "r": 18.0, "text": "Find the three black town cars", "cp": true, "end": [["NICK", "One, two, three. Like a funeral with no guest of honor."]]},
				{"do": "plates", "car": "wanted", "from": "clean", "trade": true, "text": "Put the second car's plates on the first", "tip": "The plates that come off stay in your hands. They have to go somewhere", "cp": true, "on": [{"t": 0.0, "hot": "wanted"}]},
				{"do": "plates", "car": "clean", "from": "wanted", "text": "Now put the wanted plates on the second", "cp": true, "end": [["NICK", "Congratulations. You're wanted."]]},
				{"do": "steal", "car": "wanted", "text": "Get in the first car. It's clean now", "cp": true},
				{"do": "goto", "at": at(5, -1, 0, 40.0), "r": 20.0, "need": "any", "car": "wanted", "text": "Drive it past the checkpoint on W 94", "cp": {"in": "wanted"}, "begin": [["NICK", "Black town car. Yes, officer. There's a lot of them about."]], "end": [["RADIO", "We got it! Black town car, outside the hotel, plates match!"], ["RADIO", "There's nobody in it."], ["RADIO", "Then sit on it!"]], "wanted": 0},
				{"do": "lose", "car": "wanted", "name": "the town car", "text": "Somebody can count. Lose them", "cp": {"in": "wanted", "wanted": 2}, "begin": [["RADIO", "Hold on. There's another one. Why is there another one?"]], "on": [{"t": 0.0, "wanted": 2}]},
				{"do": "plates", "car": "wanted", "any": true, "text": "Put a third set of plates on it. Any parked car", "cp": true, "begin": [["NICK", "All right. Who else wants to be a town car?"]]},
				{"do": "deliver", "min_hp": 40.0, "car": "wanted", "name": "the town car", "at": at(-4, -2, 0, -37.5), "text": "Take the town car to Costa", "cp": {"in": "wanted"}},
				{"do": "end", "lines": [["COSTA", "They have the wrong car, with the right plates, and nobody in it."], ["NICK", "They seemed happy."], ["COSTA", "They took fingerprints off a car that has only ever been to church."], ["COSTA", "Five and a half. My nephew sends his thanks. He's grounded."]]},
			]
		22:
			return [
				{"do": "call", "lines": [["COSTA", "Tonight you collect. Five shops on Mercer. They know the amount. They're regulars."], ["NICK", "Mercer. That's my street."], ["COSTA", "Yes. They'll be glad to see somebody they know."], ["NICK", "Which five?"], ["COSTA", "Start with the bar. End with the diner."]]},
				{"do": "crime", "crime": "protection", "cp": true, "opts": {"cell": Vector2i(0, 0), "rivals": 3, "rival_line": ["SAL'S MAN", "This is Sal's block. It's always been Sal's block."], "text": "Collect from the shops on Mercer", "shops": [
					{"at": Vector3(31, 0.15, 30), "out": Vector3(0, 0, 1), "name": "the Rookery", "how": "pays", "who": "BARMAN", "look": ["worker", {}], "lines": ["Nicky? You're the collector now? ...Here. Take it. Have a drink some time."], "after": [["NICK", "One."]]},
					{"at": Vector3(51, 0.15, 30), "out": Vector3(0, 0, 1), "name": "the laundromat", "how": "short", "who": "LAUNDRY LADY", "look": ["woman2", {}], "lines": ["It's all in quarters. Your boss wants money, that's money."], "after": [["NICK", "Forty pounds of quarters."]]},
					{"at": Vector3(10, 0.15, 30), "out": Vector3(0, 0, 1), "name": "Orlo's deli", "how": "refuses", "who": "ORLO", "look": ["brown", {}], "lines": ["You bought your lunch here for nine years. No. Get out."], "after": [["NICK", "I'll have to find another deli."]]},
					{"at": Vector3(-29, 0.15, 30), "out": Vector3(0, 0, 1), "name": "Lucky 9 Liquor", "how": "brave", "who": "LUCKY", "look": ["denim", {}], "lines": ["You stole a coupe from right out front! I saw you! I told everybody!"], "after": [["NICK", "He did tell everybody."]]},
					{"at": Vector3(-50, 0.15, 30), "out": Vector3(0, 0, 1), "name": "the Blue Comet", "how": "nick", "who": "WAITRESS", "look": ["woman", {}], "ask": "Take out your own wallet", "lines": ["Hey, Nick. The usual? ...Oh. Oh, no. It's you. You're who they sent."], "after": [["NICK", "They already paid."], ["WAITRESS", "No we didn't."], ["NICK", "You paid."]]}]}},
				{"do": "goto", "at": at(-4, -2, 0, -37.5), "r": 11.0, "need": "any", "stop": true, "text": "Take the money to Costa", "cp": true, "on": [{"gone": 200.0, "crew": {"who": "SAL'S MAN", "say": "That's Sal's money!", "kind": "yacht", "color": Color(0.10, 0.012, 0.014)}}]},
				{"do": "end", "lines": [["COSTA", "All five. And the diner paid in wet twenties."], ["NICK", "It's raining."], ["COSTA", "The diner has never paid, Mr. Kessler. Not once. I send people to see what they'll do."], ["COSTA", "Six thousand. And here are your twenties."]]},
			]
		23:
			return [
				{"do": "call", "lines": [["COSTA", "A truck comes past the warehouses on W 91 tonight. Cigarettes. It doesn't stop, so don't ask it to."], ["NICK", "Whose is it?"], ["COSTA", "Nobody you'd want to apologize to. Use the hook. I've had it put back on."]]},
				{"do": "enter", "car": "tow", "text": "Get in your tow truck", "cp": true},
				{"do": "crime", "crime": "hijack", "cp": true, "opts": {"at": at(1, 2, 0, 40), "truck": "boxtruck", "color": Color(0.34, 0.36, 0.36), "stops": [[2, 3], [2, 4], [-1, 4], [-1, 2]], "top": 9.0, "cargo": "fish", "name": "cigarette truck", "wanted": 2, "limit": 210.0, "to": at(-3, -2, 0, 37.5), "taken_say": [["DRIVER", "Take it! Take it! I hate this truck!"], ["NICK", "That's not what they usually say."]], "reveal": [["NICK", "That's not cigarettes."], ["NICK", "That's fish. That's four hundred pounds of fish."], ["COSTA", "I see. Well. There's a restaurant. Before it warms up, Mr. Kessler."]], "sell_text": "Get the fish to the restaurant before it warms up"}},
				{"do": "end", "lines": [["COSTA", "The chef wept."], ["NICK", "Good or bad?"], ["COSTA", "He's making a soup. There will be soup for a month. Everybody is getting soup."], ["COSTA", "Seven thousand. One more and we're finished, you and I."], ["NICK", "My truck smells."], ["COSTA", "Yes. I can hear it."]]},
			]
		24:
			return [
				{"do": "call", "lines": [["NICK", "Kessler Towing. ...Danny? Pick up."], ["NICK", "Danny, it's nine hours past when you start."], ["COSTA", "Good evening, Mr. Kessler. I answer when it rings."], ["NICK", "Why are you in my office?"], ["COSTA", "I'm not. The line has been doing that. Tonight is the last payment. Your brother isn't in?"], ["NICK", "...He's sick."], ["COSTA", "Of course. The park, I think you'll find. He's just leaving."]]},
				{"do": "enter", "car": "", "not_tow": true, "text": "Get in a car he doesn't know", "cp": true},
				{"do": "goto", "car_at": "danny", "r": 42.0, "text": "Find Danny's brown compact by the park"},
				{"do": "tail", "car": "danny", "name": "danny", "park": -20.0, "not_tow": true, "text": "Follow Danny", "cp": true, "stops": [[1, 1], [-1, 1], [-1, -1], [-3, -1], [-3, -2]], "dark": 2, "dark_say": [["NICK", "I've done this before. I know this street."]], "begin": [["NICK", "You're not sick."]], "end": [["NICK", "He's parking. He's locking it. He never locks it."]]},
				{"do": "follow", "who": "danny", "text": "Follow him on foot. Keep back", "cp": true, "tip": "Walk, don't run, and stay well behind him", "path": [at(-4, -2, 26.0, -31.8), at(-4, -2, 4.0, -31.8), at(-4, -2, -6.5, -31.4)], "on": [{"t": 7.0, "say": [["NICK", "Go in the diner. Go in the laundry. Go anywhere else."]]}]},
				{"do": "talk", "lines": [["NICK", "That's Costa's door."], ["NICK", "He's got a key."], ["NICK", "He's hanging up his coat. He's got his own hook."]]},
				{"do": "goto", "at": Vector3(5.6, 0, -39), "r": 9.0, "need": "any", "stop": true, "text": "Go back to the payphone", "cp": true},
				{"do": "end", "lines": [["COSTA", "Seventy-five hundred. That's all of it. Fifty-five thousand dollars, Mr. Kessler. Paid."], ["NICK", "I didn't do anything tonight."], ["COSTA", "You followed a man and didn't speak to him. I know what that costs."], ["NICK", "How long has he worked for you?"], ["COSTA", "Ask him. I think he'd like to be asked."]]},
			]
		25:
			return [
				{"do": "call", "lines": [["NICK", "Pick up. Pick up, Danny."], ["DANNY", "...Nicky?"], ["NICK", "How's the coat hook?"], ["DANNY", "Oh, God."], ["NICK", "Stay there."], ["DANNY", "I can't. Nicky, I can't, I'm sorry, I have to go."]]},
				{"do": "enter", "car": "tow", "text": "Get in your tow truck", "cp": true},
				{"do": "goto", "car_at": "danny", "r": 60.0, "text": "Get to Costa's office before he leaves"},
				{"do": "catch", "car": "danny", "top": 17.0, "text": "Stay on Danny until he gives up. Don't hurt him", "cp": {"in": "tow"}, "begin": [["NICK", "Pull over, you idiot."]], "half": [["NICK", "You're out of gas. You're always out of gas."]], "end": [["DANNY", "Leave me alone, Nicky!"], ["NICK", "He's running. He's thirty-four years old and he's running."]]},
				{"do": "catch", "who": "danny", "path": [], "text": "Catch him on foot. Don't hurt him", "cp": true, "end": [["DANNY", "Okay. Okay. I can't... I can't breathe."], ["NICK", "Get in the truck. It's raining."]]},
				{"do": "board", "who": "danny", "car": "tow", "text": "Pick Danny up in the tow truck", "cp": true},
				{"do": "talk", "quiet": true, "lines": [["DANNY", "He bought it. My marker. In March. Costa bought it off Sal."], ["NICK", "The line in the book."], ["DANNY", "The ninth. I've worked for him since. Every day. Filing, mostly."], ["NICK", "Sal kept collecting. From me."], ["DANNY", "I didn't know. I swear, Nicky, not until you showed up with the book."], ["NICK", "And the cars I took off Costa?"], ["DANNY", "Every one. I had to stand there and tell him what was missing. And I knew who it was."], ["NICK", "You could have said."], ["DANNY", "You'd have stopped. And then he'd have had us both."], ["NICK", "..."], ["DANNY", "Say something."], ["NICK", "There's somebody behind us."]]},
				{"do": "goto", "at": Vector3(-50, 0, 37), "r": 12.0, "stop": true, "car": "tow", "safe": ["danny"], "text": "Get Danny out of here", "cp": true, "begin": [["DANNY", "That's Costa's car. They followed you. They followed you to me."]], "on": [{"t": 1.0, "crew": {"who": "COSTA'S MAN", "say": "He doesn't get to quit, Danny!"}}, {"gone": 220.0, "say": [["DANNY", "Where are we going?"], ["NICK", "Home. The long way."]]}]},
				{"do": "end", "lines": [["DANNY", "He won't let it go. He's polite about it, but he won't."], ["NICK", "I know."], ["DANNY", "So what do we do?"], ["NICK", "What do I do for a living, Danny?"], ["DANNY", "You tow cars."], ["NICK", "I take things away from people who stopped paying attention."]]},
			]
	return []
