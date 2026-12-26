class_name Newspaper
## The Morning Ballast: what the city makes of last night. One headline, one photograph taken while it happened, a few lines with the real
## numbers in them, and something small about somebody else. Kept in the office, twenty issues deep.
const NAME := "THE MORNING BALLAST"
const DIR := "user://papers"
const KEEP := 20
const APART := 8                           # issues before a headline may come back
const STORY := [ # one for every night of the story
	["MAN'S CAR MISSING, MAN ALSO MISSING IT", "A sedan left its owner on the east side last night without saying where it was going."],
	["TAKEN IN HIS BATHROBE", "A man on Avenue B watched his car leave by hook. He gave police the plate, a description and a slipper."],
	["CAR ARRIVES EXACTLY WHERE IT WAS GOING", "Witnesses describe a delivery so careful that three people came out to look."],
	["THREE MEN FALL ON SAME FIST", "All three told the hospital they had walked into a door. The door has not been found."],
	["SMALL CAR FOLLOWED BY LARGER TRUCK", "Residents noticed nothing, then noticed it again two blocks later."],
	["TWO HUNDRED STEREOS PLAY THE SAME SONG", "A slow truck full of radios changed hands on the avenue. Nobody has asked for the receipt."],
	["BOAT LEAVES WITH THREE CARS, NO PASSENGERS", "The harbor master calls it a normal night. He has stopped asking what that means."],
	["BOOKKEEPER LOSES BOOK", "A nervous motorist is offering a reward for a ledger he says does not exist."],
	["POLICE ASK FOR POLICE CAR BACK", "The department wishes to stress that it knows exactly where the car was. Yesterday."],
	["CALL FROM PAYPHONE COSTS EVERYTHING", "A telephone rang on Mercer for eleven minutes. Then a great many people were in the street."],
	["TOW YARD HIRES ASSISTANT WITH OWN PENCIL", "Kessler Towing now employs two people. The coffee machine is under review."],
	["EVIDENCE GOES HOME EARLY", "One box is missing from the police lot. Officials call the remaining boxes 'plenty'."],
	["CITY CHECKS EVERYBODY TWICE", "Drivers waited an hour to be asked where they were going. Most had forgotten."],
	["MAN DRIVEN ACROSS TOWN IN TRUNK SAYS THANK YOU", "He declined to give his name, or to lie down again."],
	["CASH MACHINE LEAVES BANK", "It was last seen heading north, making sparks. Customers are asked to use the other one."],
	["DENTIST'S CAR SUFFERS EXTRACTION", "The insurers say it was an accident. The car says otherwise in several places."],
	["THIRTEEN CRATES, NO QUESTIONS", "A warehouse was emptied overnight. Neighbors report the sound of a very sad accordion."],
	["LEGAL PARKING NO LONGER ENOUGH", "Three cars were towed from a street where parking is free. One of them belongs to a judge."],
	["GRANDMOTHER, 90, MOVED WITH ALL HER LIGHTS ON", "A birthday was celebrated, a cake survived, and a building went dark for reasons under review."],
	["CAR RETURNED WITH ONE PIECE TOO FEW", "The owner's mother says it drives better now."],
	["POLICE GUARD WRONG CAR FOR NINE HOURS", "Three identical town cars have led to three identical mistakes."],
	["SHOPKEEPERS SAY EVERYTHING IS FINE", "They said it five times, in five shops, in the same words."],
	["FOUR HUNDRED POUNDS OF FISH ARRIVE EARLY", "A restaurant on Pell changed its whole menu before noon. All of it is soup."],
	["DEBT PAID, PARTIES STILL SHOUTING", "Neighbors heard a ledger being closed. Hard."],
	["MANY MEN MEET IN RAIN, FEWER LEAVE STANDING", "Police collected eleven hats from the pavement."],
	["VISITORS LEAVE TOW YARD FASTER THAN THEY CAME", "Some of them left without their car. One left without his shoes."],
	["PATIENT RECEIVES EIGHT VISITORS WITH ONE HAT", "The hospital has asked that ledgers be left at the front desk."],
	["MOTHER GETS LIFT, KEEPS LUNCH", "She rated the driver 'better than the ambulance'."],
	["BANDITS CAN'T FIND OWN CAR", "Three masked men asked two people for directions. One of them gave good ones."],
	["GARBAGE COLLECTED BY PRIVATE CITIZEN", "The city thanks whoever took bag number four. The city would like bag number four back."],
	["BUS CARRIES ELEVEN, STOPS FOR NOBODY", "Passengers describe the ride as long, wet and mostly horizontal."],
	["STRANGER WINS FIGHT, FORGETS TO BOW", "The purse was paid in ones. So was the bet against."],
	["STREET RACE DECIDED BY TOW HOOK", "The loser maintains he was ahead when he was lifted."],
	["ARMORED CAR STOLEN, DOORS STILL LOCKED", "It weighs seven tons and nobody saw it go past."],
	["SIX MEN SHARE FIVE SEATS", "The sixth would like his foot back."],
	["WALL OPENED, MAN INSIDE", "He had been there longer than the wallpaper."],
	["EVERY BRIDGE CLOSED, MAN BUYS COFFEE", "Police showed his picture to forty people. Thirty-nine asked for a better one."],
	["BROTHER CARRIED TO HOSPITAL BY BROTHER", "Both insisted the other one had started it, in 1971."],
	["THREE CARS ON ONE HOOK, CITY SLOWS DOWN TO WATCH", "Traffic was held up from Canal to Harlan. Nobody complained until it was over."],
	["PHONE RINGS ON MERCER, NOBODY ANSWERS", "Residents say it used to ring every night. They are sleeping better, and don't like it."],
]
## A certain dog. He is never named.
const DOG := ["A dog was seen in the passenger seat of a truck on Mercer. It looked straight ahead, like somebody going to work.", "A man has reported the theft of one trouser leg.", "Residents near the river ask whose dog that is. The dog didn't comment.", "Lost: one sandwich, with mustard. Suspect has four legs and one good ear.", "A dog barked at eleven minutes to three. The street agrees he had a point.", "Shoe found on roof. It has been chewed by an expert.", "The city reminds owners that dogs need a license. One dog has been seen reading the notice."]
## Free Roam: [what has to have happened, headline, article]. The first ones that fit and were not in the last eight papers are drawn from.
const ROAM := [
	["wife", "MAN TOWED WITH WIFE STILL IN CAR", "She describes the trip as the quietest hour of the marriage."],
	["towed", "PARKED LEGALLY, FOUND IN YARD", "%(cars) cars changed address last night. The signs are being checked for irony."],
	["towed", "HOOK SEEN AGAIN, CARS NOT SEEN AGAIN", "Owners of %(cars) vehicles are walking to work and thinking about it."],
	["cars3", "STREET LOSES %(cars) CARS, GAINS PARKING", "Residents are torn. The spaces were gone by nine."],
	["cars3", "INSURERS ASK CITY TO STAY HOME", "%(cars) claims before breakfast. One of them was for a bicycle."],
	["cars3", "WHERE DID ALL THESE CARS GO?", "Asked how %(cars) vehicles vanish in %(minutes) minutes, a police spokesman looked for his own."],
	["ko", "WAVE OF NAPPING HITS EAST SIDE", "%(kos) people were found asleep on the pavement. None had planned to be."],
	["ko", "%(kos) FALL DOWN, BLAME RAIN", "The rain has declined to comment."],
	["ko5", "HOSPITAL RUNS OUT OF ICE", "%(kos) patients arrived holding the same part of the same face."],
	["ko5", "BOXING CLUB DENIES INVOLVEMENT", "Its members were 'all home, resting'. %(kos) others were resting too."],
	["ko5", "SOMEBODY IS VERY GOOD AT THIS", "%(kos) down in one night. A dentist called it 'promising'."],
	["wanted1", "PATROL CAR WASHED, THEN CHASED", "An officer lost sight of a vehicle, then of his hat."],
	["wanted2", "SIRENS HEARD, REASON UNCLEAR", "Police followed something for %(minutes) minutes and would like to know what."],
	["wanted2", "POLICE CLOSE IN ON EMPTY ALLEY", "The alley was searched twice. It was a very thorough alley."],
	["wanted3", "WHOLE PRECINCT GOES FOR A DRIVE", "Every car was sent out. Most came back. Some came back shorter."],
	["wanted3", "CITY WAKES TO SIRENS, GOES BACK TO SLEEP", "Officials call the pursuit a success up to the point where it ended."],
	["quiet", "NOTHING HAPPENS, POLICE SUSPICIOUS", "Officers spent the night waiting for something. They are now following each other."],
	["quiet", "TOW TRUCK OBEYS LAW", "Three people wrote in to report it. One enclosed a photograph."],
	["quiet", "RAIN CONTINUES", "It was wet. It will be wet. Turn to page six for wet."],
	["quiet", "MAN SEEN DRIVING WITHIN SPEED LIMIT", "A line of forty cars formed behind him. Several drivers wept."],
	["taken", "SOMEBODY DIDN'T COME HOME", "Friends say it isn't like them. Neighbors say it's exactly like them."],
	["taken", "CARPET SEEN KICKING ON AVENUE", "It was carried over a shoulder. Witnesses thought it was a large carpet, then a small one."],
	["taken2", "%(taken) PEOPLE LATE FOR WORK, STILL LATE", "One employer has begun a list. The list is also missing."],
	["held5", "RENT DROPS AS TENANTS VANISH", "%(held) apartments stand empty tonight. A landlord calls it 'a start'."],
	["held5", "OLD COLD STORE ON MERCER 'SOUNDS BUSY'", "Neighbors hear knocking. The building has been vacant since 1974, says the building."],
	["freed", "MISSING MAN BACK, COMPLAINS ABOUT EGGS", "He won't say where he was. He did say there was no hot sauce."],
	["freed", "BACK FROM NOWHERE, WITH OPINIONS", "%(freed) people walked home last night and asked what day it was."],
	["payoff", "REUNION OUTSIDE SHOP, MONEY CHANGES HANDS", "A family is together again. It cost them $%(sum), and they're not sure about it."],
	["raid", "POLICE RAID GARAGE, FREE EVERYBODY", "All were fed, dry and furious. One asked whether the room was still available."],
	["raid", "THIRTEEN DOORS, NO EXPLANATION", "Detectives found numbered rooms, a clock and a very good coffee machine."],
	["robbed", "%(place) ROBBED, CUSTOMERS UNSURPRISED", "$%(sum) is missing. So is the man who took it, and one spoon."],
	["robbed", "HOLDUP ON MERCER: 'HE SAID PLEASE'", "Nobody was hurt. The person at the register has asked for a chair."],
	["robbed", "POLICE SURROUND STORE, ALSO LAUNDRY", "They would like to thank the public for standing exactly in the way."],
	["shots", "LOUD NOISE EXPLAINED BY LOUDER NOISE", "Shots were heard on the avenue. Then a great deal of running was heard."],
	["shots", "THUNDER, SAYS MAN HOLDING THUNDER", "Residents counted %(shots). The weather service counted none."],
	["crime:bank", "BANK EMPTIED, FLOOR LEFT CLEAN", "'They held the door for each other,' says a guard. The money belonged to a Mr. Costa, who isn't available."],
	["crime:rip", "GATE, WALL, PART OF SHOP STOLEN", "'They left the bell,' says the owner. 'It still rings.'"],
	["crime:hijack", "TRUCK STOLEN, CONTENTS ALSO SURPRISED", "The driver was left at the curb with his sandwich. He describes the thieves as considerate."],
	["crime:getaway", "ROBBERS ESCAPE, SEATBELTS FASTENED", "Three men and a bag left at speed. A child waved. One waved back."],
	["crime:insurance", "CAR DROWNS IN SUSPICIOUSLY DRY STREET", "Its owner was 'devastated' and 'already looking at coupes'."],
	["crime:scam", "TOW COMPANY OFFERS FAIR PRICE, CUSTOMERS FRIGHTENED", "Nobody could explain the fee. Everybody had paid it."],
	["crime:armored", "ARMORED CAR FOLLOWS HOOK HOME", "The guards noticed when they reached for the radio and got a street lamp."],
	["crime:money", "TOKEN MONEY MISSES ITS STOP", "Six bags of small change left the train between stations. Police are looking for somebody who jingles."],
	["crime:protection", "BLOCK NOW SAFE FROM MAN WHO MAKES IT UNSAFE", "Shop owners praise the new arrangement in identical handwriting."],
	["crime:smuggle", "TRUNK FULL OF NOTHING, SAYS MAN SWEATING", "The nothing was later valued at several hundred dollars."],
	["crime:chop", "ONE CAR FOUND IN NINE PLACES", "Its owner has identified the doors."],
	["rich", "SOMEBODY IS DOING WELL", "Banks report a quiet night. A man in a wet coat reports a heavy pocket."],
	["nicks", "WITNESSES AGREE: IT WAS NICK", "Asked which Nick, they agreed again."],
	["nicks", "MAN SEEN IN %(nicks) PLACES AT ONCE", "The department has ruled out twins. It is looking into buses."],
	["nicks", "POLICE DRAWING SHOWS SAME MAN %(nicks) TIMES", "The artist was asked to try again. He has asked for a bigger sheet of paper."],
	["nicks", "SUSPECT PASSES SUSPECT, BOTH WAVE", "An officer who followed one of them says he is no longer sure which."],
	["nicks", "ONE TOW COMPANY, %(nicks) DRIVERS, ONE SIGNATURE", "A clerk calls the handwriting 'different every time, and always Nick'."],
	["", "MAN DESCRIBES SUSPECT AS 'MAN'", "Police have thanked him. A drawing has been made. It's a man."],
	["", "STREET LAMP ON HARLAN FIXED, RESIDENTS MISS THE DARK", "It shows the street, they say. Nobody had asked to see the street."],
	["", "PARKING SIGN CONTRADICTS PARKING SIGN", "A third sign has been put up to settle it. It says 'Maybe'."],
	["", "TOW TRUCK POLITE, SAYS PIGEON LADY", "He waited for all of them to cross. There were sixty."],
	["", "FERRY LATE, FOG BLAMED, FOG UNAVAILABLE", "The captain says he arrived somewhere. He is asking where."],
	["", "DINER WINS AWARD FOR COFFEE, DEMANDS RECOUNT", "'It must be a mistake,' says the cook. The judges are resting."],
	["", "EXPERTS: NIGHT DARKER THAN DAY", "The study took nine years. It was mostly done at night."],
	["", "HAVE YOU SEEN THIS HOOK?", "It is large, it is rusty, and it was behind you a minute ago."],
	["", "CITY COUNCIL VOTES TO LOOK INTO IT", "The vote was nine to four. Nobody could say what it was."],
]
const SMALL := ["Lost: one glove, left. Found: one glove, left. Owners have met and are not speaking.", "A pigeon has held up the 4:15 for the third day. It has a seat now.", "Correction: yesterday's crossword had no answers. We are told this was the point.", "Woman, 71, returns library book from 1938. She didn't care for the ending.", "The deli on Pell has renamed its smallest coffee 'large'.", "A man has been stuck in a revolving door since Tuesday. He says it's going well.", "For sale: parachute, used once, small stain.", "Dog elected treasurer of tenants' association. Books in order for first time.", "The clock on Harlan is right twice a day. The committee will settle for once.",
	"Weather: yes.", "Rooftop garden wins prize. Judges could not find the stairs down.", "Ventriloquist and partner no longer on speaking terms.", "Man finds own wallet on third attempt.", "A piano was delivered to the wrong house and has refused to leave.", "Local bakery apologizes for the raisins.", "The mayor's umbrella has turned inside out. The mayor is standing by it.", "Chess game in the park enters ninth year. Black to move.", "Subway singer asked to stop, asked to continue, asked to pick a key.", "Wanted: man to hold ladder. Previous man let go.", "An elevator on Bayard has been declared a landmark. It hasn't moved since."]
static var shots: Array = []                # photographs of tonight: [how much it matters, Image]
static var cool := 0.0
static var log_: Array = []                 # what else happened: [kind, data]


static func fresh() -> void:
	shots.clear()
	log_.clear()
	cool = 0.0


static func note(kind: String, data := {}) -> void:
	if Homes.ask("paper", [kind, data]):
		return
	log_.append([kind, data])
	Antenna.about({"robbed": "rob", "bar": "rob", "pawn": "rob", "shots": "shots", "panic": "crash"}.get(kind, ""))


## A photograph of what is happening now, without the writing on the screen. A few each night at most.
static func snap(why: String) -> void:
	var worth: int = {"start": 0, "wanted1": 2, "wanted2": 3, "wanted3": 5, "taken": 4, "shot": 5, "raid": 6, "ko": 1, "tow": 2}.get(why, 1)
	var now := Time.get_ticks_msec() * 0.001
	if DisplayServer.get_name() == "headless" or now < cool or shots.size() >= 7 or Game.world == null:
		return
	if shots.any(func(s: Array) -> bool: return s[0] >= worth):
		return
	cool = now + 25.0
	await RenderingServer.frame_post_draw
	if Game.world == null or not is_instance_valid(Game.world):
		return
	var im := Game.world.get_viewport().get_texture().get_image()
	if im == null or im.is_empty():
		return
	var w := im.get_width()
	var h := im.get_height()
	im = im.get_region(Rect2i(int(w * 0.16), int(h * 0.15), int(w * 0.68), int(h * 0.58)))
	im.resize(720, 346, Image.INTERPOLATE_BILINEAR)
	shots.append([worth, im])


static func _facts() -> Dictionary:
	var s := Game.stats
	var f := {"cars": int(s.cars), "kos": int(s.knockouts), "peak": int(s.peak), "minutes": maxi(2, int(s.time / 60.0)), "taken": int(s.get("taken", 0)), "freed": int(s.get("freed", 0)), "raids": int(s.get("raids", 0)), "shots": int(s.get("shots", 0)), "held": Hideout.data().guests.size(), "sum": 0, "tags": [""]}
	var t: Array = f.tags
	if f.cars >= 1:
		t.append("towed")
	if f.cars >= 3:
		t.append("cars3")
	if f.kos >= 1:
		t.append("ko")
	if f.kos >= 5:
		t.append("ko5")
	if f.peak > 0:
		t.append("wanted%d" % f.peak)
	if f.cars == 0 and f.kos == 0 and f.peak == 0 and f.taken == 0:
		t.append("quiet")
	f.nicks = maxi(1, Net.me.cards.size()) if Net.me else 1
	if f.nicks > 1: # all of them together, and nobody can say who did what
		t.erase("quiet")
		for s2: Dictionary in Homes.me.tally.values():
			for q: Array in [["cars", "cars"], ["kos", "knockouts"], ["taken", "taken"], ["freed", "freed"], ["raids", "raids"], ["shots", "shots"]]:
				if q[0] != "raids":
					f[q[0]] = int(f.get(q[0], 0)) + int(s2.get(q[1], 0))
			f.peak = maxi(f.peak, int(s2.get("peak", 0)))
		for q: Array in [["nicks", true], ["towed", f.cars >= 1], ["cars3", f.cars >= 3], ["ko", f.kos >= 1], ["ko5", f.kos >= 5], ["quiet", f.cars + f.kos + f.peak + f.taken == 0]]:
			if q[1] and q[0] not in t:
				t.append(q[0])
	for q: Array in [["taken", f.taken > 0], ["taken2", f.taken > 1], ["held5", f.held >= 5], ["freed", f.freed > 0], ["raid", f.raids > 0], ["shots", f.shots > 0], ["rich", Save.cash > 20000]]:
		if q[1]:
			t.append(q[0])
	for e: Array in log_:
		t.append("crime:" + str(e[1].kind) if e[0] == "crime" else e[0])
		if e[0] == "payoff":
			f.sum = int(e[1].sum)
		if e[0] == "robbed":
			f.sum = int(e[1].sum)
			f.place = str(e[1].place).to_upper()
	return f


static func _fill(text: String, f: Dictionary) -> String:
	for k: String in ["cars", "kos", "minutes", "taken", "freed", "held", "shots", "sum", "place", "nicks"]:
		text = text.replace("%(" + k + ")", str(f.get(k, "STORE")))
	return text


static func write_roam() -> Dictionary:
	var f := _facts()
	var lately: Array = Hideout.data().heads.slice(-APART)
	var fits: Array = []
	for i in ROAM.size():
		if ROAM[i][0] in f.tags and i not in lately:
			for n in (1 if ROAM[i][0] == "" else 4): # what happened comes before what always happens
				fits.append(i)
	var i: int = fits.pick_random() if not fits.is_empty() else ROAM.size() - 1
	Hideout.data().heads.append(i)
	Hideout.data().heads = Hideout.data().heads.slice(-APART)
	return _print(_fill(ROAM[i][1], f), _fill(ROAM[i][2], f), f, 0)


static func write_night(night: int) -> Dictionary:
	var f := _facts()
	var e: Array = STORY[clampi(night, 1, STORY.size()) - 1]
	return _print(e[0], e[1], f, night)


## The second paragraph is counted, not made up.
static func _numbers(f: Dictionary) -> String:
	var out := []
	if f.cars > 0:
		out.append("%d %s missing" % [f.cars, "car is" if f.cars == 1 else "cars are"])
	if f.kos > 0:
		out.append("%d %s treated for sudden sleep" % [f.kos, "person was" if f.kos == 1 else "people were"])
	if f.taken > 0:
		out.append("%d %s not come home" % [f.taken, "has" if f.taken == 1 else "have"])
	var tail: String = ["Police had no part in any of it.", "One patrol car was involved.", "Several patrol cars were involved.", "Every patrol car was involved."][clampi(f.peak, 0, 3)]
	if int(f.get("nicks", 1)) > 1:
		tail += " Everybody who saw anything saw the same man, in %d different coats." % f.nicks
	return ("%s in %d minutes. %s" % [", ".join(out).left(1).to_upper() + ", ".join(out).substr(1), f.minutes, tail]) if not out.is_empty() else "Nothing else was reported in %d minutes. %s" % [f.minutes, tail]


static func _print(head: String, text: String, f: Dictionary, night: int) -> Dictionary:
	var d := Hideout.data()
	var old: Array = d.papers.map(func(p: Dictionary) -> String: return p.small)
	var small: Array = SMALL.filter(func(s: String) -> bool: return s not in old.slice(-APART))
	if night == 0 and Mutt.home() and randf() < 0.4:
		var about: Array = DOG.filter(func(s: String) -> bool: return s not in old.slice(-APART))
		small = about if not about.is_empty() else small
	d.serial = int(d.serial) + 1
	var paper := {"no": int(d.serial), "night": night, "head": head, "text": text, "more": _numbers(f), "small": small.pick_random(), "photo": ""}
	if not shots.is_empty():
		var best: Array = shots.back() # what mattered most, and of those the last
		DirAccess.make_dir_recursive_absolute(DIR)
		var path := "%s/%d.jpg" % [DIR, paper.no]
		if (best[1] as Image).save_jpg(path, 0.86) == OK:
			paper.photo = path
	d.papers.append(paper)
	while d.papers.size() > KEEP:
		var out: Dictionary = d.papers.pop_front()
		if str(out.photo).begins_with(DIR + "/") and FileAccess.file_exists(out.photo):
			DirAccess.remove_absolute(out.photo)
	Save.keep()
	fresh()
	return paper


static func last() -> Dictionary:
	var p: Array = Hideout.data().papers
	return p.back() if not p.is_empty() else {}


static func archive() -> void:
	var rows := []
	var list: Array = Hideout.data().papers.duplicate()
	list.reverse()
	for p: Dictionary in list:
		rows.append([str(p.head), func() -> void: Game.paper_opened.emit(p)])
	Hideout.page("Old papers", "Nobody else keeps these", rows)


static func picture(p: Dictionary) -> Texture2D:
	if str(p.get("photo", "")) == "" or not FileAccess.file_exists(p.photo):
		return null
	var im := Image.load_from_file(p.photo)
	return ImageTexture.create_from_image(im) if im else null
