extends Node3D

const Enemy := preload("res://enemy.gd")
const Talk := preload("res://talk.gd")
const Prop := preload("res://prop.gd")

signal wave_started(n: int)
signal wave_cleared(n: int)
signal killed(text: String, points: int)
signal streak(n: int)
signal talked
signal yelled(pitch: float)
signal popped
signal boomed
signal style(text: String, points: int)
signal float_text(pos: Vector3, text: String, color: Color, size: int)
signal rank_up(n: int)
signal spawned
signal beeped
signal blinked
signal sniped
signal achieve(id: String)
signal slowmo_req
signal sticker(pos: Vector3, text: String, c: Color)
signal boss_joined

const MAX_ALIVE := 26
const BREAK := 4.0
const ORB_SPEED := 22.0
const ORB_DMG := 10.0
const RANKS := [1.0, 1.5, 2.25, 3.25, 4.5, 6.0, 7.5]
const RANK_NAMES := ["", "nice", "cool", "sick", "insane", "unreal", "UNTITLED!!"]

var player: CharacterBody3D
var fx: Node3D
var props: Node3D
var coins: Node3D
var flyers: Array[Enemy] = []
var bowl_t := 0.0
var waves := true
var boom_mul := 1.0
var frozen := false
var boss: Enemy
var hurt_wave := false
var chain_n := 0
var chain_ms := 0
var crumbs: Array[Vector3] = []
var crumb_base := 0
var crumb_t := 0.0
var taunt_t := 3.0
var enabled := true
var wave := 0
var fighting := false
var to_spawn := 0
var spawn_t := 0.0
var break_t := 3.0
var alive: Array[Enemy] = []
var orbs: Array = []
var score := 0
var combo := 1.0
var combo_t := 0.0
var rank_shown := 0
var streak_n := 0
var streak_t := 0.0
var sep_t := 0.0
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()
	player.hurt_taken.connect(func(_a: float) -> void: hurt_wave = true)


func _physics_process(delta: float) -> void:
	_orbs(delta)
	var keep: Array[Enemy] = []
	for e in alive:
		if is_instance_valid(e) and not e.dead:
			keep.append(e)
	alive = keep
	if boss and (not is_instance_valid(boss) or boss.dead):
		boss = null
	combo_t -= delta
	if combo_t <= 0.0:
		combo = maxf(1.0, combo - delta * (0.5 + combo * 0.12))
	var rk := rank()
	if rk > rank_shown:
		rank_up.emit(rk)
	rank_shown = rk
	streak_t -= delta
	_crumbs(delta)
	bowl_t -= delta
	if bowl_t <= 0.0:
		bowl_t = 1.0 / 60.0
		_bowl()
		_crush()
	if not enabled or player.dead:
		return
	taunt_t -= delta
	if taunt_t <= 0.0:
		taunt_t = 2.5
		if player.horizontal_speed() > 32.0:
			_taunt()
	if not waves:
		pass
	elif fighting:
		if to_spawn > 0:
			spawn_t -= delta
			if spawn_t <= 0.0 and alive.size() < MAX_ALIVE:
				_spawn()
				to_spawn -= 1
				spawn_t = rng.randf_range(0.2, 0.45)
		elif alive.is_empty():
			fighting = false
			break_t = BREAK
			wave_cleared.emit(wave)
			if not hurt_wave:
				achieve.emit("untouchable")
	else:
		break_t -= delta
		if break_t <= 0.0:
			wave += 1
			fighting = true
			hurt_wave = false
			to_spawn = mini(5 + wave * 4, 90)
			spawn_t = 0.0
			wave_started.emit(wave)
			if wave >= 10:
				achieve.emit("wave10")
			if wave % 5 == 0:
				_spawn("boss")
				to_spawn = 3 + wave * 2
	sep_t -= delta
	if sep_t <= 0.0:
		sep_t = 1.0 / 30.0
		_separate()
	_ram()


func left() -> int:
	return alive.size() + to_spawn


func hp_scale() -> float:
	return 1.0 + maxf(0.0, wave - 4.0) * 0.08


func _pick() -> String:
	var table := [["noob", 1, 10.0], ["speedy", 2, 4.0], ["hopper", 2, 3.0], ["thrower", 3, 3.0], ["bomber", 3, 3.0],
		["ninja", 4, 2.5], ["flyer", 4, 2.5], ["big", 5, 1.5], ["sniper", 6, 2.0]]
	var total := 0.0
	for t: Array in table:
		if wave >= int(t[1]):
			total += float(t[2])
	var roll := rng.randf() * total
	for t: Array in table:
		if wave >= int(t[1]):
			roll -= float(t[2])
			if roll <= 0.0:
				return t[0]
	return "noob"


func spawn_at(kind: String, pos: Vector3) -> Enemy:
	var e := Enemy.new()
	e.setup(kind, player, self)
	add_child(e)
	e.global_position = pos
	alive.append(e)
	fx.lightning(pos, (Enemy.KINDS[kind].shirt as Color).lightened(0.2))
	spawned.emit()
	if kind == "boss":
		boss = e
		boss_joined.emit()
	return e


func bomb(pos: Vector3) -> void:
	if explode(pos, 7.5, 1.2, 30.0) >= 2:
		achieve.emit("kamikaze")


func note_barrel() -> void:
	var now := Time.get_ticks_msec()
	chain_n = chain_n + 1 if now - chain_ms < 1500 else 1
	chain_ms = now
	if chain_n >= 10:
		achieve.emit("chain10")


func boss_stomp(e: Enemy, pos: Vector3) -> void:
	fx.shockwave(pos, 18.0)
	fx.dust(pos, 10.0)
	fx.debris(pos, 8, Color(0.5, 0.5, 0.55), 12.0)
	boomed.emit()
	var to: Vector3 = player.global_position - pos
	var flat := Vector2(to.x, to.z).length()
	if flat < 30.0:
		player.shake = maxf(player.shake, 0.5 * (1.0 - flat / 30.0))
	if flat < 18.0 and absf(to.y) < 2.0 and player.is_on_floor() and not player.dead:
		var away := Vector3(to.x, 0.0, to.z).normalized()
		player.hurt(e.info.dmg, away * 16.0 + Vector3.UP * 12.0)
	for o in alive.duplicate():
		if o == e or o.dead:
			continue
		var d: Vector3 = o.global_position - pos
		if Vector2(d.x, d.z).length() < 14.0:
			o.fling(Vector3(d.x, 0.0, d.z).normalized() * 12.0 + Vector3.UP * 14.0)


func boss_throw(e: Enemy) -> void:
	if props == null:
		return
	var from: Vector3 = e.global_position + Vector3.UP * 7.0
	var aim: Vector3 = player.global_position + Vector3.UP + player.velocity * 0.4
	props.throw(from, aim)


func _crumbs(delta: float) -> void:
	crumb_t -= delta
	if crumb_t > 0.0 or player.dead:
		return
	crumb_t = 0.2
	if not (player.is_on_floor() or player.wallrunning):
		return
	var p: Vector3 = player.global_position
	if crumbs.is_empty() or crumbs[-1].distance_to(p) > 3.0:
		crumbs.append(p)
		if crumbs.size() > 240:
			crumbs.pop_front()
			crumb_base += 1


func crumb(i: int) -> Vector3:
	if crumbs.is_empty():
		return player.global_position
	return crumbs[clampi(i - crumb_base, 0, crumbs.size() - 1)]


func crumb_last() -> int:
	return crumb_base + crumbs.size() - 1


func clear_crumbs() -> void:
	crumb_base += crumbs.size()
	crumbs.clear()


func los(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func rank() -> int:
	var n := 0
	for i in RANKS.size():
		if combo >= RANKS[i]:
			n = i
	return n


func bump(x: float) -> void:
	combo = minf(combo + x, 8.0)
	combo_t = maxf(combo_t, 2.5)


func can_talk() -> bool:
	var n := 0
	for e in alive:
		if e.bubble_t > 0.0:
			n += 1
	return n < 4


func add_flyer(e: Enemy) -> void:
	if not flyers.has(e):
		flyers.append(e)


func _bowl() -> void:
	var keep: Array[Enemy] = []
	for f in flyers:
		if is_instance_valid(f) and f.flying:
			keep.append(f)
	flyers = keep
	for f in flyers:
		var v := f.velocity
		if v.length() < 11.0:
			continue
		var fs := float(f.info.scale)
		for e in alive:
			if e == f or e.flying or e.dead:
				continue
			var d := e.global_position.distance_to(f.global_position)
			if d < 1.2 * (fs + float(e.info.scale)):
				e.hit(1.0, v * 0.8 + Vector3.UP * 7.0, false, "bowled")
				f.velocity = v * 0.75
				f.bowl_n += 1
				if f.bowl_n >= 3:
					achieve.emit("strike3")
				style.emit("strike!", 150)
				bump(0.3)
				float_text.emit(e.global_position + Vector3.UP * 2.0, "STRIKE!", Color(1.0, 0.6, 1.0), 32)


func _crush() -> void:
	if props == null:
		return
	for p: Prop in props.bodies:
		if p.sleeping or p.gone:
			continue
		var v := p.linear_velocity
		if v.length() < 11.0:
			continue
		if p.thrown and not p.parried and not player.dead:
			if (player.global_position + Vector3.UP).distance_to(p.global_position) < p.size + 0.9:
				player.hurt(20.0, v.normalized() * 10.0 + Vector3.UP * 5.0)
				p.thrown = false
		for e in alive:
			if e.flying or e.dead:
				continue
			if p.thrown and e.kind == "boss" and not p.parried:
				continue
			var d := (e.global_position + Vector3.UP * 0.9 * float(e.info.scale)).distance_to(p.global_position)
			if d < p.size + 0.6 * float(e.info.scale):
				var killed: bool = e.hit(25.0 if p.parried else 2.0, v * 0.9 + Vector3.UP * 6.0, false, "crushed")
				if p.parried and e.kind == "boss":
					achieve.emit("crate")
				if killed and p.mass >= 20.0 and p.kind == "ball":
					achieve.emit("gutter")
				p.linear_velocity = v * 0.7
				p.parried = false


func _taunt() -> void:
	for e in alive:
		if e.bubble_t <= 0.0 and not e.flying and e.global_position.distance_to(player.global_position) < 45.0:
			if rng.randf() < 0.5 and can_talk():
				e.say(Talk.pick("fast"), 1.8)
				return


func splat(e: Enemy, n: Vector3) -> void:
	fx.burst(e.global_position + Vector3.UP * float(e.info.scale) + n * 0.3, Color(0.85, 0.08, 0.08), 40, 14.0, 0.16, 0.9)
	if not e.dead:
		e.dead = true
		e.collision_layer = 0
		on_kill(e, e.velocity, false, "splat")
	elif e.kicked:
		style.emit("splat!", 100)
	e.pop(-e.velocity * 0.3 + n * 8.0)


func home_run(e: Enemy, dist: float) -> void:
	if dist >= 100.0:
		achieve.emit("homerun")
	if dist > 35.0:
		var pts := int(dist * 6.0)
		score += pts
		style.emit("home run! %dm" % roundi(dist), pts)
		bump(0.5)
		float_text.emit(e.global_position + Vector3.UP * 2.0, "HOME RUN", Color(0.5, 0.9, 1.0), 34)


func explode(pos: Vector3, radius: float, power: float, pdmg := 0.0) -> int:
	radius *= boom_mul
	sticker.emit(pos + Vector3.UP * 2.0, ["KA-BOOM!", "KABLAM!", "BOOM!"].pick_random(), Color(1.0, 0.6, 0.22))
	var kills := 0
	fx.explosion(pos, radius)
	boomed.emit()
	if props:
		props.blast(pos, radius * 1.4, power)
	for e in alive.duplicate():
		var to: Vector3 = e.global_position + Vector3.UP - pos
		var d := to.length()
		if d < radius:
			var f := 1.0 - d / radius
			var dir := to / maxf(d, 0.01)
			if e.hit(8.0 * f + 1.0, (dir * 26.0 + Vector3.UP * 16.0) * (0.5 + f), false, "boom"):
				kills += 1
	var tp: Vector3 = player.global_position + Vector3.UP - pos
	var pd := tp.length()
	if pd < radius * 1.3 and not player.dead:
		var f := 1.0 - pd / (radius * 1.3)
		player.impulse += (tp / maxf(pd, 0.01) * 20.0 + Vector3.UP * 14.0) * f
		player.shake = maxf(player.shake, 0.45 * f + 0.1)
		if pdmg > 0.0:
			player.hurt(pdmg * f, Vector3.ZERO)
	elif pd < 60.0:
		player.shake = maxf(player.shake, 0.2 * (1.0 - pd / 60.0))
	return kills


func _spawn(force := "") -> void:
	var space := get_world_3d().direct_space_state
	for attempt in 8:
		var a := rng.randf() * TAU
		var d := rng.randf_range(38.0, 70.0)
		var p := player.global_position + Vector3(sin(a), 0.0, cos(a)) * d
		if absf(p.x) > 1000.0 or absf(p.z) > 1000.0:
			continue
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 320.0, p.z), Vector3(p.x, -80.0, p.z), 1)
		var r := space.intersect_ray(q)
		if r.is_empty() or (r.normal as Vector3).y < 0.7:
			continue
		var kind := force if force != "" else _pick()
		var pos := (r.position as Vector3) + Vector3.UP * 0.1
		if kind == "flyer":
			pos += Vector3.UP * 8.0
		var e := spawn_at(kind, pos)
		e.rotation.y = atan2(-(player.global_position.x - p.x), -(player.global_position.z - p.z))
		return


func _separate() -> void:
	for e in alive:
		e.sep = Vector3.ZERO
	for i in alive.size():
		var a := alive[i]
		for j in range(i + 1, alive.size()):
			var b := alive[j]
			var d := a.global_position - b.global_position
			d.y = 0.0
			var l := d.length()
			var want := 1.1 * (float(a.info.scale) + float(b.info.scale)) * 0.5
			if l < want and l > 0.001:
				var push := d / l * (want - l) * 8.0
				a.sep += push
				b.sep -= push


func _ram() -> void:
	var spd: float = player.horizontal_speed()
	var dashing: bool = player.dash_t > 0.0
	if spd < 20.0 and not dashing:
		return
	var center := player.global_position + Vector3.UP * 0.9
	for e in alive:
		if e.ram_cd > 0.0 or e.flying:
			continue
		var to: Vector3 = e.global_position + Vector3.UP * 0.9 * float(e.info.scale) - center
		if to.length() < 1.4 + 0.5 * float(e.info.scale):
			e.ram_cd = 0.3
			var dir := Vector3(player.velocity.x, 0.0, player.velocity.z).normalized()
			e.hit(maxf(3.0, spd / 7.0), dir * spd * 1.1 + Vector3.UP * 11.0, false, "ram")
			player.shake = maxf(player.shake, 0.15)


func on_kill(e: Enemy, push: Vector3, headshot: bool, how: String) -> void:
	streak_n = streak_n + 1 if streak_t > 0.0 else 1
	streak_t = 1.6
	combo = minf(combo + (0.6 if how == "parry" else 0.3), 8.0)
	combo_t = 3.5
	var spd: float = player.horizontal_speed()
	var text: String = {"ram": "rammed", "kick": "punted", "punch": "decked", "bowled": "bowled",
		"crushed": "crushed", "boom": "blew up", "splat": "splatted", "parry": "parried", "lava": "melted", "ricochet": "ricocheted", "fuse": "self-destructed", "grav": "yeeted"}.get(how, how)
	if how == "shot" or how == "shotgun":
		text = "killed"
		if headshot:
			text = "headshot"
		elif not player.is_on_floor() and player.global_position.y > 3.0:
			text = "airshot"
	text += " " + e.nick
	if e.kind == "boss":
		achieve.emit("boss")
		boss = null
		slowmo_req.emit()
	if how == "ricochet" and e.kind == "sniper":
		achieve.emit("sniped")
	if (how == "kick" or how == "parry") and Time.get_ticks_msec() - e.yank_ms < 2500:
		achieve.emit("yoink")
	var pts := int(float(e.info.score) * (1.0 + spd / 25.0) * combo * (1.5 if headshot else 1.0))
	score += pts
	killed.emit(text, pts)
	var col := Color(1.0, 0.85, 0.3) if not headshot else Color(1.0, 0.4, 0.3)
	float_text.emit(e.global_position + Vector3.UP * (1.5 * float(e.info.scale) + 0.5), "+" + str(pts), col, 30 if pts < 1000 else 40)
	if streak_n >= 2:
		streak.emit(streak_n)
	if how != "boom" and how != "fuse":
		var word: String = {"kick": "BONK!", "ram": "WHAM!", "splat": "SPLAT!", "slam": "THUD!", "parry": "PARRY!", "bowled": "STRIKE!",
			"crushed": "CRUNCH!", "lava": "SIZZLE!", "ricochet": "PING!", "grav": "YEET!"}.get(how, ["POW!", "BAM!", "ZAP!", "OOF!"].pick_random())
		if headshot:
			word = "HEADSHOT!"
		var wc: Color = [Color(1.0, 0.82, 0.2), Color(1.0, 0.5, 0.78), Color(0.55, 0.82, 1.0), Color(0.42, 0.86, 0.45)].pick_random()
		sticker.emit(e.global_position + Vector3.UP * (2.2 * float(e.info.scale) + 0.6), word, wc)
	player.stamina = minf(player.STAMINA_MAX, player.stamina + 0.34)
	if coins:
		var n := 1 + (1 if e.kind == "big" else 0) + (1 if how == "parry" or how == "ricochet" else 0) + (12 if e.kind == "boss" else 0)
		coins.drop(e.global_position + Vector3.UP * float(e.info.scale), n)


func orb(from: Vector3, target: CharacterBody3D, owner: Node = null) -> void:
	var aim := target.global_position + Vector3.UP * 1.0
	var t := from.distance_to(aim) / ORB_SPEED
	aim += target.velocity * t * 0.6
	var mi: MeshInstance3D = fx.brick_mesh()
	mi.global_position = from
	orbs.append({"mesh": mi, "vel": (aim - from).normalized() * ORB_SPEED, "life": 5.0, "owner": owner})


func _orbs(delta: float) -> void:
	if orbs.is_empty():
		return
	var space := get_world_3d().direct_space_state
	var center := player.global_position + Vector3.UP * 0.9
	var keep := []
	for o: Dictionary in orbs:
		var mi: MeshInstance3D = o.mesh
		var a := mi.global_position
		var b: Vector3 = a + (o.vel as Vector3) * delta
		o.life -= delta
		var gone: bool = o.life <= 0.0
		if o.get("parried", false):
			var boom := gone
			for e in alive:
				if not e.dead and _seg_dist(a, b, e.global_position + Vector3.UP * float(e.info.scale)) < 1.3 * float(e.info.scale):
					boom = true
					b = e.global_position + Vector3.UP
					break
			if not boom:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1 | 16))
				if not hit.is_empty():
					boom = true
					b = hit.position
			if boom:
				mi.queue_free()
				var ow: Object = o.get("owner")
				var ow_alive: bool = ow != null and is_instance_valid(ow) and not ow.dead
				explode(b, 7.0, 1.2)
				if ow_alive and (not is_instance_valid(ow) or ow.dead):
					achieve.emit("return")
			else:
				mi.global_position = b
				mi.rotate_x(delta * 30.0)
				keep.append(o)
			continue
		if not gone and not player.dead and _seg_dist(a, b, center) < 0.85:
			player.hurt(ORB_DMG, (o.vel as Vector3).normalized() * 6.0)
			fx.burst(b, Color(0.85, 0.2, 0.15), 12, 7.0, 0.14, 0.4)
			gone = true
		if not gone:
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
			if not r.is_empty():
				fx.burst(r.position, Color(0.85, 0.2, 0.15), 8, 5.0, 0.12, 0.35)
				gone = true
		if gone:
			mi.queue_free()
		else:
			mi.global_position = b
			mi.rotate_x(delta * 14.0)
			mi.rotate_y(delta * 9.0)
			keep.append(o)
	orbs = keep


func _seg_dist(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return (a + ab * t).distance_to(p)


func reset() -> void:
	for e in alive:
		if is_instance_valid(e):
			e.queue_free()
	alive.clear()
	for o: Dictionary in orbs:
		(o.mesh as MeshInstance3D).queue_free()
	orbs.clear()
	flyers.clear()
	clear_crumbs()
	boss = null
	hurt_wave = false
	wave = 0
	fighting = false
	to_spawn = 0
	break_t = 3.0
	score = 0
	combo = 1.0
	streak_n = 0
