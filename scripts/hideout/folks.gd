class_name Folks
## The kinds of people who can end up in the warehouse: what they are like, what gets to them, and what they say.
## soft: what makes this one trust you; hard: what only makes them shut up or panic. tell: what they do when they lie.
const MEN := ["Frank Petrakis", "Eddie Marsh", "Lou Castellane", "Ray Dunleavy", "Marty Fish", "Carl Oduya", "Vincent Pell", "Tommy Reyes", "Walter Birnbaum", "Nestor Vega", "Gus Lindqvist", "Dennis Hurley", "Al Moskowitz", "Terrence Boone", "Phil Gallo", "Oscar Brandt", "Hank Tully", "Milo Kovacs", "Roy Addison", "Sid Greene"]
const WOMEN := ["Rosa Delgado", "Carol Finch", "Denise Whitlock", "Marta Kowalski", "Gloria Tate", "Yvonne Harper", "Pam Sorrentino", "Linda Cho", "Bev Novak", "Teresa Quinn", "Joan Applebaum", "Sheila Rourke"]
const SECRETS := ["car", "stash", "crime", "payer", "badge"]
const KINDS := {
	"clerk": {"about": "an office clerk", "looks": [0, 1, 8], "nerve": [0.15, 0.4], "money": [120, 360], "soft": "food", "hard": "smash", "tell": "straightens a tie that isn't there", "secrets": ["stash", "crime"],
		"arrive": "I have a meeting at nine. Will this take long?", "stall": ["I just do the filing. I file things.", "Is there a form for this?"], "scared": "I have vacation days. Take my vacation days!", "give": "It's in the ledger. The other ledger.", "lie": "Everything's in the office. All of it. Definitely.", "thanks": "This was still better than quarterly review.", "knock": "Hello? My ride's going to worry. I carpool!"},
	"banker": {"about": "somebody with money", "looks": [1, 9], "nerve": [0.35, 0.6], "money": [440, 1040], "soft": "talk", "hard": "threaten", "tell": "smiles with only one side", "secrets": ["payer", "stash"],
		"arrive": "Whatever they're paying you, I can beat it by twelve percent.", "stall": ["Let's circle back to that.", "I'd want that in writing."], "scared": "Not the coat! Anything but the coat!", "give": "Fine. Everybody has a number. That was mine.", "lie": "Offshore. It's all offshore. You'd need a boat.", "thanks": "Send me an invoice. I won't pay it.", "knock": "The thread count in here is criminal!"},
	"bookie": {"about": "a bookmaker", "looks": [4, 8], "nerve": [0.45, 0.7], "money": [300, 840], "soft": "bluff", "hard": "wait", "tell": "taps out odds on one knee", "secrets": ["stash", "crime", "payer"],
		"arrive": "Three to one you're new at this.", "stall": ["I'd give that question four to one.", "House never talks. That's why it's the house."], "scared": "All bets are off! All of them!", "give": "You win. Don't let it go to your head.", "lie": "Sure thing. Can't lose. Same as every horse I ever sold.", "thanks": "I had us even. I hate being right.", "knock": "Who won the fourth at Aqueduct? Anybody?"},
	"musician": {"about": "a musician", "looks": [2, 0], "nerve": [0.2, 0.5], "money": [10, 120], "soft": "wait", "hard": "smash", "tell": "hums before answering", "secrets": ["crime", "car"],
		"arrive": "If this is about the bass player, he owes me too.", "stall": ["That's more of a feeling than an answer.", "Can I get a little less light on me?"], "scared": "Not the hands! I need both of them!", "give": "Okay, okay. From the top.", "lie": "There's a guy. He's got a place. It's got a door.", "thanks": "Best room I've played all year.", "knock": "These walls have great acoustics. Terrible, but great."},
	"cabbie": {"about": "a cab driver", "looks": [4, 5], "nerve": [0.4, 0.65], "money": [140, 380], "soft": "talk", "hard": "threaten", "tell": "checks a mirror that isn't there", "secrets": ["car", "crime"],
		"arrive": "You know you're going the wrong way, right?", "stall": ["That's an extra fare.", "Twenty years I've been driving. Nobody asked me anything."], "scared": "Take the cab! Take the medallion! The heater doesn't work!", "give": "All right. I see everything from up there.", "lie": "Take the tunnel. Trust me. Nobody's ever in the tunnel.", "thanks": "I'm not even going to run the meter.", "knock": "I've got it parked at a hydrant, you know!"},
	"nurse": {"about": "a nurse off shift", "looks": [3, 6, 10], "nerve": [0.55, 0.8], "money": [60, 220], "soft": "food", "hard": "threaten", "tell": "looks at the clock", "secrets": ["crime", "payer"],
		"arrive": "I've had fourteen hours of worse than you.", "stall": ["Is that supposed to scare me? I work Saturdays.", "Your lamp is flickering. So is your eye. Sleep more."], "scared": "Okay. Okay. Deep breaths. Both of us.", "give": "Fine. I hear things. People talk under gas.", "lie": "Third floor. Ask for the doctor with the mustache.", "thanks": "Get that shoulder looked at.", "knock": "Somebody in here is coughing. It's viral."},
	"dealer": {"about": "somebody who sells things off a blanket", "looks": [2, 7, 11], "nerve": [0.3, 0.6], "money": [180, 520], "soft": "bluff", "hard": "smash", "tell": "talks faster", "secrets": ["stash", "car"],
		"arrive": "You want a watch? I've got a watch.", "stall": ["For you? Half price. The answer, I mean.", "I only sell what fell. I don't ask how far."], "scared": "It's all fake! Everything's fake! Even the belt!", "give": "There's a place I keep the good ones.", "lie": "Genuine. One owner. Little old lady.", "thanks": "No refunds.", "knock": "Hey! I've got umbrellas in here! Five bucks!"},
	"landlord": {"about": "a landlord", "looks": [1, 8], "nerve": [0.3, 0.55], "money": [360, 920], "soft": "talk", "hard": "wait", "tell": "blames the pipes", "secrets": ["payer", "stash"],
		"arrive": "Who's the super here? This place is a disgrace.", "stall": ["Put it in writing. I'll lose it.", "That's a tenant issue."], "scared": "I'll fix the boiler! I'll fix every boiler!", "give": "There's a rent box. It's not on the books. Nothing is.", "lie": "The money's in the building. In the, uh, structure.", "thanks": "I'd charge nine hundred for a room like that.", "knock": "No heat, no hot water. I could get twelve hundred for this."},
	"student": {"about": "a film student", "looks": [0, 6, 2], "nerve": [0.1, 0.35], "money": [0, 60], "soft": "food", "hard": "threaten", "tell": "quotes a movie", "secrets": ["crime"],
		"arrive": "This is so raw. Can I use this?", "stall": ["What's my motivation here?", "I'd shoot this from lower."], "scared": "Cut! Cut! Can we cut?", "give": "I was filming that night. You can see it in the window.", "lie": "It was foggy. In black and white. There was a sled.", "thanks": "You're in the credits.", "knock": "Is there craft services?"},
	"mover": {"about": "a mover, built like one", "looks": [5, 7], "nerve": [0.6, 0.85], "money": [80, 260], "soft": "food", "hard": "smash", "tell": "looks at the door and measures it", "secrets": ["car", "crime", "stash"],
		"arrive": "I've been in smaller. Not by choice.", "stall": ["Lift with your legs. That's all you're getting.", "You break it, it wasn't packed right."], "scared": "Easy! Easy! That's how people get hernias!", "give": "I carried it in myself. I know what floor.", "lie": "Fifth floor. No elevator. Good luck with that.", "thanks": "Tell your guy to bend his knees.", "knock": "This bed's in the wrong corner!"},
	"dentist": {"about": "a dentist", "looks": [1, 9, 3], "nerve": [0.25, 0.5], "money": [320, 760], "soft": "wait", "hard": "threaten", "tell": "stares at your teeth", "secrets": ["payer", "car"],
		"arrive": "You grind at night, don't you?", "stall": ["When did you last floss? Be honest.", "You might feel a little pressure."], "scared": "I use this line on other people!", "give": "All right. Rinse. I'll tell you.", "lie": "It's behind the X-ray machine. The big one. Radioactive.", "thanks": "Six months. Come see me.", "knock": "Somebody in the next room has an abscess. I can hear it."},
	"gambler": {"about": "somebody who owes everybody", "looks": [4, 11, 2], "nerve": [0.35, 0.6], "money": [0, 30], "soft": "bluff", "hard": "wait", "tell": "says 'honestly'", "secrets": ["crime", "stash"],
		"arrive": "Whoever sent you, I get paid Friday.", "stall": ["Honestly? I'm good for it.", "Honestly, I'm a victim here."], "scared": "Friday! I swear to God, Friday!", "give": "I heard it at the track. I hear everything at the track.", "lie": "Honestly, there's ten grand in it. Honestly.", "thanks": "You wouldn't have twenty for the subway?", "knock": "Bet you a dollar somebody lets me out!"},
	"priest": {"about": "a man in a black coat with a kind face", "looks": [1], "nerve": [0.7, 0.95], "money": [0, 80], "soft": "talk", "hard": "smash", "tell": "never lies, but goes quiet", "secrets": ["crime"],
		"arrive": "Take your time, son. I've got till Sunday.", "stall": ["And how does that make you feel?", "I've heard worse on a Tuesday."], "scared": "I'll pray for the lamp.", "give": "Nobody told me this in confidence. He shouted it.", "lie": "Some things I'd rather not say.", "thanks": "The door's open at six. So is the coffee.", "knock": "Would anybody like to talk through the wall?"},
	"undercover": {"about": "somebody who looks too much like everybody else", "looks": [2, 8], "nerve": [0.8, 0.95], "money": [40, 160], "soft": "wait", "hard": "threaten", "tell": "asks for your last name", "secrets": ["crime"], "cop": true,
		"arrive": "So who else works here? Just curious.", "stall": ["And you'd be the one in charge? For the record.", "Say that again. Toward my collar."], "scared": "Twenty units! There are twenty units outside! Probably!", "give": "Off the record, there's a truck nobody's watching.", "lie": "No, I'm in plumbing. I love plumbing.", "thanks": "We'll be in touch, Mr... what was it?", "knock": "Testing. Testing. Room is about ten by twelve."},
	"costa": {"about": "one of Costa's men, by the shoes", "looks": [0, 7], "nerve": [0.65, 0.9], "money": [240, 680], "soft": "bluff", "hard": "talk", "tell": "cracks a knuckle", "secrets": ["stash", "payer"], "costa": true,
		"arrive": "You know who I work for? You're about to.", "stall": ["Costa's going to ask me what you asked me.", "Write your name down. I'll spell it for him."], "scared": "He'll find out! He finds out what you had for lunch!", "give": "He hasn't paid me since August. So. Listen.", "lie": "Go to the pier. Alone. Around midnight. It's nice there.", "thanks": "I was never here. I mean that more than you do.", "knock": "You're a dead man, tow truck! After dinner's fine!"},
	"officer": {"about": "a police officer, on the clock", "looks": [], "nerve": [0.55, 0.8], "money": [40, 140], "soft": "food", "hard": "threaten", "tell": "touches a badge that isn't there", "secrets": ["badge"], "cop": true,
		"arrive": "Do you have any idea how much paperwork this is?", "stall": ["I get eleven days off after this. Keep going.", "Name, rank, and I'd like a coffee."], "scared": "Take the radio! I hate the radio!", "give": "Fine. It's on a chalkboard anyway. Everybody sees it.", "lie": "It's Banana. The word is Banana. Try it.", "thanks": "I'm putting this down as overtime.", "knock": "My partner's going to notice! In a week or two!"},
	"talker": {"about": "somebody who's talking already", "looks": [4, 5], "nerve": [0.0, 0.1], "money": [20, 100], "soft": "wait", "hard": "talk", "tell": "pauses for once", "secrets": ["crime"], "talker": true,
		"arrive": "Oh, a chair! I had a chair like this. Well, my cousin did. You'd like him.", "stall": ["Which reminds me of my other cousin.", "Anyway, that's how I lost the first boat."], "scared": "Did I tell you about the dog? I didn't tell you about the dog!", "give": "It's a long story. Get comfortable.", "lie": "And that's the short version.", "thanks": "This was great. Same time next week?", "knock": "And another thing! Are you there? I'll wait!"},
}
const ALL := {
	"talk": ["Relax. It's a conversation.", "Where are you from?", "Long night?", "Nobody has to be a hero in here."],
	"bluff": ["Your friend already told us. I just want to hear it from you.", "I know about the other place.", "We've got photographs.", "Funny. That's not what he said."],
	"threaten": ["I've got a tow hook and all night.", "I can park you somewhere nobody looks.", "You don't want to meet the other guy.", "I'm the nice part of this."],
	"smash": ["That was my favorite one.", "I've got two more.", "I never liked that."],
	"food": ["Eggs. They're still warm.", "You help me, you're home by breakfast.", "Coffee's fresh. Ish."],
	"near": ["What if I did know something?", "I'm not saying anything. Not yet.", "Who'd find out it was me?"],
	"over": ["I can't breathe. I can't breathe!", "I'll say anything! What do you want me to say?", "Please. Please, please, please."],
	"quiet": ["Hm.", "What?", "Why aren't you saying anything?"],
	"faint": ["Oh. Oh, the room's going..."],
	"shut": ["We're done here. I want to go back to my room.", "I'm not talking to you tonight."],
	"broke": ["That's it. That's my whole life. Bus money.", "Turn the pockets out. I'd like to know myself."],
	"food_in": ["You call this eggs?", "It's cold. It's always cold.", "Is there hot sauce?", "Same as yesterday. And the day before."],
	"hungry": ["Hey! We eat in here or what?", "I could eat the mat!", "I can smell the coffee, you know!"],
	"wall": ["Who's in there? What did you do?", "Keep it down in there!", "You play cards?", "What's he like? The tow guy?"],
	"loose": ["I never saw you. I never saw anything.", "I'm going. I'm going!"],
	"angry": ["I know that truck. I'll remember that truck!", "Everybody's going to hear about this!"],
	"grab": ["Hey! Hey, let go!", "What is this? What do you want?", "Somebody! Help!"],
	"tied": ["Mmph!", "Not so tight!", "You've got the wrong person!"],
	"asking": ["Have you seen %s? Two nights now.", "%s's bed hasn't been slept in. You know anything?"],
}


static func kind_for(n: Npc) -> String:
	if n.human.key == "cop":
		return "officer"
	var woman := n.human.key.begins_with("woman")
	var list := []
	for k: String in KINDS:
		var d: Dictionary = KINDS[k]
		if d.looks.is_empty():
			continue
		if d.has("cop") and randf() < 0.55 or d.has("costa") and randf() < 0.5:
			continue
		if d.looks.any(func(i: int) -> bool: return Crowd.LOOKS[i][0] == n.human.key):
			list.append(k)
	if list.is_empty():
		list = ["nurse", "student"] if woman else ["clerk", "gambler", "mover"]
	return list.pick_random()


## Everything there is to know about somebody, made up the first time it matters.
static func file(n: Npc, kind := "") -> Dictionary:
	if n.has_meta("file"):
		return n.get_meta("file")
	var reg := Regulars.card(int(n.get_meta("regular"))) if n.has_meta("regular") else {}
	if not reg.is_empty():
		kind = reg.kind
	if kind == "":
		kind = kind_for(n)
	var d: Dictionary = KINDS[kind]
	var woman := n.human.key.begins_with("woman")
	var h := Hideout.data()
	h.serial = int(h.serial) + 1
	var taken: Array = (h.guests + h.out).map(func(g: Dictionary) -> String: return g.name)
	for o: Variant in Game.world.crowd.npcs:
		if is_instance_valid(o) and o.has_meta("file"):
			taken.append(o.get_meta("file").name)
	var names := (WOMEN if woman else MEN).filter(func(q: String) -> bool: return q not in taken)
	var g := {"id": int(h.serial), "name": names.pick_random() if not names.is_empty() else (WOMEN if woman else MEN).pick_random(), "kind": kind, "look": n.look, "voice": n.voice, "woman": woman,
		"nerve": snappedf(randf_range(d.nerve[0], d.nerve[1]), 0.01), "money": roundi(randf_range(d.money[0], d.money[1]) / 5.0) * 5,
		"secret": (d.secrets as Array).pick_random(), "liar": randf() < (0.0 if kind == "priest" else 0.75 if kind == "gambler" else 0.28),
		"mood": 0.5, "trust": 0.0, "told": [], "room": -1, "fed": 1.0, "nights": 0, "tired": 0, "hurt": 0.0, "paid": false, "wear": Hideout.data().wear, "regular": -1}
	if not reg.is_empty(): # the same person every time
		g.name = reg.name
		g.regular = int(reg.id)
		g.money = int(d.money[0]) + (int(reg.id) * 37) % maxi(1, int(d.money[1]) - int(d.money[0]))
		g.secret = d.secrets[int(reg.id) % (d.secrets as Array).size()]
		if float(h.get("grudge", {}).get(str(reg.id), 0.0)) < 0.0:
			g.nerve = minf(1.0, float(g.nerve) + 0.12)
			g.mood = 0.3
	n.set_meta("file", g)
	return g


static func say(g: Dictionary, what: String) -> String:
	var d: Dictionary = KINDS[g.kind]
	if d.has(what):
		return (d[what] as Array).pick_random() if d[what] is Array else d[what]
	return (ALL[what] as Array).pick_random()


static func first(g: Dictionary) -> String:
	return str(g.name).get_slice(" ", 0)


static func mood_word(g: Dictionary) -> String:
	if float(g.fed) < 0.3:
		return "hungry and loud"
	return "scared stiff" if float(g.mood) < 0.2 else "nervous" if float(g.mood) < 0.45 else "bored" if float(g.mood) < 0.7 else "almost comfortable"


## What they may still be good for.
static func worth_word(g: Dictionary) -> String:
	var left: Array = []
	if int(g.money) > 0 and "cash" not in g.told:
		left.append("cash" if int(g.money) > 200 else "pocket money")
	if "secret" not in g.told:
		left.append("something they aren't saying")
	return "nothing more" if left.is_empty() else ", ".join(left)
