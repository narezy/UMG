extends Node

const STEPS := [
	["move", "move around", "wasd to move", "left stick to move"],
	["jump", "jump", "space to jump", "tap jump"],
	["slide", "slide", "hold ctrl while running", "hold slide while running"],
	["hop", "slide hop", "jump right as the slide starts. it keeps your speed and adds more", "tap jump right as the slide starts"],
	["wallrun", "wallrun", "jump at the purple walls to the east at an angle and hold forward", "jump at the purple walls to the east at an angle"],
	["dash", "dash", "shift to dash. three charges", "tap dash. three charges"],
	["hook", "grappling hook", "aim at a floating cube, hold e (or q) to swing", "aim at a floating cube, hold hook"],
	["hand", "bare hands & dual hooks", "press 2 (or scroll wheel) for bare hands, then hold q and e together to double swing", "tap hand, then hold l-hook and r-hook together"],
	["kick", "melee", "with bare hands use lmb and rmb to punch (or f to kick with blaster)", "tap l-punch/r-punch (or kick with blaster)"],
	["shoot", "shoot", "press 1 (or scroll wheel) for blaster, lmb to shoot. kill that noob", "switch to gun, hold shoot. kill that noob"],
	["coin", "coin trick", "g to toss a coin, then shoot it. it bounces into a head", "tap coin, then shoot it. it bounces into a head"],
	["parry", "parry", "when a dude shows a red ! kick him right then", "when a dude shows a red ! tap kick right then"],
	["brick", "return to sender", "kick a flying brick back at the green dude", "kick a flying brick back at the green dude"],
	["done", "you're ready!", "go have fun", "go have fun"],
]

const VR := {
	"move": "push off the floor with your hands to run and jump, right stick to turn", "jump": "push off the floor with your hands, or press A", "slide": "hold left grip while moving",
	"hop": "press A right as the slide starts", "wallrun": "jump at the purple walls to the east at an angle",
	"dash": "B to dash. three charges", "hook": "point your left hand at a floating cube, hold left trigger",
	"hand": "press left X for bare hand, then pull both triggers to double swing",
	"kick": "swing either hand fast in front of you to punch", "shoot": "press left X for blaster, right trigger to shoot. kill that noob", "coin": "click the right stick to toss a coin, then shoot it",
	"parry": "when a dude shows a red ! punch him right then", "brick": "punch a flying brick back at the green dude", "done": "go have fun",
}

var main: Node
var step := -1
var start_pos := Vector3.ZERO
var dummy: Node3D
var done_t := 0.0


func _ready() -> void:
	set_process(false)


func begin() -> void:
	step = -1
	_next()
	set_process(true)


func stop() -> void:
	step = -1
	set_process(false)
	main.hud.tutorial("", "", 0, 0)


func _text() -> void:
	var s: Array = STEPS[step]
	var text: String = VR[s[0]] if main.vr_on else (s[3] if main.touch else s[2])
	main.hud.tutorial(s[1], text, step + 1, STEPS.size())


func _next() -> void:
	step += 1
	start_pos = main.player.global_position
	_text()
	main.sfx.play("trick", 2.0, 1.3)
	match String(STEPS[step][0]):
		"shoot", "coin", "parry":
			_dummy("noob", 14.0 if STEPS[step][0] != "parry" else 7.0)
			if STEPS[step][0] == "coin" and main.coins.bank < 3:
				main.coins.bank = 3
				main.hud.coin(3)
		"brick":
			_dummy("thrower", 22.0)
		"done":
			main.ach.unlock("graduate")
			done_t = 4.0


func _dummy(kind: String, dist: float) -> void:
	if dummy and is_instance_valid(dummy) and not dummy.dead:
		dummy.queue_free()
	var p: CharacterBody3D = main.player
	var f: Vector3 = -p.cam.global_basis.z
	f.y = 0.0
	f = f.normalized()
	var at: Vector3 = p.global_position + f * dist
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 60.0, at + Vector3.DOWN * 60.0, 1)
	var r: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		at = r.position
	dummy = main.horde.spawn_at(kind, at + Vector3.UP * 0.1)


func event(id: String) -> void:
	if step < 0 or step >= STEPS.size():
		return
	var want: String = STEPS[step][0]
	if id == want:
		_next()


func _process(delta: float) -> void:
	if step < 0:
		return
	var want: String = STEPS[step][0]
	if want == "move" and main.player.global_position.distance_to(start_pos) > 12.0:
		_next()
	elif want in ["shoot", "coin", "parry", "brick"] and (dummy == null or not is_instance_valid(dummy) or dummy.dead):
		if want == "shoot":
			_next()
		else:
			_dummy("noob" if want != "brick" else "thrower", 14.0 if want == "coin" else (7.0 if want == "parry" else 22.0))
	elif want == "done":
		done_t -= delta
		if done_t <= 0.0:
			stop()
			main.start("evil")
