extends Node3D

const Enemy := preload("res://enemy.gd")

signal wave_started(n: int)
signal wave_cleared(n: int)
signal killed(text: String, points: int)
signal streak(n: int)

const MAX_ALIVE := 20
const BREAK := 4.0
const ORB_SPEED := 22.0
const ORB_DMG := 10.0

var player: CharacterBody3D
var fx: Node3D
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
		combo = 1.0
	streak_t -= delta
	if not enabled or player.dead:
		return
	for e in alive:
		if e.global_position.y < -50.0:
			e.dead = true
			e.queue_free()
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
	if wave >= 4 and r < 0.12:
		return "brute"
	if wave >= 3 and r < 0.3:
		return "shooter"
	if wave >= 2 and r < 0.55:
		return "runner"
	return "noob"


func _spawn() -> void:
	var space := get_world_3d().direct_space_state
	for attempt in 8:
		var a := rng.randf() * TAU
		var d := rng.randf_range(38.0, 70.0)
		var p := player.global_position + Vector3(sin(a), 0.0, cos(a)) * d
		if absf(p.x) > 1000.0 or absf(p.z) > 1000.0:
			continue
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 120.0, p.z), Vector3(p.x, -5.0, p.z), 1)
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
		fx.pillar(e.global_position, (Enemy.KINDS[kind].shirt as Color).lightened(0.3))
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
	if spd < 22.0 and not dashing and not player.slamming:
		return
	var center := player.global_position + Vector3.UP * 0.9
	for e in alive:
		if e.ram_cd > 0.0:
			continue
		var to: Vector3 = e.global_position + Vector3.UP * 0.9 * float(e.info.scale) - center
		if to.length() < 1.4 + 0.5 * float(e.info.scale):
			e.ram_cd = 0.3
			var dir := Vector3(player.velocity.x, 0.0, player.velocity.z).normalized()
			e.hit(maxf(3.0, spd / 7.0), dir * spd * 0.8 + Vector3.UP * 9.0, false, "ram")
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
	combo = minf(combo + 0.25, 8.0)
	combo_t = 3.5
	var spd: float = player.horizontal_speed()
	var text := how
	if how == "shot" or how == "shotgun":
		text = "kill"
		if headshot:
			text = "headshot"
		elif not player.is_on_floor() and player.global_position.y > 3.0:
			text = "airshot"
	elif how == "ram":
		text = "rammed"
	elif how == "slam":
		text = "slammed"
	var pts := int(float(e.info.score) * (1.0 + spd / 25.0) * combo * (1.5 if headshot else 1.0))
	score += pts
	killed.emit(text, pts)
	if streak_n >= 2:
		streak.emit(streak_n)
	var gib_push := push.normalized() * clampf(push.length() * 1.5, 6.0, 30.0) + Vector3.UP * 4.0
	fx.gib(e.avatar.pieces(), gib_push)
	fx.burst(e.global_position + Vector3.UP * 1.0 * float(e.info.scale), Color(0.85, 0.08, 0.08), 26, 11.0, 0.14, 0.7)
	player.stamina = minf(player.STAMINA_MAX, player.stamina + 0.34)


func orb(from: Vector3, target: CharacterBody3D) -> void:
	var aim := target.global_position + Vector3.UP * 1.0
	var t := from.distance_to(aim) / ORB_SPEED
	aim += target.velocity * t * 0.6
	var mi: MeshInstance3D = fx.orb_mesh()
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
		if not gone and not player.dead and _seg_dist(a, b, center) < 0.85:
			player.hurt(ORB_DMG, (o.vel as Vector3).normalized() * 6.0)
			fx.burst(b, Color(0.4, 1.0, 0.3), 12, 7.0, 0.1, 0.4)
			gone = true
		if not gone:
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))
			if not r.is_empty():
				fx.burst(r.position, Color(0.4, 1.0, 0.3), 8, 5.0, 0.08, 0.35)
				gone = true
		if gone:
			mi.queue_free()
		else:
			mi.global_position = b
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
	wave = 0
	fighting = false
	to_spawn = 0
	break_t = 3.0
	score = 0
	combo = 1.0
	streak_n = 0
