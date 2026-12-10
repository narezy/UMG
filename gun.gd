extends Node3D

const Look := preload("res://look.gd")
const Skins := preload("res://skins.gd")
const Avatar := preload("res://avatar.gd")

signal shot(alt: bool)
signal hit(kill: bool, headshot: bool)
signal kicked(connected: bool)
signal hook_fired
signal parried(what: String)
signal grav_used(punt: bool)
signal tool_changed(t: String)
signal inspected

var RATE := 0.105
const RANGE := 400.0
const SPREAD := 0.009
const ALT_CD := 0.85
var PELLETS := 11
const ALT_SPREAD := 0.065
var ALT_PUSH := 17.0
const VM_POS := Vector3(0.24, -0.21, -0.42)
var KICK_CD := 0.42
var KICK_POWER := 30.0
var HOOK_RANGE := 90.0
const HOOK_CD := 0.2
const GRAV_RANGE := 36.0
const GRAV_PUNT_RANGE := 20.0

var player: CharacterBody3D
var fx: Node3D
var horde: Node3D
var world: Node3D
var leg: Node3D
var leg_l: Node3D
var hand_r: Node3D
var hand_l: Node3D
var rope: Node3D
var rope_r: Node3D
var rope_end := Vector3.ZERO
var rope_t := 0.0
var rope_r_end := Vector3.ZERO
var rope_r_t := 0.0
var kick_cd := 0.0
var kick_t := 9.0
var kick_l_t := 9.0
var kick_alt := false
var punch_cd := 0.0
var punch_l_t := 9.0
var punch_r_t := 9.0
var punch_alt := false
var inspect_t := 9.0
var draw_t := 9.0
var parry_nodes: Array[GeometryInstance3D] = []
var last_melee_ms := -99999
var last_melee_side := -1
var hook_cd := 0.0
var hook_r_cd := 0.0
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
var skin: Dictionary = Skins.LIST[0]
var tool := "gun"
var held: Object = null
var held_dist := 5.0
var held_prev_grav := 1.0
var touch_mode := false
var aim_node: Node3D
var vm_base := VM_POS
var perks: Node
var wall_k := 0.0
var hook_node: Node3D
var vr_hand_r: Node3D
var cd := 0.0
var alt_cd := 0.0
var recoil := 0.0
var aim_t := 9.0
var sway := Vector3.ZERO


static func grav_model(layer: int, with_hand := false) -> Node3D:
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
	if with_hand:
		_rounded(root, Vector3(0.0, -0.11, 0.19), Vector3(0.115, 0.115, 0.28), Color(0.035, 0.032, 0.035), layer, 0.025)
	var mz := Node3D.new()
	mz.name = "muzzle"
	mz.position = Vector3(0, 0.02, -0.42)
	root.add_child(mz)
	return root


static func hand_model(layer: int, _left_side: bool) -> Node3D:
	var root := Node3D.new()
	_rounded(root, Vector3(0, 0, 0.12), Vector3(0.135, 0.135, 0.36), Color(0.035, 0.032, 0.035), layer, 0.03)
	return root


static func _rounded(parent: Node3D, pos: Vector3, size: Vector3, c: Color, layer: int, radius: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Avatar.rounded_box(size, radius)
	mi.material_override = Look.flat()
	mi.position = pos
	mi.layers = layer
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	Look.paint(mi, c)
	Look.param(mi, "hero", 1.0)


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
	Look.param(mi, "hero", 1.0)


func _ready() -> void:
	vm = Skins.build_model(skin, 4, false)
	vm.position = VM_POS
	player.cam.add_child(vm)
	vm_muzzle = vm.get_node("muzzle")
	grav_vm = grav_model(4, false)
	grav_vm.position = VM_POS
	grav_vm.visible = false
	player.cam.add_child(grav_vm)
	grav_vm_muzzle = grav_vm.get_node("muzzle")
	tp_gun = Skins.build_model(skin, 4, false)
	player.avatar.attach_gun(tp_gun)
	tp_muzzle = tp_gun.get_node("muzzle")
	tp_grav = grav_model(4, false)
	tp_grav.visible = false
	player.avatar.attach_gun(tp_grav)
	grav_tp_muzzle = tp_grav.get_node("muzzle")
	hand_r = hand_model(4, false)
	hand_r.position = Vector3(0.28, -0.24, -0.44)
	hand_r.visible = false
	player.cam.add_child(hand_r)
	hand_l = hand_model(4, true)
	hand_l.position = Vector3(-0.28, -0.24, -0.44)
	hand_l.visible = false
	player.cam.add_child(hand_l)
	leg = _make_leg()
	player.cam.add_child(leg)
	leg_l = _make_leg()
	player.cam.add_child(leg_l)
	rope = fx.rope()
	rope_r = fx.rope()
	grav_beam = fx.beam(Color(1.0, 0.62, 0.15), 0.055)


func _make_leg() -> Node3D:
	var n := Node3D.new()
	_box(n, Vector3(0, 0, -0.35), Vector3(0.17, 0.17, 0.7), Color(0.05, 0.05, 0.06), 4)
	_box(n, Vector3(0, -0.02, -0.74), Vector3(0.2, 0.22, 0.18), Color(0.9, 0.9, 0.92), 4)
	n.visible = false
	return n


func apply_skin(s: Dictionary) -> void:
	skin = s
	var parent_vm: Node = vm.get_parent() if vm else player.cam
	var in_vr := aim_node != null
	if vm:
		vm.queue_free()
	vm = Skins.build_model(skin, 4, in_vr)
	vm.position = vm_base
	parent_vm.add_child(vm)
	vm_muzzle = vm.get_node("muzzle")
	if tp_gun:
		tp_gun.queue_free()
	tp_gun = Skins.build_model(skin, 4, false)
	player.avatar.attach_gun(tp_gun)
	tp_muzzle = tp_gun.get_node("muzzle")
	_sync_vis()


func set_tool(t: String) -> void:
	if t != "grav" and t != "hand":
		t = "gun"
	if tool == t:
		return
	if tool == "grav":
		drop_held()
	if tool == "hand":
		player.unhook(1)
	tool = t
	inspect_t = 9.0
	draw_t = 0.0
	_sync_vis()
	tool_changed.emit(tool)


func inspect() -> void:
	if player.dead or not player.input_enabled or aim_node != null:
		return
	inspect_t = 0.0
	inspected.emit()


func cycle_tool(allow_grav: bool, dir := 1) -> void:
	var order := ["gun", "hand", "grav"] if allow_grav else ["gun", "hand"]
	var i := order.find(tool)
	if i < 0:
		i = 0
	set_tool(order[(i + dir + order.size()) % order.size()])


func _sync_vis() -> void:
	var tp: bool = player.third_person() and aim_node == null
	if vm:
		vm.visible = tool == "gun" and not tp
	if grav_vm:
		grav_vm.visible = tool == "grav" and not tp
	if tp_gun:
		tp_gun.visible = tool == "gun"
	if tp_grav:
		tp_grav.visible = tool == "grav"
	if hand_r:
		hand_r.visible = tool == "hand" and not tp and aim_node == null
	if hand_l:
		hand_l.visible = tool == "hand" and not tp and aim_node == null
	if vr_hand_r:
		vr_hand_r.visible = tool == "hand"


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


func _muzzle_node() -> Node3D:
	if tool == "grav":
		return grav_tp_muzzle if (player.third_person() and aim_node == null) else grav_vm_muzzle
	return tp_muzzle if (player.third_person() and aim_node == null) else vm_muzzle


func muzzle() -> Vector3:
	return _muzzle_node().global_position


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
	punch_cd -= delta
	hook_cd -= delta
	hook_r_cd -= delta
	rope_t -= delta
	rope_r_t -= delta
	kick_t += delta
	kick_l_t += delta
	punch_l_t += delta
	punch_r_t += delta
	inspect_t += delta
	draw_t += delta
	aim_t += delta
	var can: bool = player.input_enabled and not player.dead and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or touch_mode)
	if tool == "grav":
		if can and Input.is_action_just_pressed("alt") and alt_cd <= 0.0:
			inspect_t = 9.0
			_grav_grab_or_drop()
		if can and Input.is_action_just_pressed("shoot") and cd <= 0.0:
			inspect_t = 9.0
			_grav_punt()
	elif tool == "hand":
		if aim_node != null:
			if can and Input.is_action_just_pressed("shoot") and hook_r_cd <= 0.0:
				_hook_fire(1)
			if bool(player.hooks[1].on) and (not can or not Input.is_action_pressed("shoot")):
				player.unhook(1)
		else:
			if can and Input.is_action_just_pressed("shoot") and punch_cd <= 0.0:
				flat_punch(0)
			if can and Input.is_action_just_pressed("alt") and punch_cd <= 0.0:
				flat_punch(1)
			if can and Input.is_action_just_pressed("hook_l") and hook_cd <= 0.0:
				_hook_fire(0)
			if can and Input.is_action_just_pressed("hook") and hook_r_cd <= 0.0:
				_hook_fire(1)
			if bool(player.hooks[1].on) and (not can or not Input.is_action_pressed("hook")):
				player.unhook(1)
	else:
		if can and Input.is_action_pressed("shoot") and cd <= 0.0:
			inspect_t = 9.0
			fire(false)
		if can and Input.is_action_just_pressed("alt") and alt_cd <= 0.0:
			inspect_t = 9.0
			fire(true)
	if can and aim_node == null and Input.is_action_just_pressed("kick"):
		if tool == "hand":
			if punch_cd <= 0.0:
				flat_punch(1 if punch_alt else 0)
				punch_alt = not punch_alt
		elif kick_cd <= 0.0:
			kick()
	if can and Input.is_action_just_pressed("coin"):
		coins.toss()
		aim_t = 0.0
	if can and Input.is_action_just_pressed("inspect"):
		inspect()
	if aim_node != null or tool != "hand":
		if can and (Input.is_action_just_pressed("hook") or Input.is_action_just_pressed("hook_l")) and hook_cd <= 0.0:
			_hook_fire(0)
	var hold_left := Input.is_action_pressed("hook_l") if (tool == "hand" and aim_node == null) else (Input.is_action_pressed("hook") or Input.is_action_pressed("hook_l"))
	if bool(player.hooks[0].on) and (not can or not hold_left):
		player.unhook(0)
	_rope()
	_leg()
	recoil = lerpf(recoil, 0.0, 1.0 - exp(-12.0 * delta))
	if aim_node != null:
		sway = Vector3.ZERO
	else:
		var spd: float = player.horizontal_speed()
		var target := Vector3(0.0, -minf(spd, 40.0) * 0.0015, 0.0)
		if player.is_on_floor() and not player.sliding and spd > 1.0:
			target += Vector3(sin(player.bob_t) * 0.012, absf(cos(player.bob_t)) * 0.012, 0.0)
		if player.sliding:
			target += Vector3(-0.04, 0.03, 0.0)
		sway = sway.lerp(target, 1.0 - exp(-10.0 * delta))
	var active_vm := grav_vm if tool == "grav" else vm
	if aim_node != null:
		active_vm.position = vm_base + Vector3(0.0, recoil * 0.012, recoil * 0.055)
		active_vm.rotation = Vector3(recoil * 0.16, 0.0, 0.0)
	else:
		var dp := Vector3.ZERO
		var dr := Vector3.ZERO
		if draw_t < 0.28:
			var dt0 := 1.0 - clampf(draw_t / 0.28, 0.0, 1.0)
			var de := dt0 * dt0
			dp += Vector3(0.0, -0.22 * de, 0.1 * de)
			dr += Vector3(-0.9 * de, 0.35 * de, 0.0)
		if tool != "hand" and inspect_t < 1.65:
			var ip := _inspect_pose(inspect_t, tool == "grav")
			dp += ip[0] as Vector3
			dr += ip[1] as Vector3
		var wk := _wall(delta)
		var wp := Vector3(-0.05 * wk, 0.02 * wk, 0.34 * wk)
		active_vm.position = vm_base + sway + dp + wp + Vector3(0.0, recoil * 0.015, recoil * 0.07)
		active_vm.rotation = dr + Vector3(0.55 * wk, 0.2 * wk, 0.0) + Vector3(recoil * 0.22, 0.0, 0.0)
		_pose_hands(dp + wp * 0.8)
	if bool(skin.get("rainbow", false)) and vm and vm.has_meta("acc"):
		var rc := Color.from_hsv(fmod(Time.get_ticks_msec() * 0.0005, 1.0), 0.75, 1.0)
		for m: MeshInstance3D in vm.get_meta("acc"):
			Look.param(m, "tint", rc)
	_sync_vis()
	player.avatar.aim = move_toward(player.avatar.aim, 1.0 if (aim_t < 1.2 or held != null) else 0.0, delta * 6.0)


func _wall(delta: float) -> float:
	var k := 0.0
	if not player.third_person():
		var cam: Camera3D = player.cam
		var o := cam.global_position
		var space := player.get_world_3d().direct_space_state
		var reach := 0.95
		var best := reach
		for d: Vector3 in [Vector3(0, 0, -1), Vector3(0.24, -0.21, -0.42).normalized(), Vector3(-0.28, -0.24, -0.44).normalized()]:
			var dir := cam.global_basis * d
			var q := PhysicsRayQueryParameters3D.create(o, o + dir * reach, 1 | 2 | 16, [player.get_rid()])
			var r := space.intersect_ray(q)
			if not r.is_empty():
				best = minf(best, o.distance_to(r.position))
		k = clampf((reach - best) / 0.75, 0.0, 1.0)
	wall_k = lerpf(wall_k, k, 1.0 - exp(-18.0 * delta))
	return wall_k


func _inspect_pose(t: float, is_grav: bool) -> Array:
	if is_grav:
		var e := sin(clampf(t / 1.65, 0.0, 1.0) * PI)
		var w := sin(t * 4.2)
		return [Vector3(-0.12 * e, 0.06 * e, -0.04 * e), Vector3(0.28 * e + 0.12 * w * e, 0.85 * e * sin(t * 2.4), -0.25 * e)]
	if t < 0.4:
		var f := clampf(t / 0.4, 0.0, 1.0)
		var sf := sin(f * PI)
		return [Vector3(-0.08 * f, 0.09 * sf, -0.04 * sf), Vector3(-TAU * (1.0 - pow(1.0 - f, 2.0)), 0.4 * f, -0.15 * f)]
	if t < 0.95:
		var f := clampf((t - 0.4) / 0.55, 0.0, 1.0)
		var s := smoothstep(0.0, 1.0, f)
		return [Vector3(lerpf(-0.08, -0.15, s), lerpf(0.0, 0.06, s), -0.05 * s), Vector3(lerpf(0.0, 0.2, s), lerpf(0.4, 1.15, s), lerpf(-0.15, -0.28, s))]
	if t < 1.4:
		var f := clampf((t - 0.95) / 0.45, 0.0, 1.0)
		var s := smoothstep(0.0, 1.0, f)
		return [Vector3(lerpf(-0.15, -0.1, s), lerpf(0.06, 0.05, s), -0.04), Vector3(lerpf(0.2, -0.12, s), lerpf(1.15, -0.85, s), lerpf(-0.28, 0.22, s))]
	var f := clampf((t - 1.4) / 0.25, 0.0, 1.0)
	var s := smoothstep(0.0, 1.0, f)
	return [Vector3(lerpf(-0.1, 0.0, s), lerpf(0.05, 0.0, s), lerpf(-0.04, 0.0, s)), Vector3(lerpf(-0.12, 0.0, s), lerpf(-0.85, 0.0, s), lerpf(0.22, 0.0, s))]


func _pose_hands(draw_off: Vector3) -> void:
	var pl := sin(clampf(punch_l_t / 0.22, 0.0, 1.0) * PI) if punch_l_t < 0.22 else 0.0
	var pr := sin(clampf(punch_r_t / 0.22, 0.0, 1.0) * PI) if punch_r_t < 0.22 else 0.0
	var il_p := Vector3.ZERO
	var ir_p := Vector3.ZERO
	var il_r := Vector3.ZERO
	var ir_r := Vector3.ZERO
	if inspect_t < 1.5 and pl == 0.0 and pr == 0.0:
		var e := sin(clampf(inspect_t / 1.5, 0.0, 1.0) * PI)
		var wl := maxf(0.0, sin(inspect_t * 7.5))
		var wr := maxf(0.0, -sin(inspect_t * 7.5))
		il_p = Vector3(0.11 * e, 0.06 * e + 0.04 * wl * e, -0.06 * e)
		ir_p = Vector3(-0.11 * e, 0.06 * e + 0.04 * wr * e, -0.06 * e)
		il_r = Vector3(0.35 * e + 0.25 * wl * e, -0.45 * e, -0.35 * e)
		ir_r = Vector3(0.35 * e + 0.25 * wr * e, 0.45 * e, 0.35 * e)
	hand_l.position = Vector3(-0.28, -0.24, -0.44) + sway + draw_off + il_p + Vector3(0.18 * pl, 0.06 * pl, -0.38 * pl + (-0.06 if bool(player.hooks[0].on) else 0.0))
	hand_r.position = Vector3(0.28, -0.24, -0.44) + sway + draw_off + ir_p + Vector3(-0.18 * pr, 0.06 * pr, -0.38 * pr + (-0.06 if bool(player.hooks[1].on) else 0.0))
	hand_l.rotation = il_r + Vector3(0.22 * pl, -0.45 * pl, -0.35 * pl)
	hand_r.rotation = ir_r + Vector3(0.22 * pr, 0.45 * pr, 0.35 * pr)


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
		fx.flash(muzzle(), true, Color(1.0, 0.65, 0.2))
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
	fx.flash(muzzle(), hit_any, Color(1.0, 0.65, 0.2))
	grav_used.emit(true)


func _fwd() -> Vector3:
	if aim_node:
		return -_muzzle_node().global_basis.z.normalized()
	return -player.cam.global_basis.z


func _aim_basis() -> Basis:
	if aim_node:
		return _muzzle_node().global_basis
	return player.cam.global_basis


func _hook_ray(slot := 0) -> Array:
	if slot == 1 and aim_node:
		return [aim_node.global_position, -aim_node.global_basis.z]
	if slot == 0 and hook_node:
		return [hook_node.global_position, -hook_node.global_basis.z]
	var cam: Camera3D = player.cam
	var origin := cam.global_position
	if player.third_person():
		origin += -cam.global_basis.z * (player.cam_dist + 0.4)
	return [origin, -cam.global_basis.z]


func _origin() -> Vector3:
	if aim_node:
		return muzzle()
	var cam: Camera3D = player.cam
	var origin := cam.global_position
	if player.third_person():
		origin += -cam.global_basis.z * (player.cam_dist + 0.4)
	return origin


func _rope() -> void:
	var from_l := hook_node.global_position if hook_node else (hand_l.global_position if tool == "hand" and not player.third_person() else muzzle())
	if bool(player.hooks[0].on):
		var pt0: Vector3 = player.hooks[0].point
		var sl0 := maxf(0.0, float(player.hooks[0].len) - from_l.distance_to(pt0))
		fx.stretch_rope(rope, from_l, pt0, sl0)
	elif rope_t > 0.0:
		fx.stretch_rope(rope, from_l, rope_end, 1.2)
	else:
		rope.visible = false
	var from_r := aim_node.global_position if aim_node else (hand_r.global_position if not player.third_person() else muzzle())
	if bool(player.hooks[1].on):
		var pt1: Vector3 = player.hooks[1].point
		var sl1 := maxf(0.0, float(player.hooks[1].len) - from_r.distance_to(pt1))
		fx.stretch_rope(rope_r, from_r, pt1, sl1)
	elif rope_r_t > 0.0:
		fx.stretch_rope(rope_r, from_r, rope_r_end, 1.2)
	else:
		rope_r.visible = false
	can_hook = false
	if not player.both_hooks():
		var hr := _hook_ray(0)
		var o: Vector3 = hr[0]
		var f: Vector3 = hr[1]
		var q := PhysicsRayQueryParameters3D.create(o, o + f * HOOK_RANGE, 1 | 2 | 16, [player.get_rid()])
		can_hook = not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty() or _hook_assist(o, f) != Vector3.INF


func _leg() -> void:
	if aim_node != null:
		leg.visible = false
		leg_l.visible = false
		return
	var k := clampf(kick_t / 0.3, 0.0, 1.0)
	leg.visible = k < 1.0 and not player.third_person()
	if leg.visible:
		var p := sin(k * PI)
		leg.position = Vector3(0.11, lerpf(-1.0, -0.42, p), lerpf(0.1, -0.25, p))
		leg.rotation = Vector3(lerpf(-0.6, 0.15, p), 0.0, 0.0)
	var kl := clampf(kick_l_t / 0.3, 0.0, 1.0)
	leg_l.visible = kl < 1.0 and not player.third_person()
	if leg_l.visible:
		var pl := sin(kl * PI)
		leg_l.position = Vector3(-0.11, lerpf(-1.0, -0.42, pl), lerpf(0.1, -0.25, pl))
		leg_l.rotation = Vector3(lerpf(-0.6, 0.15, pl), 0.0, 0.0)


func _note_melee_combo(side: int, label: String) -> void:
	var now := Time.get_ticks_msec()
	if last_melee_side != -1 and last_melee_side != side and now - last_melee_ms < 850:
		player.trick.emit(label, 2.0)
		horde.achieve.emit("combo")
	last_melee_side = side
	last_melee_ms = now


func kick() -> void:
	kick_cd = KICK_CD
	kick_t = 0.0
	kick_alt = false
	player.avatar.kick = 1.0
	var fwd: Vector3 = -player.cam.global_basis.z
	var center: Vector3 = player.global_position + Vector3.UP * 1.0
	var any := _melee_hit(center, fwd, 3.4, 2.2, KICK_POWER, "kick")
	if any:
		player.shake = maxf(player.shake, 0.2)
	kicked.emit(any)


func flat_punch(side: int) -> void:
	inspect_t = 9.0
	punch_cd = 0.22
	if side == 0:
		punch_l_t = 0.0
	else:
		punch_r_t = 0.0
	player.avatar.punch = 1.0
	var fwd: Vector3 = -player.cam.global_basis.z
	var center: Vector3 = player.global_position + Vector3.UP * 1.15
	var any := _melee_hit(center, fwd, 3.3, 2.1, KICK_POWER * 1.05, "punch")
	if any:
		player.shake = maxf(player.shake, 0.18)
		_note_melee_combo(side, "left right!")
	kicked.emit(any)


func punch(pos: Vector3, vel: Vector3, side: int) -> bool:
	var spd := vel.length()
	if spd < 2.5:
		return false
	var fwd := vel / spd
	var power := clampf(spd * 5.2, 24.0, 52.0)
	var any := _melee_hit(pos, fwd, 1.15, 1.0, power, "punch", true)
	if any:
		_note_melee_combo(side, "left right!")
		if spd > 5.0:
			player.trick.emit("haymaker!", 2.5)
		kicked.emit(true)
	return any


func _mark_parry(nodes: Array) -> void:
	for n in nodes:
		if n is GeometryInstance3D and not parry_nodes.has(n):
			parry_nodes.append(n)


func _melee_hit(center: Vector3, fwd: Vector3, reach: float, prop_r: float, power: float, how: String, is_vr_punch := false) -> bool:
	var any := false
	var aim := _parry_aim(fwd)
	if coins:
		for c: Dictionary in coins.coins.duplicate():
			if not c.alive or not c.air or c.kind != "toss":
				continue
			var cp: Vector3 = c.pos
			var to_c := cp - center
			var cd_max := 2.4 if is_vr_punch else 4.2
			if to_c.length() < cd_max and (is_vr_punch or to_c.length() < 2.2 or to_c.normalized().dot(fwd) > 0.2):
				coins.punch(c, fwd)
				any = true
				break
	for o: Dictionary in horde.orbs:
		if o.get("parried", false):
			continue
		var mi: MeshInstance3D = o.mesh
		var to: Vector3 = mi.global_position - center
		var max_d := 2.2 if is_vr_punch else 4.5
		if to.length() < max_d and (is_vr_punch or to.length() < 2.2 or to.normalized().dot(fwd) > 0.2):
			var brick_aim := _parry_aim(fwd, o.get("owner"))
			o.vel = brick_aim * 80.0
			o.parried = true
			o.life = 4.0
			Look.paint(mi, Color(0.4, 0.95, 1.0), 4.0)
			mi.scale = Vector3.ONE * 1.6
			Look.param(mi, "hero", 1.0)
			_mark_parry([mi])
			fx.burst(mi.global_position, Color(0.5, 1.0, 1.0), 24, 16.0, 0.12, 0.35)
			any = true
			parried.emit("brick")
	for e in horde.alive.duplicate():
		if e.dead:
			continue
		var sc := float(e.info.scale)
		var to: Vector3 = e.global_position + Vector3.UP * 0.9 * sc - center
		var d := to.length()
		if d < reach + 0.55 * sc and (is_vr_punch or d < 1.6 or to.normalized().dot(fwd) > 0.35):
			var v: Vector3 = fwd * power + Vector3.UP * 9.0 + player.velocity * 0.7
			if e.wind > 0.0:
				e.set_hero(0.8)
				_mark_parry(e.avatar.meshes)
				if e.kind == "ninja":
					horde.achieve.emit("ninja")
				e.hit(3.0, aim * 52.0 + Vector3.UP * 10.0, false, "parry")
				fx.burst(e.global_position + Vector3.UP * sc, Color(0.5, 1.0, 1.0), 30, 18.0, 0.14, 0.4)
				parried.emit("punch")
			else:
				e.hit(1.5 if is_vr_punch else 1.0, v, false, how)
			fx.burst(e.global_position + Vector3.UP * sc, Color(1.0, 1.0, 0.85), 14, 10.0, 0.12, 0.3)
			any = true
	var sphere := SphereShape3D.new()
	sphere.radius = prop_r
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.transform = Transform3D(Basis.IDENTITY, center + (Vector3.ZERO if is_vr_punch else fwd * 1.6))
	q.collision_mask = 16
	for r: Dictionary in player.get_world_3d().direct_space_state.intersect_shape(q, 16):
		var p: Object = r.collider
		if p.has_method("poke"):
			if p.thrown and not p.parried:
				p.parried = true
				p.linear_velocity = _parry_aim(fwd, horde.boss) * 55.0 + Vector3.UP * 4.0
				p.set_instance_hero()
				_mark_parry(p.get_children())
				parried.emit("crate")
			else:
				p.poke(fwd * (power * 0.6) + Vector3.UP * 5.0 + player.velocity * 0.5, p.global_position, 1.0 if how == "punch" else 0.0)
			any = true
	return any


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


func _hook_assist(o: Vector3, fwd: Vector3) -> Vector3:
	if world == null:
		return Vector3.INF
	var space := player.get_world_3d().direct_space_state
	var best := Vector3.INF
	var best_dot := 0.962
	for pt: Vector3 in world.hook_spots:
		var to := pt - o
		var d := to.length()
		if d < 3.0 or d > HOOK_RANGE:
			continue
		var dt := (to / d).dot(fwd)
		if dt > best_dot:
			var q := PhysicsRayQueryParameters3D.create(o, pt, 1, [player.get_rid()])
			var r := space.intersect_ray(q)
			if r.is_empty() or (r.position as Vector3).distance_to(pt) < 8.0:
				best_dot = dt
				best = (r.position as Vector3) if not r.is_empty() else pt
	return best


func _hook_fire(slot := 0) -> void:
	inspect_t = 9.0
	if slot == 1:
		hook_r_cd = HOOK_CD
	else:
		hook_cd = HOOK_CD
	var hr := _hook_ray(slot)
	var fwd: Vector3 = hr[1]
	var o: Vector3 = hr[0]
	var q := PhysicsRayQueryParameters3D.create(o, o + fwd * HOOK_RANGE, 1 | 2 | 16, [player.get_rid()])
	var r := player.get_world_3d().direct_space_state.intersect_ray(q)
	hook_fired.emit()
	aim_t = 0.0
	if r.is_empty():
		var mag := _hook_assist(o, fwd)
		if mag != Vector3.INF:
			player.hook(mag, slot)
			return
		if slot == 1:
			rope_r_end = o + fwd * 25.0
			rope_r_t = 0.12
		else:
			rope_end = o + fwd * 25.0
			rope_t = 0.12
		return
	var col: Object = r.collider
	var at: Vector3 = r.position
	if col.has_method("yank"):
		col.yank(player.global_position + Vector3(fwd.x, 0.0, fwd.z).normalized() * 3.0 + Vector3.UP * 1.2)
		if slot == 1:
			rope_r_end = at
			rope_r_t = 0.18
		else:
			rope_end = at
			rope_t = 0.18
		player.trick.emit("yoink", 0.0)
	elif col is RigidBody3D:
		var rb := col as RigidBody3D
		var back := (player.global_position + Vector3.UP - at).normalized()
		rb.apply_central_impulse((back * 20.0 + Vector3.UP * 7.0) * rb.mass)
		if slot == 1:
			rope_r_end = at
			rope_r_t = 0.18
		else:
			rope_end = at
			rope_t = 0.18
	else:
		player.hook(at, slot)


func _shot_colors(alt: bool) -> Array:
	if bool(skin.get("rainbow", false)):
		var h := fmod(Time.get_ticks_msec() * 0.0012 + (0.35 if alt else 0.0), 1.0)
		var c := Color.from_hsv(h, 0.85, 1.0)
		return [c, c.lightened(0.2)]
	return [skin.alt_tracer if alt else skin.tracer, skin.spark]


func fire(alt: bool) -> void:
	var ab := _aim_basis()
	var fwd := _fwd()
	var origin := _origin()
	var space := player.get_world_3d().direct_space_state
	var cols := _shot_colors(alt)
	var tc: Color = cols[0]
	var sc_col: Color = cols[1]
	var tw: float = float(skin.alt_width if alt else skin.width)
	var is_dart := bool(skin.get("dart", false))
	var coin: Dictionary = coins.find(origin, fwd, 150.0)
	if not coin.is_empty() and coins._clear(origin, coin.pos):
		fx.tracer(muzzle(), coin.pos, true, tc, tw)
		coins.shoot(coin, 3 if alt else 1)
		fx.flash(muzzle(), alt, tc)
		aim_t = 0.0
		recoil = 2.6 if alt else 1.0
		if alt:
			alt_cd = ALT_CD
		else:
			cd = RATE
		shot.emit(alt)
		return
	var from := muzzle()
	var special: String = perks.ammo_for(alt) if perks else ""
	var slug := special == "slug"
	var n := (1 if slug else PELLETS) if alt else 1
	var spread := (0.0 if slug else ALT_SPREAD) if alt else SPREAD
	var hits := {}
	var last_end := origin + fwd * RANGE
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
				h.dmg += (2.0 if head else 1.0) * (8.0 if slug else 1.0)
				h.push += dir * (40.0 if slug else (2.3 if alt else 1.5))
				h.head = h.head or head
				fx.burst(end, Color(0.9, 0.12, 0.1), 6, 6.0, 0.09, 0.4)
			elif col.has_method("poke"):
				col.poke(dir * (2.5 if alt else 1.5), end, 1.0)
				fx.burst(end, sc_col, 3, 5.0, 0.06, 0.25)
			else:
				fx.burst(end, sc_col, 3 if not alt else 2, 5.0, 0.06, 0.25)
		if i == 0:
			last_end = end
		if not alt or i % 3 == 0 or slug:
			if is_dart:
				fx.dart(from, end, tc)
			else:
				fx.tracer(from, end, alt, tc, tw)
	for col: Object in hits:
		if not is_instance_valid(col):
			continue
		var h: Dictionary = hits[col]
		var push: Vector3 = h.push
		if alt:
			push += Vector3.UP * 2.5 * minf(h.dmg, 5.0)
		var kill: bool = col.hit(h.dmg, push, h.head, "shotgun" if alt else "shot")
		hit.emit(kill, h.head)
	if perks and (special != "" or perks.chain) and not alt:
		perks.after_shot(special, last_end, hits.keys(), from)
	fx.flash(from, alt, tc)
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
