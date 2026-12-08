extends Node3D

const Look := preload("res://look.gd")

signal shot(alt: bool)
signal hit(kill: bool, headshot: bool)
signal kicked(connected: bool)
signal hook_fired
signal parried(what: String)

const RATE := 0.105
const RANGE := 400.0
const SPREAD := 0.009
const ALT_CD := 0.85
const PELLETS := 11
const ALT_SPREAD := 0.065
const ALT_PUSH := 17.0
const VM_POS := Vector3(0.24, -0.21, -0.42)
const KICK_CD := 0.42
const KICK_POWER := 30.0
const HOOK_RANGE := 90.0
const HOOK_CD := 0.2

var player: CharacterBody3D
var fx: Node3D
var horde: Node3D
var leg: Node3D
var rope: MeshInstance3D
var rope_end := Vector3.ZERO
var rope_t := 0.0
var kick_cd := 0.0
var kick_t := 9.0
var hook_cd := 0.0
var can_hook := false
var coins: Node3D
var vm: Node3D
var vm_muzzle: Node3D
var tp_muzzle: Node3D
var cd := 0.0
var alt_cd := 0.0
var recoil := 0.0
var aim_t := 9.0
var sway := Vector3.ZERO


static func model(layer: int) -> Node3D:
	var root := Node3D.new()
	var dark := Color(0.16, 0.16, 0.19)
	var grey := Color(0.45, 0.46, 0.5)
	var hot := Color(1.0, 0.45, 0.15)
	_box(root, Vector3(0, 0, 0), Vector3(0.09, 0.13, 0.38), dark, layer)
	_box(root, Vector3(0, 0.025, -0.31), Vector3(0.055, 0.055, 0.26), grey, layer)
	_box(root, Vector3(0, 0.025, -0.45), Vector3(0.075, 0.075, 0.04), dark, layer)
	_box(root, Vector3(0, -0.12, 0.1), Vector3(0.07, 0.17, 0.08), dark, layer, Vector3(0.3, 0, 0))
	_box(root, Vector3(0, -0.09, -0.1), Vector3(0.06, 0.12, 0.1), hot, layer)
	_box(root, Vector3(0, 0.072, 0.0), Vector3(0.095, 0.02, 0.26), hot, layer, Vector3.ZERO, 0.6)
	var mz := Node3D.new()
	mz.name = "muzzle"
	mz.position = Vector3(0, 0.025, -0.48)
	root.add_child(mz)
	return root


static func _box(parent: Node3D, pos: Vector3, size: Vector3, c: Color, layer: int, rot := Vector3.ZERO, glow := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.material_override = Look.flat()
	mi.position = pos
	mi.rotation = rot
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	Look.paint(mi, c, glow)
	mi.set_instance_shader_parameter("hero", 1.0)


func _ready() -> void:
	vm = model(4)
	vm.position = VM_POS
	player.cam.add_child(vm)
	vm_muzzle = vm.get_node("muzzle")
	var tp := model(4)
	player.avatar.attach_gun(tp)
	tp_muzzle = tp.get_node("muzzle")
	leg = Node3D.new()
	player.cam.add_child(leg)
	_box(leg, Vector3(0, 0, -0.35), Vector3(0.17, 0.17, 0.7), Color(0.05, 0.05, 0.06), 4)
	_box(leg, Vector3(0, -0.02, -0.74), Vector3(0.2, 0.22, 0.18), Color(0.9, 0.9, 0.92), 4)
	leg.visible = false
	rope = fx.rope()


func muzzle() -> Vector3:
	return (tp_muzzle if player.third_person() else vm_muzzle).global_position


func _process(delta: float) -> void:
	cd -= delta
	alt_cd -= delta
	kick_cd -= delta
	hook_cd -= delta
	rope_t -= delta
	kick_t += delta
	aim_t += delta
	var can: bool = player.input_enabled and not player.dead and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if can and Input.is_action_pressed("shoot") and cd <= 0.0:
		fire(false)
	if can and Input.is_action_just_pressed("alt") and alt_cd <= 0.0:
		fire(true)
	if can and Input.is_action_just_pressed("kick") and kick_cd <= 0.0:
		kick()
	if can and Input.is_action_just_pressed("coin"):
		coins.toss()
		aim_t = 0.0
	if can and Input.is_action_just_pressed("hook") and hook_cd <= 0.0:
		_hook_fire()
	if player.hook_on and (not can or not Input.is_action_pressed("hook")):
		player.unhook()
	_rope()
	_leg()
	recoil = lerpf(recoil, 0.0, 1.0 - exp(-12.0 * delta))
	var spd: float = player.horizontal_speed()
	var target := Vector3(0.0, -minf(spd, 40.0) * 0.0015, 0.0)
	if player.is_on_floor() and not player.sliding and spd > 1.0:
		target += Vector3(sin(player.bob_t) * 0.012, absf(cos(player.bob_t)) * 0.012, 0.0)
	if player.sliding:
		target += Vector3(-0.04, 0.03, 0.0)
	sway = sway.lerp(target, 1.0 - exp(-10.0 * delta))
	vm.position = VM_POS + sway + Vector3(0.0, recoil * 0.015, recoil * 0.07)
	vm.rotation = Vector3(recoil * 0.22, 0.0, 0.0)
	vm.visible = not player.third_person()
	player.avatar.aim = move_toward(player.avatar.aim, 1.0 if aim_t < 1.2 else 0.0, delta * 6.0)


func _origin() -> Vector3:
	var cam: Camera3D = player.cam
	var origin := cam.global_position
	if player.third_person():
		origin += -cam.global_basis.z * (player.cam_dist + 0.4)
	return origin


func _rope() -> void:
	var from := muzzle()
	if player.hook_on:
		fx.stretch(rope, from, player.hook_point)
	elif rope_t > 0.0:
		fx.stretch(rope, from, rope_end)
	else:
		rope.visible = false
	can_hook = false
	if not player.hook_on:
		var o := _origin()
		var q := PhysicsRayQueryParameters3D.create(o, o - player.cam.global_basis.z * HOOK_RANGE, 1 | 2 | 16, [player.get_rid()])
		can_hook = not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _leg() -> void:
	var k := clampf(kick_t / 0.3, 0.0, 1.0)
	leg.visible = k < 1.0 and not player.third_person()
	if leg.visible:
		var p := sin(k * PI)
		leg.position = Vector3(0.08, lerpf(-1.0, -0.42, p), lerpf(0.1, -0.25, p))
		leg.rotation = Vector3(lerpf(-0.6, 0.15, p), 0.0, 0.0)


func kick() -> void:
	kick_cd = KICK_CD
	kick_t = 0.0
	player.avatar.kick = 1.0
	var fwd: Vector3 = -player.cam.global_basis.z
	var center: Vector3 = player.global_position + Vector3.UP * 1.0
	var any := false
	var aim := _parry_aim(fwd)
	for o: Dictionary in horde.orbs:
		if o.get("parried", false):
			continue
		var mi: MeshInstance3D = o.mesh
		var to: Vector3 = mi.global_position - center
		if to.length() < 4.5 and (to.length() < 2.2 or to.normalized().dot(fwd) > 0.2):
			o.vel = aim * 80.0
			o.parried = true
			o.life = 4.0
			Look.paint(mi, Color(0.4, 0.95, 1.0), 4.0)
			mi.scale = Vector3.ONE * 1.6
			mi.set_instance_shader_parameter("hero", 1.0)
			fx.burst(mi.global_position, Color(0.5, 1.0, 1.0), 24, 16.0, 0.12, 0.35)
			any = true
			parried.emit("brick")
	for e in horde.alive.duplicate():
		if e.dead:
			continue
		var sc := float(e.info.scale)
		var to: Vector3 = e.global_position + Vector3.UP * 0.9 * sc - center
		var d := to.length()
		if d < 3.4 + 0.5 * sc and (d < 1.6 or to.normalized().dot(fwd) > 0.35):
			var v: Vector3 = fwd * KICK_POWER + Vector3.UP * 9.0 + player.velocity * 0.7
			if e.wind > 0.0:
				e.set_hero(0.8)
				e.hit(3.0, aim * 52.0 + Vector3.UP * 10.0, false, "parry")
				fx.burst(e.global_position + Vector3.UP * sc, Color(0.5, 1.0, 1.0), 30, 18.0, 0.14, 0.4)
				parried.emit("punch")
			else:
				e.hit(1.0, v, false, "kick")
			fx.burst(e.global_position + Vector3.UP * sc, Color(1.0, 1.0, 0.85), 14, 10.0, 0.12, 0.3)
			any = true
	var sphere := SphereShape3D.new()
	sphere.radius = 2.2
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.transform = Transform3D(Basis.IDENTITY, center + fwd * 1.6)
	q.collision_mask = 16
	for r: Dictionary in player.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var p: Object = r.collider
		if p.has_method("poke"):
			p.poke(fwd * 16.0 + Vector3.UP * 5.0 + player.velocity * 0.5, p.global_position, 0.0)
			any = true
	if any:
		player.shake = maxf(player.shake, 0.2)
	kicked.emit(any)


func _parry_aim(fwd: Vector3) -> Vector3:
	var best := fwd
	var best_dot := 0.94
	var eye: Vector3 = player.cam.global_position
	for e in horde.alive:
		if e.dead or e.flying:
			continue
		var to: Vector3 = e.global_position + Vector3.UP * float(e.info.scale) - eye
		if to.length() > 90.0:
			continue
		var dt := to.normalized().dot(fwd)
		if dt > best_dot:
			best_dot = dt
			best = to.normalized()
	return best


func _hook_fire() -> void:
	hook_cd = HOOK_CD
	var fwd: Vector3 = -player.cam.global_basis.z
	var o := _origin()
	var q := PhysicsRayQueryParameters3D.create(o, o + fwd * HOOK_RANGE, 1 | 2 | 16, [player.get_rid()])
	var r := player.get_world_3d().direct_space_state.intersect_ray(q)
	hook_fired.emit()
	aim_t = 0.0
	if r.is_empty():
		rope_end = o + fwd * 25.0
		rope_t = 0.12
		return
	var col: Object = r.collider
	var at: Vector3 = r.position
	if col.has_method("yank"):
		col.yank(player.global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * 3.0 + Vector3.UP * 1.2)
		rope_end = at
		rope_t = 0.18
		player.trick.emit("yoink", 0.0)
	elif col is RigidBody3D:
		var rb := col as RigidBody3D
		var back := (player.global_position + Vector3.UP - at).normalized()
		rb.apply_central_impulse((back * 20.0 + Vector3.UP * 7.0) * rb.mass)
		rope_end = at
		rope_t = 0.18
	else:
		player.hook(at)


func fire(alt: bool) -> void:
	var cam: Camera3D = player.cam
	var fwd := -cam.global_basis.z
	var origin := _origin()
	var space := player.get_world_3d().direct_space_state
	var coin: Dictionary = coins.find(origin, fwd, 150.0)
	if not coin.is_empty() and coins._clear(origin, coin.pos):
		fx.tracer(muzzle(), coin.pos, true)
		coins.shoot(coin, 3 if alt else 1)
		fx.flash(muzzle(), alt)
		aim_t = 0.0
		recoil = 2.6 if alt else 1.0
		if alt:
			alt_cd = ALT_CD
		else:
			cd = RATE
		shot.emit(alt)
		return
	var from := muzzle()
	var n := PELLETS if alt else 1
	var spread := ALT_SPREAD if alt else SPREAD
	var hits := {}
	for i in n:
		var dir := (fwd + cam.global_basis.x * randfn(0.0, spread) + cam.global_basis.y * randfn(0.0, spread)).normalized()
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * RANGE, 1 | 2 | 16, [player.get_rid()])
		var r := space.intersect_ray(q)
		var end := origin + dir * RANGE
		if not r.is_empty():
			end = r.position
			var col: Object = r.collider
			if col.has_method("hit") and not col.dead:
				var head: bool = end.y > col.global_position.y + col.head_y
				if not hits.has(col):
					hits[col] = {"dmg": 0.0, "push": Vector3.ZERO, "head": false}
				var h: Dictionary = hits[col]
				h.dmg += 2.0 if head else 1.0
				h.push += dir * (2.3 if alt else 1.5)
				h.head = h.head or head
				fx.burst(end, Color(0.9, 0.12, 0.1), 6, 6.0, 0.09, 0.4)
			elif col.has_method("poke"):
				col.poke(dir * (2.5 if alt else 1.5), end, 1.0)
				fx.burst(end, Color(1.0, 0.9, 0.6), 3, 5.0, 0.06, 0.25)
			else:
				fx.burst(end, Color(1.0, 0.9, 0.6), 3 if not alt else 2, 5.0, 0.06, 0.25)
		if not alt or i % 3 == 0:
			fx.tracer(from, end, alt)
	for col: Object in hits:
		if not is_instance_valid(col):
			continue
		var h: Dictionary = hits[col]
		var push: Vector3 = h.push
		if alt:
			push += Vector3.UP * 2.5 * minf(h.dmg, 5.0)
		var kill: bool = col.hit(h.dmg, push, h.head, "shotgun" if alt else "shot")
		hit.emit(kill, h.head)
	fx.flash(from, alt)
	aim_t = 0.0
	if alt:
		alt_cd = ALT_CD
		recoil = 2.6
		player.impulse += -fwd * ALT_PUSH
		player.shake = maxf(player.shake, 0.18)
		player.fov_kick = maxf(player.fov_kick, 8.0)
		if fwd.y < -0.6:
			player.trick.emit("shotgun jump", 0.0)
	else:
		cd = RATE
		recoil = 1.0
		player.shake = maxf(player.shake, 0.03)
	shot.emit(alt)
