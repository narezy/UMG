extends Node3D

const Look := preload("res://look.gd")

signal shot(alt: bool)
signal hit(kill: bool, headshot: bool)
signal kicked(connected: bool)
signal hook_fired
signal parried(what: String)
signal grav_used(punt: bool)
signal tool_changed(t: String)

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
const GRAV_RANGE := 36.0
const GRAV_PUNT_RANGE := 20.0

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
var grav_vm: Node3D
var tp_gun: Node3D
var tp_grav: Node3D
var vm_muzzle: Node3D
var tp_muzzle: Node3D
var grav_vm_muzzle: Node3D
var grav_tp_muzzle: Node3D
var grav_beam: MeshInstance3D
var tool := "gun"
var held: Object = null
var held_dist := 5.0
var held_prev_grav := 1.0
var touch_mode := false
var aim_node: Node3D
var vm_base := VM_POS
var hook_node: Node3D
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


static func grav_model(layer: int) -> Node3D:
	var root := Node3D.new()
	var body := Color(0.22, 0.23, 0.26)
	var steel := Color(0.52, 0.54, 0.58)
	var amber := Color(1.0, 0.62, 0.15)
	_box(root, Vector3(0, 0, 0.02), Vector3(0.14, 0.15, 0.36), body, layer)
	_box(root, Vector3(0, 0.02, -0.22), Vector3(0.1, 0.1, 0.14), amber, layer, Vector3.ZERO, 2.2)
	_box(root, Vector3(0, -0.12, 0.12), Vector3(0.075, 0.16, 0.09), body, layer, Vector3(0.3, 0, 0))
	_box(root, Vector3(0, 0.1, -0.34), Vector3(0.03, 0.03, 0.24), steel, layer, Vector3(0.22, 0, 0))
	_box(root, Vector3(-0.09, -0.05, -0.34), Vector3(0.03, 0.03, 0.24), steel, layer, Vector3(-0.14, -0.2, 0))
	_box(root, Vector3(0.09, -0.05, -0.34), Vector3(0.03, 0.03, 0.24), steel, layer, Vector3(-0.14, 0.2, 0))
	_box(root, Vector3(0, 0.08, -0.44), Vector3(0.035, 0.035, 0.05), amber, layer, Vector3.ZERO, 1.5)
	_box(root, Vector3(-0.08, -0.05, -0.44), Vector3(0.035, 0.035, 0.05), amber, layer, Vector3.ZERO, 1.5)
	_box(root, Vector3(0.08, -0.05, -0.44), Vector3(0.035, 0.035, 0.05), amber, layer, Vector3.ZERO, 1.5)
	var mz := Node3D.new()
	mz.name = "muzzle"
	mz.position = Vector3(0, 0.02, -0.42)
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
	grav_vm = grav_model(4)
	grav_vm.position = VM_POS
	grav_vm.visible = false
	player.cam.add_child(grav_vm)
	grav_vm_muzzle = grav_vm.get_node("muzzle")
	tp_gun = model(4)
	player.avatar.attach_gun(tp_gun)
	tp_muzzle = tp_gun.get_node("muzzle")
	tp_grav = grav_model(4)
	tp_grav.visible = false
	player.avatar.attach_gun(tp_grav)
	grav_tp_muzzle = tp_grav.get_node("muzzle")
	leg = Node3D.new()
	player.cam.add_child(leg)
	_box(leg, Vector3(0, 0, -0.35), Vector3(0.17, 0.17, 0.7), Color(0.05, 0.05, 0.06), 4)
	_box(leg, Vector3(0, -0.02, -0.74), Vector3(0.2, 0.22, 0.18), Color(0.9, 0.9, 0.92), 4)
	leg.visible = false
	rope = fx.rope()
	grav_beam = fx.beam(Color(1.0, 0.62, 0.15), 0.055)


func set_tool(t: String) -> void:
	if t != "grav":
		t = "gun"
	if tool == t:
		return
	if tool == "grav":
		drop_held()
	tool = t
	tp_gun.visible = tool == "gun"
	tp_grav.visible = tool == "grav"
	tool_changed.emit(tool)


func drop_held() -> void:
	if held == null:
		grav_beam.visible = false
		return
	if is_instance_valid(held):
		if held is RigidBody3D:
			var rb := held as RigidBody3D
			rb.gravity_scale = held_prev_grav
			rb.angular_damp = 0.3 if rb.get("kind") == "ball" else 0.0
		elif held.get("grabbed") != null:
			held.grabbed = false
	held = null
	grav_beam.visible = false


func muzzle() -> Vector3:
	if tool == "grav":
		return (grav_tp_muzzle if player.third_person() else grav_vm_muzzle).global_position
	return (tp_muzzle if player.third_person() else vm_muzzle).global_position


func _physics_process(delta: float) -> void:
	if held == null:
		grav_beam.visible = false
		return
	if not is_instance_valid(held) or player.dead or tool != "grav" or (held is RigidBody3D and held.get("gone")) or (held.get("dead")):
		drop_held()
		return
	var fwd := _fwd()
	var o := _origin()
	var want := o + fwd * held_dist
	var ex := [player.get_rid()]
	if held is CollisionObject3D:
		ex.append((held as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(o, want, 1, ex)
	var r := player.get_world_3d().direct_space_state.intersect_ray(q)
	if not r.is_empty():
		want = (r.position as Vector3) - fwd * 1.1
	if held is RigidBody3D:
		var rb := held as RigidBody3D
		var diff := want - rb.global_position
		rb.linear_velocity = diff * 14.0
		rb.angular_velocity *= maxf(1.0 - delta * 6.0, 0.0)
		fx.stretch(grav_beam, muzzle(), rb.global_position)
	else:
		var e: CharacterBody3D = held
		var target_pos := want - Vector3.UP * float(e.info.scale)
		e.global_position = e.global_position.lerp(target_pos, 1.0 - exp(-18.0 * delta))
		e.velocity = Vector3.ZERO
		fx.stretch(grav_beam, muzzle(), e.global_position + Vector3.UP * float(e.info.scale))


func _process(delta: float) -> void:
	cd -= delta
	alt_cd -= delta
	kick_cd -= delta
	hook_cd -= delta
	rope_t -= delta
	kick_t += delta
	aim_t += delta
	var can: bool = player.input_enabled and not player.dead and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or touch_mode)
	if tool == "grav":
		if can and Input.is_action_just_pressed("alt") and alt_cd <= 0.0:
			_grav_grab_or_drop()
		if can and Input.is_action_just_pressed("shoot") and cd <= 0.0:
			_grav_punt()
	else:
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
	var active_vm := grav_vm if tool == "grav" else vm
	active_vm.position = vm_base + sway + Vector3(0.0, recoil * 0.015, recoil * 0.07)
	active_vm.rotation = Vector3(recoil * 0.22, 0.0, 0.0)
	vm.visible = tool == "gun" and not player.third_person()
	grav_vm.visible = tool == "grav" and not player.third_person()
	tp_gun.visible = tool == "gun"
	tp_grav.visible = tool == "grav"
	player.avatar.aim = move_toward(player.avatar.aim, 1.0 if (aim_t < 1.2 or held != null) else 0.0, delta * 6.0)


func _grav_grab_or_drop() -> void:
	alt_cd = 0.16
	if held != null:
		drop_held()
		grav_used.emit(false)
		return
	var o := _origin()
	var fwd := _fwd()
	var q := PhysicsRayQueryParameters3D.create(o, o + fwd * GRAV_RANGE, 2 | 16, [player.get_rid()])
	var r := player.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return
	var col: Object = r.collider
	if col is RigidBody3D and not col.get("gone"):
		var rb := col as RigidBody3D
		held = rb
		held_prev_grav = rb.gravity_scale
		rb.gravity_scale = 0.0
		rb.sleeping = false
		held_dist = clampf(float(rb.get("size")) * 2.4 + 2.5, 4.0, 9.0)
		fx.burst(rb.global_position, Color(1.0, 0.65, 0.2), 12, 7.0, 0.1, 0.3)
		recoil = 0.7
		aim_t = 0.0
		grav_used.emit(false)
	elif col.has_method("hit") and not col.dead:
		held = col
		col.grabbed = true
		col.flying = false
		col.wind = 0.0
		col.velocity = Vector3.ZERO
		held_dist = clampf(float(col.info.scale) * 2.5 + 3.0, 4.5, 11.0)
		fx.burst(col.global_position + Vector3.UP * float(col.info.scale), Color(1.0, 0.65, 0.2), 14, 8.0, 0.12, 0.3)
		recoil = 0.7
		aim_t = 0.0
		grav_used.emit(false)


func _grav_punt() -> void:
	cd = 0.32
	var fwd := _fwd()
	aim_t = 0.0
	if held != null and is_instance_valid(held):
		var obj := held
		drop_held()
		var launch := fwd * 54.0 + Vector3.UP * 6.0 + player.velocity * 0.45
		if obj is RigidBody3D:
			var rb := obj as RigidBody3D
			rb.linear_velocity = launch
			rb.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
			fx.burst(rb.global_position, Color(1.0, 0.65, 0.2), 20, 14.0, 0.14, 0.35)
		elif obj.has_method("hit") and not obj.dead:
			obj.hit(2.0, launch, false, "grav")
			fx.burst(obj.global_position + Vector3.UP, Color(1.0, 0.65, 0.2), 22, 14.0, 0.14, 0.35)
		recoil = 2.4
		player.shake = maxf(player.shake, 0.16)
		fx.flash(muzzle(), true)
		grav_used.emit(true)
		return
	var o := _origin()
	var q := PhysicsRayQueryParameters3D.create(o, o + fwd * GRAV_PUNT_RANGE, 2 | 16, [player.get_rid()])
	var r := player.get_world_3d().direct_space_state.intersect_ray(q)
	var hit_any := false
	if not r.is_empty():
		var col: Object = r.collider
		var push := fwd * 44.0 + Vector3.UP * 8.0 + player.velocity * 0.4
		if col.has_method("poke"):
			col.poke(push * 0.75, r.position, 0.0)
			fx.burst(r.position, Color(1.0, 0.65, 0.2), 18, 12.0, 0.12, 0.35)
			hit_any = true
		elif col.has_method("hit") and not col.dead:
			col.hit(1.0, push, false, "grav")
			fx.burst(r.position, Color(1.0, 0.65, 0.2), 18, 12.0, 0.12, 0.35)
			hit_any = true
	if not hit_any:
		var sphere := SphereShape3D.new()
		sphere.radius = 2.6
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = sphere
		sq.transform = Transform3D(Basis.IDENTITY, o + fwd * 3.5)
		sq.collision_mask = 2 | 16
		for sr: Dictionary in player.get_world_3d().direct_space_state.intersect_shape(sq, 12):
			var c: Object = sr.collider
			var push := fwd * 38.0 + Vector3.UP * 8.0 + player.velocity * 0.4
			if c.has_method("poke"):
				c.poke(push * 0.7, c.global_position, 0.0)
				hit_any = true
			elif c.has_method("hit") and not c.dead:
				c.hit(1.0, push, false, "grav")
				hit_any = true
	recoil = 2.0 if hit_any else 1.2
	player.shake = maxf(player.shake, 0.15 if hit_any else 0.06)
	fx.flash(muzzle(), hit_any)
	grav_used.emit(true)


func _fwd() -> Vector3:
	if aim_node:
		return -aim_node.global_basis.z
	return -player.cam.global_basis.z


func _hook_ray() -> Array:
	if hook_node:
		return [hook_node.global_position, -hook_node.global_basis.z]
	return [_origin(), -player.cam.global_basis.z]


func _origin() -> Vector3:
	if aim_node:
		return aim_node.global_position
	var cam: Camera3D = player.cam
	var origin := cam.global_position
	if player.third_person():
		origin += -cam.global_basis.z * (player.cam_dist + 0.4)
	return origin


func _rope() -> void:
	var from := hook_node.global_position if hook_node else muzzle()
	if player.hook_on:
		fx.stretch(rope, from, player.hook_point)
	elif rope_t > 0.0:
		fx.stretch(rope, from, rope_end)
	else:
		rope.visible = false
	can_hook = false
	if not player.hook_on:
		var hr := _hook_ray()
		var o: Vector3 = hr[0]
		var q := PhysicsRayQueryParameters3D.create(o, o + (hr[1] as Vector3) * HOOK_RANGE, 1 | 2 | 16, [player.get_rid()])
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
			var brick_aim := _parry_aim(fwd, o.get("owner"))
			o.vel = brick_aim * 80.0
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
				if e.kind == "ninja":
					horde.achieve.emit("ninja")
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
			if p.thrown and not p.parried:
				p.parried = true
				p.linear_velocity = _parry_aim(fwd, horde.boss) * 55.0 + Vector3.UP * 4.0
				p.set_instance_hero()
				parried.emit("crate")
			else:
				p.poke(fwd * 16.0 + Vector3.UP * 5.0 + player.velocity * 0.5, p.global_position, 0.0)
			any = true
	if any:
		player.shake = maxf(player.shake, 0.2)
	kicked.emit(any)


func _parry_aim(fwd: Vector3, prefer: Object = null) -> Vector3:
	var eye: Vector3 = player.cam.global_position
	if prefer and is_instance_valid(prefer) and not prefer.dead:
		var pt: Vector3 = prefer.global_position + Vector3.UP * float(prefer.info.scale) - eye
		if pt.length() < 110.0 and pt.normalized().dot(fwd) > 0.72:
			return pt.normalized()
	var best := fwd
	var best_dot := 0.92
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
	var hr := _hook_ray()
	var fwd: Vector3 = hr[1]
	var o: Vector3 = hr[0]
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
	var ab: Basis = aim_node.global_basis if aim_node else player.cam.global_basis
	var fwd := _fwd()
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
		var dir := (fwd + ab.x * randfn(0.0, spread) + ab.y * randfn(0.0, spread)).normalized()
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
