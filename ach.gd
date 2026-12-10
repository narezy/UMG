extends Node

signal unlocked(id: String, title: String, desc: String)

const PATH := "user://achievements.cfg"
const LIST := [
	["return", "return to sender", "kill a green dude with his own brick"],
	["kamikaze", "friendly fire", "a bomber blows up two of his friends"],
	["speed300", "speed demon", "reach 300 studs/s"],
	["speed500", "lightspeed", "reach 500 studs/s"],
	["homerun", "home run derby", "punt a dude 100 m"],
	["strike3", "turkey", "one flying dude bowls over three others"],
	["chain10", "chain reaction", "blow up 10 barrels in one chain"],
	["trickshot", "trickshot", "ricochet through three coins"],
	["bank100", "piggy bank", "have 100 coins"],
	["untitled", "UNTITLED!!", "reach the top style rank"],
	["rings50", "frequent flyer", "fly through 50 boost rings"],
	["air10", "hang time", "stay in the air for 10 seconds"],
	["parry10", "parry god", "parry 10 times in one life"],
	["wave10", "survivor", "reach wave 10"],
	["boss", "noob slayer", "defeat the mega noob"],
	["sniped", "counter snipe", "kill a sniper with a ricochet"],
	["yoink", "get over here", "hook a dude and kick him to death"],
	["gutter", "gutter ball", "kill a dude with a bowling ball"],
	["untouchable", "untouchable", "clear a wave without getting hit"],
	["ninja", "too slow", "parry a ninja"],
	["crate", "special delivery", "kick a mega noob crate back at him"],
	["oof", "oof", "die for the first time"],
	["graduate", "graduate", "finish the tutorial"],
	["garry", "sandbox god", "spawn 50 things in umod"],
	["spider", "spider-blox", "swing with two hooks at once"],
	["combo", "left right goodnight", "land a double kick or punch combo"],
	["dripped", "dripped out", "unlock a weapon skin"],
	["wardrobe", "full arsenal", "unlock every weapon skin"],
]

var main: Node
var got := {}
var counters := {}


func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for id: String in cfg.get_section_keys("got") if cfg.has_section("got") else []:
			got[id] = true
		for id: String in cfg.get_section_keys("count") if cfg.has_section("count") else []:
			counters[id] = int(cfg.get_value("count", id, 0))


func _allowed(id: String) -> bool:
	if main == null:
		return true
	var m: String = main.mode
	if id == "graduate":
		return m == "tutorial"
	if id == "garry":
		return m == "umod"
	if id == "dripped" or id == "wardrobe":
		return true
	return m == "evil"


func unlock(id: String) -> void:
	if got.has(id) or not _allowed(id):
		return
	for a: Array in LIST:
		if a[0] == id:
			got[id] = true
			_save()
			unlocked.emit(id, a[1], a[2])
			return


func count(id: String, by := 1) -> int:
	if main != null:
		var m: String = main.mode
		if id == "spawned":
			if m != "umod":
				return int(counters.get(id, 0))
		elif m != "evil":
			return int(counters.get(id, 0))
	counters[id] = int(counters.get(id, 0)) + by
	_save()
	return counters[id]


func total() -> int:
	return got.size()


func _save() -> void:
	var cfg := ConfigFile.new()
	for id: String in got:
		cfg.set_value("got", id, true)
	for id: String in counters:
		cfg.set_value("count", id, counters[id])
	cfg.save(PATH)
