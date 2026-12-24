class_name ChapterThree
## Nights 26 to 40: no debt left, and one man still collecting. See Nights for how places and steps are written down.
const PORCH := ChapterTwo.PORCH
const HOME := Vector3(-50, 0, 37)             # the kerb outside the Blue Comet


static func at(cx: int, cz: int, x: float, z: float) -> Vector3:
	return Nights.at(cx, cz, x, z)


static func kerb(kind: String, cx: int, cz: int, x: float, side: int, color: Color, opts := {}) -> Dictionary:
	return Nights.kerb(kind, cx, cz, x, side, color, opts)


static func road(kind: String, cx: int, cz: int, x: float, way: int, color: Color, look: Array, opts := {}) -> Dictionary:
	return ChapterTwo.road(kind, cx, cz, x, way, color, look, opts)


static func yard(kind: String, x: float, z: float, yaw: float, color: Color, opts := {}) -> Dictionary:
	return ChapterTwo.yard(kind, x, z, yaw, color, opts)


const BLACK := Color(0.008, 0.008, 0.011)
const GUARDS := ["guard", {}]


static func cars(night: int) -> Dictionary:
	match night:
		27:
			return {
				"i1": kerb("sedan", 5, 0, -34.0, 1, Color(0.16, 0.15, 0.13), {"age": 0.5, "open": true}),
				"i2": kerb("wagon", 5, 0, -25.0, 1, Color(0.20, 0.17, 0.10), {"age": 0.6, "open": true}),
				"i3": kerb("exec", 5, 0, -16.0, 1, Color(0.06, 0.07, 0.09), {"age": 0.1, "open": true}),
				"i4": kerb("coupe", 5, 0, -7.0, 1, Color(0.24, 0.03, 0.02), {"age": 0.7, "open": true}),
				"i5": kerb("yacht", 5, 0, 3.0, 1, Color(0.05, 0.10, 0.08), {"age": 0.6, "open": true}),
				"i6": kerb("euro", 5, 0, 13.0, 1, Color(0.16, 0.165, 0.17), {"age": 0.0, "open": true}),
				"i7": kerb("compact", 5, 0, 22.0, 1, Color(0.30, 0.28, 0.20), {"age": 0.8, "open": true}),
				"i8": kerb("personal", 5, 0, 31.0, 1, Color(0.12, 0.05, 0.09), {"age": 0.4, "open": true}),
			}
		28:
			return {"loan": yard("luxury", 8.0, -24.0, -PI * 0.5, Color(0.10, 0.10, 0.12), {"age": 0.2, "open": true})}
		29:
			return {"loan": yard("sedan", 8.0, -24.0, -PI * 0.5, Color(0.14, 0.13, 0.11), {"age": 0.7, "open": true})}
		30:
			return {
				"loan": yard("pickup", 8.0, -24.0, -PI * 0.5, Color(0.10, 0.14, 0.18), {"age": 0.7, "open": true}),
				"collector": road("garbage", -3, 5, 0.0, 1, Color(0.10, 0.17, 0.12), ["worker", {}], {"age": 0.7}),
			}
		31:
			return {"bus": kerb("citybus", 4, -3, 4.0, 1, Color(0.30, 0.32, 0.34), {"age": 0.9, "open": true})}
		32:
			return {"loan": kerb("yacht", -2, 0, 8.0, 1, Color(0.06, 0.03, 0.02), {"age": 0.4, "open": true})}
		33:
			return {
				"mine": kerb("turbo", 3, -1, -4.0, 1, Color(0.02, 0.05, 0.16), {"age": 0.0, "open": true}),
				"rival": road("gt", 3, -1, 8.0, 1, Color(0.30, 0.015, 0.01), ["jacket", {}], {"age": 0.0}),
			}
		35:
			return {"loan": {"kind": "wagon", "at": Transform3D(Basis.IDENTITY, at(-2, 0, -6.6, 11.5) + Vector3.UP * 0.2), "color": Color(0.20, 0.17, 0.12), "opts": {"age": 0.7, "open": true}}}
		36:
			return {"gift": yard("luxury", 8.0, -21.0, -PI * 0.5, Color(0.10, 0.012, 0.014), {"age": 0.0, "open": true})}
		37:
			return {
				"first": kerb("sedan", 4, 2, 0.0, 1, Color(0.16, 0.18, 0.20), {"age": 0.5, "open": true}),
				"second": kerb("van", 2, 1, 14.0, -1, Color(0.32, 0.31, 0.28), {"age": 0.6, "open": true}),
			}
		38:
			return {"loan": yard("wagon", 8.2, -24.0, -PI * 0.5, Color(0.10, 0.11, 0.13), {"age": 0.5, "open": true})}
		39:
			return {
				"costa": road("luxury", 2, -3, 0.0, -1, BLACK, ["coat", {}], {"age": 0.0}).merged({"stay": true}),
				"front": road("exec", 2, -3, -14.0, -1, Color(0.03, 0.03, 0.035), GUARDS, {"age": 0.1}),
				"back": road("exec", 2, -3, 14.0, -1, Color(0.03, 0.03, 0.035), GUARDS, {"age": 0.1}),
				"tail": road("bigsuv", 2, -3, 28.0, -1, Color(0.02, 0.02, 0.02), GUARDS, {"age": 0.1}),
			}
		40:
			return {"costa": yard("luxury", 18.0, -9.0, 0.0, BLACK, {"age": 0.0}).merged({"driver": ["coat", {}], "stay": true})}
	return {}


static func people(night: int) -> Dictionary:
	var danny := {"look": ["denim", {}], "at": Vector3(14.5, 0.1, -20.5), "yaw": -PI * 0.5}
	match night:
		26: return {"danny": {"look": ["denim", {}], "at": Vector3(12.2, 0.1, -12.6), "yaw": 0.0}}
		28: return {"ruth": {"look": ["woman2", {}], "at": at(4, 3, 0.0, 31.6), "yaw": PI, "woman": true}}
		31: return {"danny": danny}
		36: return {"danny": {"look": ["denim", {}], "in": ["gift", "back"]}, "dan": {"look": ["denim", {}], "at": at(-4, -2, 34.0, 31.8), "yaw": PI}}
		38: return {"danny": {"look": ["denim", {}], "at": at(-4, 1, 0.0, 26.0), "out": true}}
		39: return {"danny": danny}
		40: return {
			"danny": danny,
			"ruth": {"look": ["woman2", {}], "at": at(5, 0, 6.0, 32.0), "yaw": PI, "woman": true}}
	return {}


static func goods(night: int) -> Dictionary:
	match night:
		26: return {"stuff": {"id": "wooden_crate_01", "ats": [Vector3(12.0, 0.1, -24.0), Vector3(23.0, 0.1, -22.0), Vector3(13.5, 0.1, -17.0), Vector3(25.0, 0.1, -17.5)], "name": "crate", "hot": false},
			"tires": {"id": "old_tyre", "ats": [Vector3(20.5, 0.1, -13.0), Vector3(21.2, 0.1, -13.4), Vector3(9.5, 0.1, -15.0)], "hot": false}}
		27: return {"ledger": {"id": "book", "n": 1, "in": ["i6", "back"], "name": "real ledger"}}
		30: return {"bags": {"id": "trashbag", "n": 8, "dump": true, "name": "marked bag", "tint": Color(0.95, 0.72, 0.10), "ats": [at(3, -1, 17.1, -20.9), at(3, -1, -28.6, 14.0), at(2, 0, -22.0, -14.2), at(2, 0, 3.0, -14.2), at(1, 2, 23.1, 21.4), at(1, 2, -18.9, -20.1), at(-2, 0, 13.0, 14.0), at(-2, 0, 25.0, 21.3)]}}
	return {}


static func checks(night: int) -> Array:
	match night:
		28: return [[1, 1, Vector3(0, 0, 40), Vector3(-1, 0, 0), {"ours": "Is that who I think it is? Step out, ma'am. Mr. Costa's been asking."}]]
		37: return [[1, 0, Vector3(0, 0, -40), Vector3(-1, 0, 0), {"strict": true}], [3, 1, Vector3(0, 0, 40), Vector3(-1, 0, 0), {"strict": true}]]
		40: return [[3, 0, Vector3(0, 0, 40), Vector3(1, 0, 0)]]
	return []


static func steps(night: int) -> Array:
	match night:
		26:
			return [
				{"do": "call", "lines": [["COSTA", "Mr. Kessler. I believe your brother is with you."], ["NICK", "He quit."], ["COSTA", "People don't quit me. They get let go, and I haven't let go."], ["COSTA", "Some friends of mine are stopping by your yard. They know the way. They've parked there."]]},
				{"do": "goto", "at": Vector3(17, 0, -19), "r": 9.0, "text": "Get back to the yard", "bring": ["danny"], "cp": true, "end": [["DANNY", "How many?"], ["NICK", "All of them, probably."]]},
				{"do": "defend", "at": Vector3(14.0, 0, -13.5), "from": [Vector3(15.5, 0, -35.0), Vector3(20.5, 0, -35.0), Vector3(18.0, 0, -36.5)], "waves": [2, 3, 3], "goods": ["stuff", "tires"], "bar": "The office", "text": "Keep Costa's men off the office", "tip": "Crates, tires, trash cans: everything lying about can be thrown", "cp": {"at": Vector3(14, 0, -20)}, "waves_say": [[["COSTA'S MAN", "Evening! We're here about the vacancy!"]], [["DANNY", "There's more! There's three more!"], ["NICK", "Throw something, Danny!"], ["DANNY", "I threw my lunch!"]], [["COSTA'S MAN", "The boss wants the office flat!"], ["NICK", "Last ones. Come on."]]], "end": [["DANNY", "Is it over?"], ["NICK", "They left their friends behind. That's rude."]]},
				{"do": "load", "who": ["raider0", "raider1", "raider2", "raider3"], "in": "tow", "text": "Load four of them into the truck", "cp": true, "begin": [["NICK", "We're a towing company. We return things."]]},
				{"do": "goto", "at": at(-4, -2, 0, -37.5), "r": 12.0, "stop": true, "need": "any", "text": "Take them back to Costa", "cp": true, "on": [{"gone": 250.0, "wake": "raider1", "say": [["COSTA'S MAN", "Where are we?"], ["NICK", "Nearly home."]]}, {"gone": 150.0, "patrol": 1}]},
				{"do": "unload", "who": ["raider0", "raider2", "raider3"], "at": PORCH, "r": 12.0, "text": "Leave them on his doorstep", "cp": true, "end": [["NICK", "Ring the bell. Run like a kid."]]},
				{"do": "end", "lines": [["COSTA", "I opened my door just now."], ["NICK", "You're welcome."], ["COSTA", "One of them had a tire around him."], ["NICK", "He came like that."], ["COSTA", "I see. So it's going to be like this."], ["NICK", "Good night, Mr. Costa."]]},
			]
		27:
			return [
				{"do": "call", "lines": [["SAL", "Nick. It's me. Don't hang up, I get one call and it's either you or my sister."], ["NICK", "What do you want, Sal?"], ["SAL", "Same as you. I want him to have a bad year. He's got two sets of books. You had the one for company."], ["SAL", "The real one's in a car the city took off him. It's outside the Seventh. Eight cars, and I don't know which."], ["NICK", "You don't know."], ["SAL", "It's one you've driven, Nick. That's all I heard. Funny, right?"]]},
				{"do": "goto", "at": at(5, 0, 0, 38), "r": 34.0, "text": "Find the impounded cars outside the 7th Precinct", "cp": true, "end": [["NICK", "Eight cars, one light on in the precinct. Quietly."]]},
				{"do": "search", "cars": ["i1", "i2", "i3", "i4", "i5", "i6", "i7", "i8"], "right": "i6", "text": "Search the trunks of the impounded cars", "tip": "Sal says it's one Nick has driven before", "cp": true, "wrong": [["NICK", "Golf clubs. No golfer."], ["NICK", "A wedding dress. I don't want to know."], ["NICK", "Snow chains. Optimist."], ["NICK", "Eleven umbrellas. In this city that's money."], ["NICK", "Empty. Somebody vacuumed. That's worse."], ["NICK", "Fish. Why is it always fish."], ["NICK", "A man's whole apartment, basically."]], "on": [{"t": 24.0, "patrol": 1, "say": [["RADIO", "Somebody's walking around out front. Go see if it's a lawyer."]]}, {"t": 70.0, "wanted": 1, "say": [["RADIO", "It's not a lawyer."]]}], "end": [["NICK", "The silver import. I drove this to the Tillary towers. Two minutes, not a scratch."], ["NICK", "There's fingernail marks in the lining. On the inside."]]},
				{"do": "take", "what": "ledger", "text": "Take the ledger from the trunk", "cp": true, "end": [["NICK", "Costa's real numbers. In somebody else's handwriting. Neat. R. Adler."]]},
				{"do": "hide", "t": 10.0, "text": "Get off the street and into the dark", "cp": true, "on": [{"t": 0.0, "wanted": 2, "say": [["RADIO", "Who left eight trunks open?"]]}]},
				{"do": "goto", "at": Vector3(5.6, 0, -39), "r": 9.0, "stop": true, "need": "any", "text": "Call Sal back from the payphone", "cp": true},
				{"do": "talk", "lines": [["NICK", "The silver import, Sal. In March. I heard knocking."], ["SAL", "Yeah."], ["NICK", "You told me nothing. I turned the radio up."], ["SAL", "That was Ruth. Costa's bookkeeper. She wanted out, and the fella at the towers put her on a train. She paid me to get her across town. You were the best driver I had."], ["NICK", "She was in there the whole time."], ["SAL", "She said you've got awful taste in music."]]},
				{"do": "end", "lines": [["DANNY", "So there's a woman out there who can read this thing."], ["NICK", "She wrote it."], ["DANNY", "And she'd come back? Here? For this?"], ["NICK", "I'll ask nicely."], ["DANNY", "You're going to apologize about the trunk."], ["NICK", "...I'm going to apologize about the trunk."]]},
			]
		28:
			return [
				{"do": "call", "lines": [["RUTH", "Is this the driver?"], ["NICK", "Who's this?"], ["RUTH", "Ruth Adler. We've met. I was in the trunk."], ["NICK", "Miss Adler. About that."], ["RUTH", "I'm at the bus stop on Bayard and I'd like to sit in the front this time. I get sick. Drive accordingly."]]},
				{"do": "enter", "car": "loan", "text": "Take the good car from the yard", "cp": true},
				{"do": "board", "who": "ruth", "car": "loan", "text": "Pick up Ruth at the bus stop on Bayard", "cp": {"in": "loan"}, "end": [["RUTH", "You're shorter than you sounded."], ["NICK", "You heard me?"], ["RUTH", "You talk to yourself. It was a long two minutes."]]},
				{"do": "escort", "car": "loan", "at": at(-3, 0, 0, 37.5), "r": 11.0, "top": 15.5, "bar": "Ruth's stomach", "fail": "RUTH GOT OUT AND WALKED", "safe": ["ruth"], "text": "Drive Ruth across town, smoothly", "tip": "Hard corners, hard knocks and speed upset her", "cp": {"in": "loan"}, "begin": [["RUTH", "He keeps two sets of everything. Books, phones, sisters."]], "half": [["RUTH", "Pull yourself together, Mr. Kessler. I'm trying to keep my lunch."]], "on": [{"gone": 170.0, "say": [["RUTH", "That checkpoint up ahead on Mercer. The tall one bought a boat last year. On a policeman's pay."], ["NICK", "So?"], ["RUTH", "I wrote the check. Go around."]]}, {"gone": 420.0, "say": [["RUTH", "You brake late. My husband braked late. I had two good reasons to leave."]]}, {"gone": 600.0, "crew": true, "say": [["RUTH", "Black car. Behind us. That'll be for me."], ["NICK", "Hold on to something."], ["RUTH", "I'm holding on to my lunch."]]}]},
				{"do": "end", "lines": [["RUTH", "That was adequate."], ["NICK", "Will you talk to the police?"], ["RUTH", "To the right ones. There are four. I have a list."], ["RUTH", "But they'll want to see him weak first, Mr. Kessler. Nobody testifies against a man who can still make payroll."], ["NICK", "So we start with payroll."], ["RUTH", "We start with sleep. I'm sixty-one."]]},
			]
		29:
			return [
				{"do": "call", "lines": [["DANNY", "So I know three guys."], ["NICK", "No you don't."], ["DANNY", "They want to rob Costa's counting house. They've got masks. They've got a plan. They don't have a car."], ["NICK", "Are they any good?"], ["DANNY", "One of them used to be a dentist."], ["RUTH", "Fourth window from the left, green door. Tell them the bag under the desk. Not the one on the desk."]]},
				{"do": "enter", "car": "loan", "text": "Take the big sedan. There'll be four of you", "cp": true},
				{"do": "crime", "crime": "getaway", "cp": {"in": "loan"}, "opts": {"at": at(4, 1, -22.0, 30), "out": Vector3(0, 0, 1), "name": "the counting house", "names": ["WALTER", "PHIL", "BIG STEVE"], "wait": 12.0, "wanted": 3, "come": "Drive! Drive! No, wait! Phil, what have you got?", "again": "Now! Now drive! This one's got money in it!", "wrong": [["WALTER", "Phil. This is a bag of receipts."], ["PHIL", "It was on the desk!"], ["WALTER", "She said UNDER the desk, Phil!"], ["BIG STEVE", "I'll go back. I left my hat anyway."]], "lines": ["Left! Left! The other left!", "Did anybody see my face? Do I look sad in this?", "I was a dentist. I had a chair that went up and down.", "Is that them? That's them. That's a bus.", "Phil's sitting on my hand.", "Next time I'm getting a costume with pockets."], "bag_line": "The bag! It was on my lap! It's not on my lap!", "to": at(-3, 2, 0, 37.5), "text": "Drop them on the far side of town"}},
				{"do": "end", "lines": [["DANNY", "They want to do it again."], ["NICK", "No."], ["DANNY", "Walter says you're the best driver he ever threw up behind."], ["RUTH", "He's short forty thousand this week. He'll start moving cash the old way now."], ["NICK", "What's the old way?"], ["RUTH", "How do you feel about garbage?"]]},
			]
		30:
			return [
				{"do": "call", "lines": [["RUTH", "He puts it out with the trash. Eight bags, yellow tape, four blocks. His own truck picks them up."], ["NICK", "He throws his money away."], ["RUTH", "For about four hours. It starts at the bottom of town and works up."], ["DANNY", "I'd come, but I've got the phones."], ["NICK", "Nobody calls us, Danny."], ["DANNY", "Then who's going to answer?"]]},
				{"do": "enter", "car": "", "text": "Take the pickup, or anything with room for eight bags", "cp": true},
				{"do": "load", "what": "bags", "in": "wheels", "rival": "collector", "pace": 7.0, "round": [[-1, 5], [4, 5], [4, -1], [3, -1], [3, 0], [2, 0], [2, 3], [1, 3], [1, 1], [-1, 1], [-2, 1]], "text": "Find the marked bags in the dumpsters before the garbage truck does", "tip": "Look in the dumpsters behind the hotel first. The truck gets there first too", "cp": true, "on": [{"loaded": 2, "say": [["NICK", "Two. It smells like money. It smells like other things."]]}, {"loaded": 5, "wanted": 1, "say": [["RADIO", "Man going through dumpsters. Says he lost a ring."]]}, {"loaded": 6, "say": [["NICK", "One of these is moving. No. No, that's a cat. Off you go."]]}], "end": [["NICK", "Eight. And one that was just garbage. I'm keeping that one honest."]]},
				{"do": "goto", "at": Vector3(17, 0, -19), "r": 10.0, "stop": true, "need": "any", "text": "Bring the bags back to the yard", "cp": true, "on": [{"gone": 60.0, "crew": {"who": "COSTA'S MAN", "say": "That's our garbage!"}}]},
				{"do": "end", "lines": [["RUTH", "Sixty-two thousand, four hundred. And a chicken."], ["DANNY", "Do we keep it?"], ["RUTH", "It's evidence. All but the chicken."], ["NICK", "What does he do now?"], ["RUTH", "He'll bring in men. From Jersey, probably. He gets a group rate on the bus."]]},
			]
		31:
			return [
				{"do": "call", "lines": [["RUTH", "He's moved eleven men into town. They sleep on an old city bus, on Bayard."], ["NICK", "On a bus."], ["RUTH", "He bought it at auction. It was cheaper than a hotel. I did the sums."], ["NICK", "And they're all on it? Now?"], ["RUTH", "It's raining, Mr. Kessler. Where would they go?"]]},
				{"do": "board", "who": "danny", "car": "tow", "text": "Pick Danny up in the yard", "cp": true, "end": [["DANNY", "I've never towed a bus."], ["NICK", "Nobody has. That's why nobody will be looking."]]},
				{"do": "hook", "car": "bus", "text": "Hook up the city bus. Quietly", "hint": "Back up to either end of the bus and stop", "safe": ["danny"], "cp": true, "end": [["COSTA'S MAN", "Hey. Hey, are we moving?"], ["COSTA'S MAN", "Who's driving?"], ["NICK", "Next stop, the Seventh Precinct."]]},
				{"do": "drop", "car": "bus", "at": at(5, 0, 0, 38), "r": 18.0, "hot": true, "text": "Tow the bus to the 7th Precinct", "cp": {"truck": "hooked", "danny": true}, "begin": [["DANNY", "They're banging on the windows."], ["NICK", "Wave."]], "on": [{"t": 8.0, "bang": "bus", "every": 11.0}, {"gone": 120.0, "crew": {"who": "COSTA'S MAN", "say": "Let go of our bus!"}, "say": [["DANNY", "Car behind us. They want their bus back."]]}, {"gone": 260.0, "wanted": 1, "say": [["RADIO", "Got a bus on a hook, eastbound. Passengers seem unhappy."], ["RADIO", "So it's a regular bus."]]}, {"gone": 340.0, "say": [["COSTA'S MAN", "Does this thing stop at all?"], ["DANNY", "Pull the cord!"]]}]},
				{"do": "end", "lines": [["DANNY", "They all got off with their hands up. One of them asked for a transfer."], ["NICK", "Eleven?"], ["DANNY", "Eleven. The sergeant counted twice. He thinks it's his birthday."], ["DANNY", "Can I say it?"], ["NICK", "Go on."], ["DANNY", "Last stop."]]},
			]
		32:
			return [
				{"do": "call", "lines": [["DANNY", "Don't be mad."], ["NICK", "I'm mad."], ["DANNY", "Before Costa, before Sal, I had some markers at the ring. Three of them. Three fighters bought them up."], ["NICK", "How much?"], ["DANNY", "They don't want money. They want somebody to hit. I told them you're good at it."], ["NICK", "Danny."], ["DANNY", "You ARE good at it."]]},
				{"do": "goto", "at": at(-2, 0, -14, 14.5), "r": 11.0, "text": "Go to the ring behind the old warehouse", "cp": true},
				{"do": "beat", "who": [[at(-2, 0, -14, 8.6), {"name": "irish", "hp": 95, "might": 0.95}]], "text": "First marker: the Baker", "tip": "Block just before the blow lands, then hit back", "cp": {"at": at(-2, 0, -12.5, 12.0)}, "begin": [["BAKER", "You're the brother? I was hoping for somebody bigger."]], "end": [["BAKER", "Okay. Okay. Here's the paper. You hit like a door."]]},
				{"do": "beat", "who": [[at(-2, 0, -16, 8.6), {"name": "twin", "hp": 110, "might": 1.1}]], "text": "Second marker: the Accountant", "cp": {"at": at(-2, 0, -12.5, 12.0)}, "begin": [["ACCOUNTANT", "I've done the numbers. You're tired and I'm not."]], "end": [["ACCOUNTANT", "I didn't carry the one."]]},
				{"do": "beat", "who": [[at(-2, 0, -13, 7.6), {"name": "dutch", "hp": 125, "might": 1.15, "armed": true}]], "text": "Last marker: Dutch. He brought a crowbar", "cp": {"at": at(-2, 0, -12.5, 12.0)}, "begin": [["DUTCH", "The rules say fists."], ["DUTCH", "I can't read."]], "end": [["NICK", "That's three. Where's the paper, Dutch?"], ["NICK", "He sold it back to Costa. This morning. Of course he did."]]},
				{"do": "load", "who": ["dutch"], "in": "loan", "where": "back", "text": "Dutch can explain it to Danny himself. Put him in the trunk of the brown car", "cp": true, "begin": [["NICK", "Come on. You're heavy, and you cheat."]]},
				{"do": "goto", "at": HOME, "r": 12.0, "stop": true, "need": "any", "car": "loan", "keep": ["dutch"], "text": "Bring Dutch to the Blue Comet", "cp": {"in": "loan"}, "on": [{"gone": 70.0, "patrol": 1}, {"gone": 130.0, "wake": "dutch", "say": [["DUTCH", "I know a guy with a better trunk than this!"]]}]},
				{"do": "end", "lines": [["DUTCH", "Costa's racing man holds it now. Fella with the red car. Keeps it in the glove box, for luck."], ["NICK", "He'd race me for it?"], ["DUTCH", "He'd race a bus for a sandwich."], ["DANNY", "So one more."], ["NICK", "Danny. Is it really one more?"], ["DANNY", "...It's really one more."]]},
			]
		33:
			return [
				{"do": "call", "lines": [["NICK", "I hear you have a glove box."], ["DRIVER", "I hear you have a tow truck."], ["NICK", "If I win, I get the marker. And the car."], ["DRIVER", "And if I win?"], ["NICK", "Then you get a tow truck. It smells of fish."], ["DRIVER", "Hotel, on W 94. I left you something with an engine. I'm not an animal."]]},
				{"do": "enter", "car": "mine", "text": "Get in the blue turbo outside the hotel", "cp": true},
				{"do": "race", "car": "rival", "top": 18.5, "gates": [[4, 0], [4, 3], [2, 3], [2, 1], [0, 1], [0, 2]], "text": "Beat the red car", "cp": {"in": "mine"}, "begin": [["DRIVER", "Six corners. Try to keep the paint on it."]], "on": [{"gone": 250.0, "patrol": 2}, {"gone": 380.0, "say": [["RADIO", "Two cars, very fast, no manners."]]}], "end": [["DRIVER", "No. No, no. You cut the corner."], ["NICK", "There's no lines on it. It's a corner."]]},
				{"do": "talk", "lines": [["NICK", "Keys."], ["DRIVER", "I don't think so. Best of three?"], ["NICK", "The marker, then."], ["DRIVER", "It's in the car. And the car's leaving."], ["DANNY", "Nicky! I brought the truck! I only hit one thing!"]]},
				{"do": "enter", "car": "tow", "text": "Danny brought your truck. Get in", "cp": true, "on": [{"t": 0.0, "truck": true}]},
				{"do": "snatch", "car": "rival", "top": 12.0, "stops": [[-1, 2], [-1, 0], [1, 0], [1, 2]], "text": "He won't hand it over. Take it while he drives it", "wanted": 2, "cp": {"in": "tow"}, "end": [["DRIVER", "That's CHEATING!"], ["NICK", "That's towing."]]},
				{"do": "drop", "car": "rival", "at": Vector3(17, 0, -19), "text": "Bring the red car to the yard", "cp": {"truck": "hooked", "wanted": 2}, "on": [{"gone": 60.0, "say": [["DRIVER", "I'll jump! I'm going to jump!"], ["NICK", "It's thirty miles an hour. Go ahead."], ["DRIVER", "...Is there a radio in the truck?"]]}]},
				{"do": "end", "lines": [["DANNY", "That's it. That's the last one. Look, my name and everything."], ["NICK", "Give it here."], ["DANNY", "What are you doing?"], ["NICK", "Lighting it."], ["DANNY", "It's raining."], ["NICK", "It's the thought."]]},
			]
		34:
			return [
				{"do": "call", "lines": [["RUTH", "Friday is payroll. It comes in an armored car, two men, W 95 to W 91 and back."], ["NICK", "Can I snatch it?"], ["RUTH", "It weighs seven tons. You may ask it nicely, or you may hit it until it stops."], ["NICK", "And then tow seven tons home."], ["RUTH", "No payroll, no army. I'd eat something first."]]},
				{"do": "enter", "car": "tow", "text": "Get in your tow truck", "cp": true},
				{"do": "crime", "crime": "armored", "cp": true, "opts": {"at": at(2, -2, 0, 40), "color": Color(0.30, 0.32, 0.29), "stops": [[4, -1], [4, 3], [2, 3], [2, -1]], "bags": 4, "limit": 110.0, "line": ["GUARD", "Is this about Friday? Everybody's always angry about Friday!"], "hooked_say": [["RADIO", "All cars. Somebody has stolen the armored car. The whole one."], ["NICK", "Come on, girl. It's only seven tons."]], "open_say": [["NICK", "Two hundred little envelopes. With names on."], ["NICK", "There's one with a heart on it. Somebody likes Gary."]]}},
				{"do": "end", "lines": [["RUTH", "Eighty-one thousand. Two hundred and six men who won't be paid."], ["DANNY", "There's one here with my name on it."], ["NICK", "..."], ["DANNY", "He never took me off the list."], ["RUTH", "He never takes anybody off the list. That's what's wrong with him."], ["NICK", "How long until they notice?"], ["RUTH", "It's Friday. They've noticed."]]},
			]
		35:
			return [
				{"do": "call", "lines": [["DANNY", "Nicky, get to the ring. Costa's guys didn't get paid. They quit. All at once. On each other."], ["RUTH", "Five of them worked the back office. They know where he keeps the vault. I want all five."], ["NICK", "Which five?"], ["DANNY", "The ones lying down, by now."], ["RUTH", "The police are raiding it tonight. You have a few minutes."]]},
				{"do": "goto", "at": at(-2, 0, -14, 14.5), "r": 13.0, "text": "Get to the ring behind the old warehouse", "cp": true, "end": [["COSTA'S MAN", "He owes me two weeks!"], ["NICK", "Nobody told me there'd be a line."]]},
				{"do": "beat", "who": [[at(-2, 0, -12, 8.0), {"name": "one", "hp": 34, "might": 0.7}], [at(-2, 0, -16, 8.6), {"name": "two", "hp": 30, "might": 0.7}], [at(-2, 0, -14, 12.0), {"name": "three", "hp": 34, "might": 0.7}], [at(-2, 0, -17, 11.4), {"name": "four", "hp": 26, "might": 0.6}], [at(-2, 0, -11, 11.6), {"name": "five", "hp": 26, "might": 0.6}]], "text": "Break up the brawl. They've been at it a while", "cp": {"at": at(-2, 0, -14, 15.0)}, "end": [["RADIO", "All units for the raid, two minutes. Bring the big van."], ["NICK", "I've got a station wagon."]]},
				{"do": "load", "who": ["one", "two", "three", "four", "five"], "in": "loan", "clock": 170.0, "late": "THE RAID GOT THERE FIRST", "text": "Fit all five in the wagon", "tip": "Front seat, back seat and trunk. People fold", "cp": true, "on": [{"loaded": 2, "say": [["NICK", "Breathe in."]]}, {"loaded": 4, "say": [["NICK", "One more. Somebody's going to have to sit on somebody."]]}, {"t": 80.0, "say": [["RADIO", "One minute. Everybody look mean."]]}], "end": [["NICK", "Five. In a five-seater. With me that's six."]]},
				{"do": "goto", "at": Vector3(17.3, 0, -44.5), "r": 9.0, "stop": true, "need": "any", "car": "loan", "text": "Get them to the old cold store on Mercer. Ruth has a key", "cp": {"in": "loan"}, "on": [{"t": 0.0, "wanted": 2, "patrol": 1}, {"gone": 60.0, "say": [["RUTH", "Not the yard. They'll look in the yard. There's a warehouse behind it, and I have a key."]]}, {"gone": 180.0, "wake": "three", "say": [["COSTA'S MAN", "Whose foot is this?"], ["COSTA'S MAN", "It's mine. Give it back."]]}], "end": [["RUTH", "Four of them will wait. I took the quiet one upstairs. He's the one who knows."]]},
				{"do": "crime", "crime": "shakedown", "cp": true, "opts": {"who": "three", "from": "loan", "text": "The vault is behind the office, in his own warehouse. The gate only opens from the inside"}},
				{"do": "end", "lines": [["RUTH", "Gentlemen. You remember me."], ["COSTA'S MAN", "Miss Adler! We thought you were dead!"], ["RUTH", "I was in Trenton. A gate that only opens from inside, then."], ["NICK", "So somebody has to be inside."], ["DANNY", "...Why is everybody looking at me?"]]},
			]
		36:
			return [
				{"do": "call", "lines": [["COSTA", "Mr. Kessler. I'm told you have a burgundy town car of Sal's. I always liked that car."], ["NICK", "You want to buy it."], ["COSTA", "I want it delivered. Call it a peace offering, and I'll think about peace."], ["NICK", "I'll bring it to the warehouse."], ["COSTA", "How sensible. Is your brother well?"], ["NICK", "He's lying down."]]},
				{"do": "hook", "car": "gift", "text": "Hook up the burgundy town car in your yard", "hint": "Back up to either end of the car and stop", "bring": ["danny"], "cp": true, "begin": [["DANNY", "It's dark in here."], ["NICK", "It's a trunk, Danny."], ["DANNY", "Ruth said bring a pillow. I should've brought a pillow."]]},
				{"do": "drop", "car": "gift", "at": at(-4, -2, 12.0, 38.0), "r": 12.0, "text": "Tow the car to Costa's warehouse. Danny's in the trunk", "cp": {"truck": "hooked"}, "begin": [["NICK", "Hook the cable to the gate, and knock twice."], ["DANNY", "What if I sneeze?"], ["NICK", "Don't."]], "on": [{"gone": 150.0, "check": 210.0, "opts": {}, "say": [["DANNY", "Why are we slowing down?"], ["NICK", "Shh. You're cargo."]]}, {"gone": 300.0, "bang": "gift", "say": [["DANNY", "Sorry! Cramp!"]]}], "end": [["COSTA'S MAN", "Nice car. Leave it right there. Boss'll look at it in the morning."], ["NICK", "Sure. Keep it dry."]]},
				{"do": "hide", "t": 10.0, "text": "Get out of sight while Danny works", "cp": true, "on": [{"t": 0.0, "gone_man": "danny"}, {"t": 7.0, "say": [["NICK", "Come on, Danny. Two knocks."]]}], "end": [["DANNY", "Knock, knock."], ["NICK", "That's saying it, Danny. That's not knocking."]]},
				{"do": "crime", "crime": "rip", "cp": true, "opts": {"at": at(-4, -2, 27.9, 30.0), "out": Vector3(0, 0, 1), "sort": "gate", "name": "the vault gate", "sign": "NO ENTRY", "worth": 1.0, "wanted": 3, "loot": "ledger box"}, "begin": [["DANNY", "The cable's by the gate! Hook it on and drive!"]]},
				{"do": "board", "who": "dan", "car": "tow", "text": "Pick up Danny", "cp": true, "end": [["DANNY", "I did it. I was in the wall, Nicky. I was IN the wall."]]},
				{"do": "goto", "at": Vector3(17, 0, -19), "r": 11.0, "car": "tow", "stop": true, "need": "any", "text": "Get everything home", "cp": true, "on": [{"t": 1.0, "crew": true}]},
				{"do": "end", "lines": [["RUTH", "Every page. Nine years of it. He kept the originals."], ["NICK", "Why would he do that?"], ["RUTH", "He's proud of them. They balance."], ["DANNY", "I sneezed. Twice. Nobody heard, because of the storm."], ["RUTH", "He'll close the city now. He has friends for that. Don't be out in it."], ["NICK", "I'm at a payphone, Ruth. I'm out in it."]]},
			]
		37:
			return [
				{"do": "call", "lines": [["RUTH", "Where are you?"], ["NICK", "Uptown, giving Danny's friends a lift home. Why?"], ["RUTH", "Every bridge is shut. Every car he pays for is out, and they all have your picture. It's a bad picture."], ["NICK", "I just need to get to the yard."], ["RUTH", "Then don't be you. Don't be you more than once."]]},
				{"do": "enter", "car": "", "fresh": true, "not_tow": true, "no_tow": "Not in the truck. Everybody has a picture of the truck", "text": "Find a car that isn't yours", "cp": true},
				{"do": "goto", "at": at(4, 2, 0, 38), "r": 24.0, "need": "any", "badges": 3, "text": "Three badges, all night. Get to the car Ruth left on W 91", "cp": true, "begin": [["RADIO", "All units. Kessler, tow driver. He'll be the one driving badly."]], "on": [{"gone": 260.0, "say": [["NICK", "Every light in this city is blue."]]}]},
				{"do": "enter", "car": "", "fresh": true, "not_tow": true, "badges": 3, "text": "Change cars", "cp": true, "end": [["RADIO", "He's switched cars. I think. Or he's bought one."]]},
				{"do": "goto", "at": at(2, 1, 14, -38), "r": 24.0, "need": "any", "badges": 3, "text": "Get to the van on W 93", "cp": true, "on": [{"gone": 120.0, "check": 170.0, "opts": {"strict": true}}]},
				{"do": "enter", "car": "", "fresh": true, "not_tow": true, "badges": 3, "text": "Change cars again", "cp": true, "end": [["NICK", "Third car tonight. I'm running out of seat positions."]]},
				{"do": "plates", "car": "any", "any": true, "text": "Change its plates. Any parked car will do", "cp": true, "end": [["NICK", "Hello. I'm nobody. I've been nobody for years."]]},
				{"do": "goto", "at": Vector3(17, 0, -19), "r": 12.0, "need": "any", "text": "Reach the yard", "cp": true, "badges": 3, "begin": [["RADIO", "He's got to go home sometime."]], "on": [{"gone": 150.0, "say": [["NICK", "Home. Two streets. One street."]]}], "end": [["DANNY", "Shut the gate! Shut the gate!"]], "wanted": 0},
				{"do": "end", "lines": [["DANNY", "You made it. You look terrible."], ["NICK", "Where's Ruth?"], ["DANNY", "Precinct. With the four good ones. She walked. In that rain."], ["NICK", "Then we wait."], ["DANNY", "I'll get coffee. Two minutes. The machine's right there on the corner."], ["NICK", "...Danny? Danny."]]},
			]
		38:
			return [
				{"do": "call", "lines": [["COSTA", "I have something of yours. You have something of mine. I expect you can finish the sentence."], ["NICK", "Where is he?"], ["COSTA", "Asleep. He talked a great deal and then somebody helped him to stop."], ["COSTA", "Bring me my books, Mr. Kessler. I'll call at sunrise."], ["RUTH", "Tillary towers. The basement behind the plaza. He always uses the basement. I paid the rent on it."]]},
				{"do": "goto", "at": at(-4, 1, 0, 37.5), "r": 22.0, "need": "any", "text": "Get to the Tillary towers", "cp": true},
				{"do": "beat", "who": [[at(-4, 1, -4, 31.5), {"name": "north"}], [at(-4, 1, 5, 31.8), {"name": "south", "armed": true}]], "text": "Deal with the men at the towers", "cp": true, "bring": ["danny"], "begin": [["COSTA'S MAN", "It's only one guy."], ["COSTA'S MAN", "It's THAT guy."]], "end": [["NICK", "Danny!"]]},
				{"do": "load", "who": ["danny"], "in": "any", "where": ["seat", "front"], "text": "Carry Danny out and put him on a seat", "tip": "On a seat. Not in the trunk", "cp": true, "begin": [["NICK", "Hey. Hey, stupid. I've got you."], ["NICK", "You weigh more than you did when you were nine."]], "end": [["NICK", "Head back. That's it. Don't talk."]]},
				{"do": "escort", "car": "any", "at": HOME, "r": 12.0, "top": 18.0, "bar": "Danny", "fail": "DANNY NEEDED A GENTLER DRIVER", "text": "Get Danny to Ruth's doctor at the Blue Comet. No hard knocks", "cp": true, "on": [{"gone": 90.0, "crew": true, "say": [["NICK", "Not now. Not with him in the car."]]}, {"gone": 330.0, "wake_talk": true, "say": [["DANNY", "Nicky? Did I get the coffee?"], ["NICK", "You spilled it."], ["DANNY", "Sorry."]]}], "half": [["DANNY", "Ow."], ["NICK", "Sorry. Sorry."]]},
				{"do": "end", "lines": [["DOCTOR", "Two ribs and a lump. He'll be annoying again by Thursday."], ["NICK", "Thank you."], ["DOCTOR", "I'm a dentist, by the way. Did they tell you that?"], ["NICK", "..."], ["RUTH", "Costa's leaving, Nick. Tomorrow night. Four cars."], ["NICK", "Which one's his?"], ["RUTH", "The one in the middle. He always thinks he's in the middle."]]},
			]
		39:
			return [
				{"do": "call", "lines": [["RUTH", "They have warrants. They have everything. What they don't have is Costa."], ["NICK", "Where is he?"], ["RUTH", "W 95, heading for the water. Three cars around him, and none of them are good drivers."], ["NICK", "The police can't stop four cars?"], ["RUTH", "By the time they've filled in the form he'll be in Lisbon. You're a tow truck. You don't need a form."]]},
				{"do": "enter", "car": "tow", "text": "Get in your tow truck", "cp": true, "begin": [["DANNY", "I put the hook back on. And I filled the tank. I think it was the tank."]]},
				{"do": "goto", "car_at": "costa", "r": 85.0, "text": "Catch up with Costa's convoy"},
				{"do": "convoy", "lead": "costa", "cars": ["front", "back", "tail"], "top": 11.5, "stops": [[0, -2], [0, 1], [3, 1], [3, -2]], "text": "Ram the cars around Costa, one by one", "cp": {"in": "tow"}, "begin": [["NICK", "One in the middle. There you are."]], "each": [[["RADIO", "Tow truck just... it just went through one of them."], ["NICK", "One."]], [["NICK", "Two. Those were nice cars."]], [["NICK", "Just you and me, Mr. Costa."]]]},
				{"do": "snatch", "car": "costa", "top": 13.0, "stops": [[1, 2], [4, 2], [4, -1], [1, -1]], "text": "Hook Costa's car, with Costa in it", "cp": {"in": "tow"}, "begin": [["COSTA", "Mr. Kessler. Really. We can discuss this."]], "on": [{"t": 30.0, "bolt": true}], "end": [["COSTA", "What is that? What was that noise?"], ["NICK", "That's the hook, Mr. Costa."]]},
				{"do": "goto", "at": Vector3(17, 0, -19), "r": 13.0, "need": "any", "car": "tow", "stop": true, "text": "Bring him home to the yard", "cp": {"truck": "hooked"}, "on": [{"t": 3.0, "crew": {"who": "COSTA'S MAN", "say": "Let him go! He owes us money!"}, "say": [["NICK", "Even the ones who quit want a piece of him."]]}, {"gone": 200.0, "say": [["COSTA", "You've scratched it."]]}]},
				{"do": "end", "lines": [["COSTA", "I could make you a very rich man."], ["NICK", "You could get your car door unlocked, too. If you could reach."], ["DANNY", "Is that him? He looks smaller."], ["NICK", "They always do from up here."], ["DANNY", "Now what?"], ["NICK", "Now we wait for it to get late. Then I do what I do."]]},
			]
		40:
			return [
				{"do": "call", "lines": [["RUTH", "I'm at the precinct. I've brought a folder and a sandwich."], ["NICK", "I've got a car here that's been parked illegally for nine years."], ["RUTH", "Then you'd better tow it."], ["NICK", "You all right?"], ["RUTH", "I'm sixty-one and I'm about to enjoy myself. Drive carefully."]]},
				{"do": "board", "who": "danny", "car": "tow", "text": "Pick Danny up in the yard. Costa's on the hook", "cp": true, "on": [{"t": 0.0, "attach": "costa"}], "end": [["DANNY", "Ribs. Ribs. Ribs."], ["NICK", "Take your time."]]},
				{"do": "drop", "car": "costa", "at": at(5, 0, 0, 38), "r": 14.0, "text": "Tow Costa to the 7th Precinct", "cp": {"truck": "hooked", "danny": true}, "safe": ["danny"], "begin": [["COSTA", "Where are we going, Mr. Kessler?"], ["NICK", "It's a tow zone."]], "on": [{"gone": 130.0, "say": [["COSTA", "I was always fair with you."], ["NICK", "You were always polite. It's not the same."]]}, {"gone": 300.0, "say": [["DANNY", "Checkpoint, Nicky."], ["NICK", "I see it. Sit up straight."]]}, {"gone": 470.0, "say": [["DANNY", "He just waved us through."], ["NICK", "He looked at the back seat, and then he looked at me, and he took his hat off."]]}], "end": [["COSTA", "I'd like to call someone."], ["NICK", "There's a payphone on Mercer. It only takes incoming."]]},
				{"do": "talk", "bring": ["ruth"], "lines": [["RUTH", "Good evening, Mr. Costa."], ["COSTA", "Miss Adler. You look well."], ["RUTH", "I kept the originals too."], ["COSTA", "...Of course you did."], ["RUTH", "Go home, Nick. Both of you. This part's just arithmetic."]]},
				{"do": "escort", "car": "tow", "at": HOME, "r": 11.0, "top": 15.0, "bar": "The quiet", "fail": "DANNY'S RIBS DISAGREED", "safe": ["danny"], "text": "Drive Danny home. No hurry", "cp": true, "half": [["DANNY", "Nobody's chasing us, you know."], ["NICK", "Habit."]], "on": [{"gone": 60.0, "weather": "after", "say": [["DANNY", "Nicky."], ["NICK", "What."], ["DANNY", "It stopped raining."]]}, {"gone": 260.0, "say": [["DANNY", "I'm sorry. I don't think I said it right the first time."], ["NICK", "You said it fine."]]}, {"gone": 400.0, "say": [["DANNY", "Do I still have a job?"], ["NICK", "You start at six."], ["DANNY", "In the evening?"], ["NICK", "Danny."]]}, {"left": 150.0, "ring": true, "say": [["DANNY", "Phone's ringing."], ["NICK", "Yeah."], ["DANNY", "You going to get that?"], ["NICK", "No."]]}]},
				{"do": "end", "lines": [["WAITRESS", "Two coffees?"], ["DANNY", "Three sugars."], ["NICK", "Black."], ["WAITRESS", "You're dry, Nick. I've never seen you dry."], ["NICK", "It's new."], ["DANNY", "It's still ringing."], ["NICK", "Let it."]]},
			]
	return []
