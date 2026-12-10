extends Node3D

const Look := preload("res://look.gd")
const GOLD := Color(1.0, 0.8, 0.2)
const GRAVITY := 26.0
const RESPAWN := 45.0
const PICK := 1.7
const MAGNET := 7.0

signal picked(total: int)
signal tossed
signal ricochet(chain: int, pos: Vector3)
signal empty

var player: CharacterBody3D
var fx: Node3D
var horde: Node3D
var props: Node3D
var bank := 0
var dmg_mul := 1.0
var coins: Array[Dictionary] = []
var mesh: CylinderMesh
var spin := 0.0


func _ready() -> void:
	mesh = CylinderMesh.new()
	mesh.top_radius = 0.45
	mesh.bottom_radius = 0.45
	mesh.height = 0.1
	mesh.radial_segments = 10
	mesh.rings = 1


func build(spots: Array[Vector3]) -> void:
	for p in spots:
		_add(p, "map", Vector3.ZERO)


func _add(p: Vector3, kind: String, vel: Vector3) -> Dictionary:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Look.flat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 2
	add_child(mi)
	Look.paint(mi, GOLD, 1.3)
	mi.global_position = p
	var c := {"mi": mi, "home": p, "pos": p, "kind": kind, "vel": vel, "alive": true, "t": 0.0, "air": kind != "map"}
	coins.append(c)
	return c


func drop(p: Vector3, n: int) -> void:
	for i in n:
		_add(p, "drop", Vector3(randf_range(-5, 5), randf_range(9, 14), randf_range(-5, 5)))


func toss() -> void:
	if bank <= 0:
		empty.emit()
		return
	bank -= 1
	var cam: Camera3D = player.cam
	var fwd := -cam.global_basis.z
	var p := cam.global_position + fwd * 0.9 + Vector3.DOWN * 0.2
	_add(p, "toss", fwd * 9.0 + Vector3.UP * 11.0 + player.velocity * 0.85)
	tossed.emit()


func _process(delta: float) -> void:
	spin += delta * 5.0
	var center: Vector3 = player.global_position + Vector3.UP
	var space := get_world_3d().direct_space_state
	var keep: Array[Dictionary] = []
	for c in coins:
		var mi: MeshInstance3D = c.mi
		if not c.alive:
			c.t -= delta
			if c.t <= 0.0:
				c.alive = true
				c.pos = c.home
				mi.visible = true
				mi.scale = Vector3.ONE
			keep.append(c)
			continue
		var p: Vector3 = c.pos
		if c.kind == "map" and p.distance_squared_to(center) > 6400.0:
			keep.append(c)
			continue
		if c.kind != "map":
			c.t += delta
			var v: Vector3 = c.vel
			if c.air:
				v.y -= GRAVITY * delta
				var q := PhysicsRayQueryParameters3D.create(p, p + v * delta + Vector3.DOWN * 0.3, 1 | 16)
				var hit := space.intersect_ray(q)
				if not hit.is_empty() and v.y < 0.0:
					p = (hit.position as Vector3) + Vector3.UP * 0.9
					v = Vector3.ZERO
					c.air = false
					c.kind = "drop"
				else:
					p += v * delta
				c.vel = v
				if p.y < -40.0:
					mi.queue_free()
					continue
			elif c.kind == "drop":
				var to := center - p
				if to.length() < MAGNET and not player.dead:
					p += to.normalized() * minf(to.length(), (12.0 + 30.0 / maxf(to.length(), 0.5)) * delta)
			if c.kind == "toss" or c.kind == "drop":
				if c.kind == "drop" and not c.air and c.t > 30.0:
					mi.queue_free()
					continue
			c.pos = p
		mi.global_position = p
		mi.rotation = Vector3(PI * 0.5, spin * (3.0 if c.air else 1.0) + float(c.home.x) * 0.1, 0.0)
		var can_pick: bool = not c.air
		if can_pick and not player.dead and p.distance_to(center) < PICK:
			bank += 1
			picked.emit(bank)
			fx.burst(p, GOLD, 8, 6.0, 0.08, 0.3)
			if c.kind == "map":
				c.alive = false
				c.t = RESPAWN
				mi.visible = false
				keep.append(c)
			else:
				mi.queue_free()
			continue
		keep.append(c)
	coins = keep


func find(origin: Vector3, dir: Vector3, max_d: float) -> Dictionary:
	var best := {}
	var best_t := max_d
	for c in coins:
		if not c.alive or not c.air or c.kind != "toss":
			continue
		var p: Vector3 = c.pos
		var t := (p - origin).dot(dir)
		if t <= 0.0 or t >= best_t:
			continue
		if (origin + dir * t).distance_to(p) < 1.1 + t * 0.006:
			best = c
			best_t = t
	return best


func shoot(c: Dictionary, split: int, chain := 0) -> void:
	var p: Vector3 = c.pos
	_kill(c)
	fx.flash(p, true)
	fx.burst(p, GOLD, 18, 12.0, 0.1, 0.35)
	ricochet.emit(chain, p)
	var next := {}
	var nd := 60.0
	for o in coins:
		if o.alive and o.air and o.kind == "toss" and o != c:
			var d := p.distance_to(o.pos)
			if d < nd and _clear(p, o.pos):
				nd = d
				next = o
	if not next.is_empty():
		fx.tracer(p, next.pos, true)
		fx.tracer(p, next.pos, true)
		shoot(next, split, chain + 1)
		return
	var targets := _targets(p, split)
	if targets.is_empty():
		var end := p + Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1)).normalized() * 60.0
		fx.tracer(p, end, true)
		return
	var dmg := 5.0 * pow(2.0, chain) * dmg_mul
	for t: Object in targets:
		var to: Vector3
		if t.has_method("hit"):
			to = t.global_position + Vector3.UP * (float(t.top) - 0.3)
			var dir := (to - p).normalized()
			t.hit(dmg, dir * (26.0 + chain * 8.0) + Vector3.UP * 8.0, true, "ricochet")
			fx.burst(to, Color(0.9, 0.12, 0.1), 20, 12.0, 0.12, 0.5)
		else:
			to = t.global_position
			t.poke(Vector3.ZERO, to, 1.0)
		fx.tracer(p, to, true)
		fx.tracer(p + Vector3(0.05, 0.05, 0.0), to, true)


func punch(c: Dictionary, fwd: Vector3) -> void:
	var p: Vector3 = c.pos
	var n: int = int(c.get("punches", 0)) + 1
	c.punches = n
	c.air = true
	c.t = 0.0
	fx.flash(p, true, GOLD)
	fx.burst(p, GOLD, 20, 14.0, 0.11, 0.35)
	ricochet.emit(n - 1, p)
	var targets := _targets(p, 1)
	if targets.is_empty():
		c.vel = fwd * 18.0 + Vector3.UP * 9.0 + player.velocity * 0.4
		return
	var t: Object = targets[0]
	var to: Vector3
	if t.has_method("hit"):
		to = t.global_position + Vector3.UP * (float(t.top) - 0.3)
		var dir := (to - p).normalized()
		t.hit(2.5 + float(n) * 1.5, dir * (24.0 + float(n) * 5.0) + Vector3.UP * 9.0, true, "ricochet")
		fx.burst(to, Color(0.9, 0.12, 0.1), 18, 12.0, 0.12, 0.45)
	else:
		to = t.global_position
		t.poke(Vector3.ZERO, to, 1.0)
	fx.tracer(p, to, true, GOLD, 0.085)
	fx.tracer(p + Vector3(0.04, 0.04, 0.0), to, true, GOLD, 0.06)
	var cam: Camera3D = player.cam
	var back: Vector3 = cam.global_position + (-cam.global_basis.z) * 3.0 - to
	back.y = 0.0
	var bdir: Vector3 = back.normalized() if back.length() > 0.2 else Vector3.ZERO
	c.pos = p + Vector3.UP * 0.25
	c.vel = bdir * 3.5 + Vector3.UP * 11.5 + player.velocity * 0.6


func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _targets(p: Vector3, n: int) -> Array:
	var list := []
	for e in horde.alive:
		if e.dead:
			continue
		var head: Vector3 = e.global_position + Vector3.UP * (float(e.top) - 0.3)
		var d := p.distance_to(head)
		if d < 130.0 and _clear(p, head):
			list.append([d, e])
	if list.is_empty() and props:
		for b in props.barrels:
			if not b.gone and p.distance_to(b.global_position) < 70.0 and _clear(p, b.global_position):
				list.append([p.distance_to(b.global_position), b])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out := []
	for i in mini(n, list.size()):
		out.append(list[i][1])
	return out


func _kill(c: Dictionary) -> void:
	c.alive = false
	(c.mi as MeshInstance3D).queue_free()
	coins.erase(c)


func reset() -> void:
	for c in coins:
		if c.kind == "map":
			c.alive = true
			c.pos = c.home
			c.t = 0.0
			(c.mi as MeshInstance3D).visible = true
	var keep: Array[Dictionary] = []
	for c in coins:
		if c.kind == "map":
			keep.append(c)
		else:
			(c.mi as MeshInstance3D).queue_free()
	coins = keep
