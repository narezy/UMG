extends RefCounted

const LINES := {
	"idle": [
		"hi", "can i have ur stuff", "free robux??", "pls be my friend", "im gonna get u", "lol", "bro",
		"who r u", "1v1 me", "my mom says 5 more min", "lag", "is this the obby", "i have 3 robux",
		"stop running!!", "wait for me", "u cant run forever", "admin pls", "how do i jump",
		"nice hair", "follow me", "hello??", "u look like a noob", "give me ur gun", "brb",
		"where is the shop", "can u stop", "i will tell my dad", "im the best", "trade?", "67",
		"im not even trying", "wanna be friends", "ur mine", "hide and seek!!", "tag ur it",
	],
	"hurt": [
		"ow", "hey!", "rude", "stop", "that hurt", "reported", "my arm!!", "not cool", "bro what",
		"OW", "why", "u hit me", "mom!!", "ouch", "omg", "hacker", "lag!!",
	],
	"fly": [
		"AAAAA", "WEEEE", "im flying", "NOOOO", "MOM!!", "wheeee", "help", "this is fine",
		"AAAAAAAAA", "i can see my house", "bye", "WHYYY", "noooo my robux", "OH NO", "YIPPEE",
		"im a bird", "AAA AAA AAA", "aaaaa",
	],
	"punch": [
		"ez", "get rekt", "lol", "noob", "gotcha", "skill issue", "bonk", "haha", "slap", "take that",
	],
	"gloat": ["gg ez", "gg", "ez", "lol noob", "get good", "L", "too easy", "gg no re", "dance time"],
	"fast": [
		"HOW", "hacker!!", "speed hacks", "report him", "slow down!!", "wait up", "no fair",
		"he is so fast", "WHAT", "how is he that fast", "cheater",
	],
	"yank": ["huh", "wait", "HEY", "no no no", "where am i going", "AAAA", "put me down"],
	"bounce": ["boing", "WOO", "AAAAA", "help", "not again"],
}
const PRE := ["xX_", "", "", "", "itz", "Mr", "lil", "the", "real", "not"]
const CORE := [
	"noob", "bacon", "guest", "pro", "slayer", "gamer", "dude", "builder", "potato", "speedy", "toxic",
	"oof", "blox", "ninja", "cookie", "pizza", "dino", "sigma", "chungus", "tryhard", "wizard", "duck",
]
const POST := ["_Xx", "123", "67", "2009", "_YT", "_pro", "TTV", "", "", "_1337", "_lol", "777", "xd"]


static func pick(kind: String) -> String:
	var a: Array = LINES[kind]
	return a[randi() % a.size()]


static func username() -> String:
	var core: String = CORE[randi() % CORE.size()]
	if randf() < 0.4:
		core = core.capitalize()
	var post: String = POST[randi() % POST.size()]
	if core.to_lower() == "guest":
		return "Guest " + str(randi_range(1000, 9999))
	return PRE[randi() % PRE.size()] + core + post
