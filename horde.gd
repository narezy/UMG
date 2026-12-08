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

const MAX_ALIVE := 20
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
	player.slam_landed.connect(_on_slam)


func _physics_process(delta: float) -> void:
	_orbs(delta)
	var keep: Array[Enemy] = []
	for e in alive:
		if is_instance_valid(e) and not e.dead:
			keep.append(e)
	alive = keep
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
	if fighting:
		if to_spawn > 0:
			spawn_t -= delta
			if spawn_t <= 0.0 and alive.size() < MAX_ALIVE:
				_spawn()
				to_spawn -= 1
				spawn_t = rng.randf_range(0.25, 0.6)
		elif alive.is_empty():
			fighting = false
			break_t = BREAK
			wave_cleared.emit(wave)
	else:
		break_t -= delta
		if break_t <= 0.0:
			wave += 1
			fighting = true
			to_spawn = mini(4 + wave * 3, 70)
			spawn_t = 0.0
			wave_started.emit(wave)
	sep_t -= delta
	if sep_t <= 0.0:
		sep_t = 1.0 / 30.0
		_separate()
	_ram()


func left() -> int:
	return alive.size() + to_spawn


func _pick() -> String:
	var r := rng.randf()
	if wave >= 4 and r < 0.1:
		return "big"
	if wave >= 3 and r < 0.28:
		return "thrower"
	if wave >= 2 and r < 0.45:
		return "speedy"
	if wave >= 2 and r < 0.6:
		return "hopper"
	return "noob"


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
		for e in alive:
			if e.flying or e.dead:
				continue
			var d := (e.global_position + Vector3.UP * 0.9).distance_to(p.global_position)
			if d < p.size + 0.6 * float(e.info.scale):
				e.hit(2.0, v * 0.9 + Vector3.UP * 6.0, false, "crushed")
				p.linear_velocity = v * 0.7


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
	if dist > 35.0:
		var pts := int(dist * 6.0)
		score += pts
		style.emit("home run! %dm" % roundi(dist), pts)
		bump(0.5)
		float_text.emit(e.global_position + Vector3.UP * 2.0, "HOME RUN", Color(0.5, 0.9, 1.0), 34)


func explode(pos: Vector3, radius: float, power: float) -> void:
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
			e.hit(8.0 * f + 1.0, (dir * 26.0 + Vector3.UP * 16.0) * (0.5 + f), false, "boom")
	var tp: Vector3 = player.global_position + Vector3.UP - pos
	var pd := tp.length()
	if pd < radius * 1.3 and not player.dead:
		var f := 1.0 - pd / (radius * 1.3)
		player.impulse += (tp / maxf(pd, 0.01) * 20.0 + Vector3.UP * 14.0) * f
		player.shake = maxf(player.shake, 0.45 * f + 0.1)
	elif pd < 60.0:
		player.shake = maxf(player.shake, 0.2 * (1.0 - pd / 60.0))


func _spawn() -> void:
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
		var e := Enemy.new()
		var kind := _pick()
		e.setup(kind, player, self)
		add_child(e)
		e.global_position = (r.position as Vector3) + Vector3.UP * 0.1
		e.rotation.y = atan2(-(player.global_position.x - p.x), -(player.global_position.z - p.z))
		alive.append(e)
		fx.lightning(e.global_position, (Enemy.KINDS[kind].shirt as Color).lightened(0.2))
		spawned.emit()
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
	if spd < 20.0 and not dashing and not player.slamming:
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


func _on_slam(power: float) -> void:
	var radius := 5.0 + power * 0.6
	fx.shockwave(player.global_position, radius)
	for e in alive.duplicate():
		var to: Vector3 = e.global_position - player.global_position
		var flat := Vector2(to.x, to.z).length()
		if flat < radius and absf(to.y) < 4.0:
			var dir := Vector3(to.x, 0.0, to.z).normalized()
			e.hit(2.0 + power * 0.4, dir * 10.0 + Vector3.UP * 12.0, false, "slam")


func on_kill(e: Enemy, push: Vector3, headshot: bool, how: String) -> void:
	streak_n = streak_n + 1 if streak_t > 0.0 else 1
	streak_t = 1.6
	combo = minf(combo + (0.6 if how == "parry" else 0.3), 8.0)
	combo_t = 3.5
	var spd: float = player.horizontal_speed()
	var text: String = {"ram": "rammed", "slam": "slammed", "kick": "punted", "bowled": "bowled",
		"crushed": "crushed", "boom": "blew up", "splat": "splatted", "parry": "parried", "lava": "melted", "ricochet": "ricocheted"}.get(how, how)
	if how == "shot" or how == "shotgun":
		text = "killed"
		if headshot:
			text = "headshot"
		elif not player.is_on_floor() and player.global_position.y > 3.0:
			text = "airshot"
	text += " " + e.nick
	var pts := int(float(e.info.score) * (1.0 + spd / 25.0) * combo * (1.5 if headshot else 1.0))
	score += pts
	killed.emit(text, pts)
	var col := Color(1.0, 0.85, 0.3) if not headshot else Color(1.0, 0.4, 0.3)
	float_text.emit(e.global_position + Vector3.UP * (1.5 * float(e.info.scale) + 0.5), "+" + str(pts), col, 30 if pts < 1000 else 40)
	if streak_n >= 2:
		streak.emit(streak_n)
	player.stamina = minf(player.STAMINA_MAX, player.stamina + 0.34)
	if coins:
		var n := 1 + (1 if e.kind == "big" else 0) + (1 if how == "parry" or how == "ricochet" else 0)
		coins.drop(e.global_position + Vector3.UP * float(e.info.scale), n)


func orb(from: Vector3, target: CharacterBody3D) -> void:
	var aim := target.global_position + Vector3.UP * 1.0
	var t := from.distance_to(aim) / ORB_SPEED
	aim += target.velocity * t * 0.6
	var mi: MeshInstance3D = fx.brick_mesh()
	mi.global_position = from
	orbs.append({"mesh": mi, "vel": (aim - from).normalized() * ORB_SPEED, "life": 5.0})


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
				explode(b, 7.0, 1.2)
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
	wave = 0
	fighting = false
	to_spawn = 0
	break_t = 3.0
	score = 0
	combo = 1.0
	streak_n = 0
