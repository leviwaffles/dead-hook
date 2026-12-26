class_name RoofTalk
## What is said on the roof, at the switch and over the police radio. All of it has a voice (tools/build-voices.py).
const DANNY := {
	"bridge": ["It bends. Is it meant to bend?", "I'm looking at the back of your head. That's my whole plan.", "Somebody built this. Somebody like us. That's what worries me.", "Four floors. I counted on the way up. I wish I hadn't."],
	"watch": ["I'm watching. Nothing. More nothing. Okay, a pigeon.", "Give me the big glasses. I was born for this.", "Quiet tonight. I don't trust it. I don't trust loud, either."],
	"patrol": ["Police car! On the street! It's got the hat on and everything!", "Boss! Blue and white, going slow, looking at us!", "Cops! One car! He's eating something!", "Patrol! Everybody look poor!"],
	"wake": ["I wasn't asleep. I was listening to my eyelids.", "What? Who? I saw everything.", "Five minutes. Or two hours. I had a dream I was tall."],
	"switch": ["That's not funny. I was on the ladder.", "Who did that? I'm holding a hammer in the dark.", "My heart is on the floor. Somebody step around it."],
	"cook": ["I turned it over. The other side is worse.", "It's not burned. It's shy.", "The recipe says hot dogs. I got as far as hot.", "Eat around the black part. Okay, eat the black part.", "I put sugar on it. I thought it was salt. I stand by it."],
	"fire": ["I like it up here. Nobody's bleeding.", "My mother said I'd never have a view.", "You can see the river from here. You can smell it from anywhere.", "The dog took my spot. I'm not going to argue with him.", "You hear that? No, me neither. Nice, huh?", "If I had money I'd still sit here. I'd bring a better chair.", "That one's a satellite. Or a plane. Or it's coming here.", "I told my mother I work in hospitality.", "One night I'm going to bring a cake up here. For no reason."],
}
const NICK := ["I used to be scared of roofs. Then I met the ground floor.", "Best table in the city. No waiter, no check.", "Somewhere down there somebody can't find his car.", "Sit down. It'll all still be wrong in an hour.", "Rain on the awning. That's the whole band.", "I came up here to think. So far I've had a hot dog.", "Don't get comfortable. That's how they find you.", "You see that light? That's a guy who paid his electric.", "I've slept in worse places than this chair. Better, too, but not lately."]
const RADIO := [
	"Four eleven, that wasn't a gunshot. That was the sergeant's knee.", "Any unit near Mercer, a man says his house was robbed. He says they took the stairs. No, the actual stairs.",
	"Seven oh two, the horse is not evidence. Take the horse back.", "Caller reports a ghost in the laundry. Caller has now apologized to the ghost.",
	"Whoever has the good flashlight, we know. We all know.", "Three twelve, a lady says her parrot has been arrested. Please check the cells for a parrot.",
	"Unit nine, you're parked in front of the station. You are the double parker.", "Be advised, the suspect is about six feet, or five feet, or sitting down.",
	"A man on Harbor Street is selling a bridge. This time he has the paperwork.", "Dispatch, we caught him. He was asleep in our car. Yes, in the back. Yes, locked.",
	"All units, somebody has been answering this radio as the mayor. Mister Mayor, please stop.", "Six fourteen, that's not a body. That's a rolled up carpet. Tell the carpet we're sorry.",
	"Report of a loud argument on the third floor. Both of them say they won.", "The coffee machine is down. I repeat, the coffee machine is down. This is not a drill.",
	"Two oh five, please describe the cat. No. Please describe the crime.", "Caller says a man in a mask stole his mask.",
	"Would whoever put a hat on the statue come back for the hat.", "Unit four is stuck in the car wash again. Give him six minutes.",
	"Eight sixteen, the pigeons are allowed to be there.", "A cab driver says he's lost. He'd like us not to tell the passenger.",
	"We have a complaint about the siren. From unit twelve. About his own siren.", "Man on a roof with a grill. Neighbors want to know if there's enough.",
	"Break-in at the bakery. Nothing taken. Several things tasted.", "Whoever wrote help me on the fingerprint dust, that was not funny. It was a little funny.",
]
## What they say about the players: by what has just happened.
const ABOUT := {
	"tow": ["Another car gone from the curb. Third caller tonight says a tow truck. They all say a tow truck.", "He says his car was towed. We didn't tow it. Did anybody here tow it?"],
	"rob": ["Somebody robbed a store and said please. That's him again.", "The clerk can't describe him. He says he had kind eyes and a crowbar."],
	"shots": ["Shots fired. The caller says two. The caller's wife says one and an echo.", "Everybody heard a shot. Nobody saw one. Write down everybody."],
	"crash": ["Hit and run. The caller got the plate. The caller has the whole bumper.", "Unit on scene says there's no accident. There's just half of one."],
	"gone": ["He got away on foot. We had four cars. I don't want to talk about it.", "Subject lost. He went left. We all went left. It was the other left."],
	"raid": ["The tow yard on Mercer. It went dark in there. We'd like to go home now."],
	"sent": ["We got a tip. We went. There was nothing there but a very surprised man.", "Somebody keeps sending us places. I've seen more of this city than my wife."],
	"quiet": ["Quiet night at the tow yard. Too quiet. I'd like it on record that I said too quiet."],
}
const WORD := ["Somebody wants a look inside the tow yard on Mercer. Not yet. Soon.", "Checkpoint is up. Everybody who drives past gets a look in the trunk.", "That voice again. Find out where that voice is."]
static var used := {}


## One nobody has heard lately.
static func pick(list: Array) -> String:
	var left_ := list.filter(func(t: String) -> bool: return not used.has(t))
	if left_.is_empty():
		for t: String in list:
			used.erase(t)
		left_ = list
	var t: String = left_.pick_random()
	used[t] = true
	return t


static func danny(man: Npc, what: String, seconds := 3.0) -> void:
	if is_instance_valid(man) and man.state != Npc.S.DOWN:
		Game.shout(man, pick(DANNY[what]), seconds)
