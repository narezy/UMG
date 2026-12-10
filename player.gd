extends CharacterBody3D

signal jumped(kind: String)
signal landed(impact: float)
signal dashed
signal slide_started
signal wallrun_started
signal trick(text: String, gain: float)
signal hurt_taken(amount: float)
signal died
signal padded(kind: String)
signal hooked
signal dual_hooked

const Avatar := preload("res://avatar.gd")

var RUN_SPEED := 14.0
const CROUCH_SPEED := 4.5
const GROUND_ACCEL := 90.0
const STOP_DECEL := 70.0
const BRAKE_DECEL := 45.0
const OVERSPEED_DECAY := 3.0
const OVERSPEED_DRAG := 0.06
const OVERSPEED_STOP := 18.0
const GROUND_TURN := 6.5
const GRAVITY := 34.0
const JUMP_V := 11.5
const AIR_JUMP_V := 11.0
var MAX_AIR_JUMPS := 2
const COYOTE := 0.12
const JUMP_BUFFER := 0.14
const BHOP_GRACE := 0.15
const AIR_CONTROL := 3.0
const AIR_CAP := 1.3
const AIR_ACCEL := 110.0
const AIR_DRAG_FROM := 55.0
const AIR_DRAG := 0.18
const MAX_SPEED := 150.0
const FLOOR_PRESS := 1.0
const RAMP_JUMP := 0.5

const SLIDE_START := 16.0
const SLIDE_RESTART := 0.7
const SLIDE_FRICTION := 1.2
const SLIDE_DRAG := 0.06
const SLIDE_STEER := 2.0
const SLIDE_MIN := 4.5
const SLIDE_HOP_WINDOW := 0.35
const SLIDE_HOP_PERFECT := 0.1
const SLIDE_HOP_BONUS := 3.4
const SLIDE_HOP_JUMP := 0.92

const DASH_SPEED := 38.0
const DASH_TIME := 0.15
const DASH_EXIT := 20.0
const DASH_JUMP_SPEED := 26.0
const DASH_JUMP_V := 8.5
var STAMINA_MAX := 3.0
const STAMINA_REGEN := 1.25

const WALL_RAY := 1.15
const WALL_JUMP_OUT := 9.0
const WALL_JUMP_V := 12.5
const WALL_JUMP_BONUS := 2.5

const WALLRUN_RAY := 1.0
const WALLRUN_MIN := 7.0
const WALLRUN_TIME := 1.9
const WALLRUN_SPEED := 15.0
const WALLRUN_ACCEL := 8.0
const WALLRUN_SINK := 7.0
const WALLRUN_VACCEL := 22.0
const WALLRUN_JUMP_OUT := 10.0
const WALLRUN_JUMP_V := 10.5
const WALLRUN_JUMP_BONUS := 2.2
const WALLRUN_AIRTIME := 0.08

const STAND_H := 1.8
const CROUCH_H := 1.0
const STEP_H := 0.72
const EYE_STAND := 1.62
const EYE_CROUCH := 0.8
const PAD_LOOK := 3.2
var HP_MAX := 100.0
const REGEN_DELAY := 3.0
const REGEN := 22.0
const CAM_DIST := 3.4
const CAM_OFFSET := Vector3(0.6, 0.35, 0.0)
const HOOK_PULL := 52.0
const HOOK_REEL := 12.0
const HOOK_MIN := 2.5

var sens := 0.0022
var pad_sens := 1.0
var base_fov := 95.0
var input_enabled := true
var god := false
var perks: Node
var vr := false
var gorilla_grip := false
var gorilla_mode := false
var grav := 1.0
var avatar: Avatar
var hp := HP_MAX
var dead := false
var hurt_t := 9.0
var impulse := Vector3.ZERO
var cam_dist := 0.0
var cam_target := 0.0
var face_yaw := 0.0
var hook_on := false
var hook_point := Vector3.ZERO
var hook_len := 0.0
var hooks := [
	{"on": false, "point": Vector3.ZERO, "len": 0.0},
	{"on": false, "point": Vector3.ZERO, "len": 0.0},
]
var pad_cd := 0.0
var last_pad: Object

var head: Node3D
var cam: Camera3D
var shape: CollisionShape3D
var capsule: CapsuleShape3D

var air_jumps := MAX_AIR_JUMPS
var coyote := 0.0
var jump_buf := 0.0
var jump_queued := false
var ground_t := 0.0
var air_t := 0.0
var stamina := STAMINA_MAX
var dash_t := 0.0
var dash_dir := Vector3.ZERO
var dash_entry := 0.0

var sliding := false
var crouched := false
var slide_t := 0.0
var slide_cd := 0.0

var wallrunning := false
var wall_n := Vector3.ZERO
var wall_t := 0.0
var last_wall_n := Vector3.ZERO

var floor_n := Vector3.UP

var eye := EYE_STAND
var eye_target := EYE_STAND
var land_dip := 0.0
var shake := 0.0
var fov_kick := 0.0
var roll_kick := 0.0
var turn_left := 0.0
var bob_t := 0.0
var bob := 0.0
var step_smooth := 0.0
var step_hold_t := 0.0


func _ready() -> void:
	capsule = CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = STAND_H
	shape = CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = STAND_H * 0.5
	add_child(shape)
	head = Node3D.new()
	head.position.y = EYE_STAND
	add_child(head)
	cam = Camera3D.new()
	cam.fov = base_fov
	cam.near = 0.05
	cam.far = 2500.0
	head.add_child(cam)
	cam.current = true
	avatar = Avatar.new()
	avatar.ik_enabled = true
	add_child(avatar)
	avatar.set_hero(1.0)
	avatar.visible = false
	collision_layer = 4
	collision_mask = 1 | 16
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.5
	max_slides = 6


func look(e: InputEventMouseMotion) -> void:
	_turn(e.screen_relative * sens)


func look_delta(d: Vector2) -> void:
	_turn(d * sens)


func _turn(r: Vector2) -> void:
	rotate_y(-r.x)
	head.rotation.x = clampf(head.rotation.x - r.y, -1.55, 1.55)


func respawn(pos: Vector3, yaw: float) -> void:
	global_position = pos
	rotation = Vector3(0.0, yaw, 0.0)
	head.rotation.x = 0.0
	velocity = Vector3.ZERO
	sliding = false
	wallrunning = false
	last_wall_n = Vector3.ZERO
	dash_t = 0.0
	turn_left = 0.0
	stamina = STAMINA_MAX
	air_jumps = MAX_AIR_JUMPS
	hp = HP_MAX
	dead = false
	input_enabled = true
	impulse = Vector3.ZERO
	hurt_t = 9.0
	unhook(-1)
	gorilla_grip = false
	pad_cd = 0.0
	step_smooth = 0.0
	step_hold_t = 0.0
	if avatar:
		avatar.reset_phys()


func hurt(amount: float, push: Vector3) -> void:
	if dead or god:
		return
	if perks and perks.block_hit():
		impulse += push * 0.5
		return
	hp -= amount
	hurt_t = 0.0
	impulse += push
	shake = maxf(shake, 0.25)
	roll_kick += randf_range(-1.0, 1.0) * deg_to_rad(6.0)
	hurt_taken.emit(amount)
	if hp <= 0.0 and perks and perks.revive():
		return
	if hp <= 0.0:
		hp = 0.0
		dead = true
		input_enabled = false
		unhook(-1)
		sliding = false
		wallrunning = false
		died.emit()


func set_third_person(on: bool) -> void:
	cam_target = CAM_DIST if on else 0.0


func third_person() -> bool:
	return cam_dist > 0.6


func any_hook() -> bool:
	return bool(hooks[0].on) or bool(hooks[1].on)


func both_hooks() -> bool:
	return bool(hooks[0].on) and bool(hooks[1].on)


func hook(point: Vector3, slot := 0) -> void:
	var was_other: bool = bool(hooks[1 - slot].on)
	hooks[slot].on = true
	hooks[slot].point = point
	hooks[slot].len = (global_position + Vector3.UP - point).length()
	hook_on = any_hook()
	hook_point = point
	hook_len = float(hooks[slot].len)
	air_jumps = MAX_AIR_JUMPS
	if wallrunning:
		_end_wallrun()
	dash_t = 0.0
	sliding = false
	if is_on_floor():
		impulse.y += 4.5 if vr else 6.0
	fov_kick = maxf(fov_kick, 8.0 if was_other else 6.0)
	hooked.emit()
	if was_other:
		trick.emit("slingshot!", 3.0)
		dual_hooked.emit()


func unhook(slot := -1) -> void:
	if slot < 0:
		hooks[0].on = false
		hooks[1].on = false
	else:
		hooks[slot].on = false
	hook_on = any_hook()
	if bool(hooks[0].on):
		hook_point = hooks[0].point
		hook_len = float(hooks[0].len)
	elif bool(hooks[1].on):
		hook_point = hooks[1].point
		hook_len = float(hooks[1].len)


func _hook_pull(hv: Vector3, delta: float) -> Vector3:
	var v := Vector3(hv.x, velocity.y, hv.z)
	if dead:
		unhook(-1)
		return hv
	var anchor_pos := global_position + Vector3.UP
	var max_v := 24.0 if vr else 36.0
	var pull := 28.0 if vr else 46.0
	var reel := 8.0 if vr else 11.0
	if both_hooks():
		var p0: Vector3 = hooks[0].point
		var p1: Vector3 = hooks[1].point
		var mid := (p0 + p1) * 0.5
		var to_mid := mid - anchor_pos
		var dm := to_mid.length()
		var dual_max := max_v * 1.25
		if dm > 3.5:
			var dir := to_mid / dm
			var along := v.dot(dir)
			if along < dual_max:
				v += dir * minf(pull * 1.45 * delta, dual_max - along)
		else:
			v *= exp(-7.0 * delta)
		for i in 2:
			var h: Dictionary = hooks[i]
			var r := anchor_pos - (h.point as Vector3)
			var d := r.length()
			h.len = maxf(minf(float(h.len), d), HOOK_MIN)
			if d > float(h.len) and d > 0.01:
				var n := r / d
				var out := v.dot(n)
				if out > 0.0:
					v -= n * out
		var spd2 := v.length()
		if spd2 > dual_max:
			v *= dual_max / spd2
	else:
		for i in 2:
			var h: Dictionary = hooks[i]
			if not bool(h.on):
				continue
			var r := anchor_pos - (h.point as Vector3)
			var d := r.length()
			if d < 0.01:
				continue
			var n := r / d
			if d > 4.5:
				var toward := -v.dot(n)
				if toward < max_v:
					v -= n * minf(pull * delta, max_v - toward)
				h.len = maxf(minf(float(h.len), d) - reel * delta, 3.5)
			else:
				h.len = maxf(minf(float(h.len), d), 3.0)
				v *= exp(-4.5 * delta)
			if d >= float(h.len):
				var out := v.dot(n)
				if out > 0.0:
					v -= n * out
				v -= n * minf((d - float(h.len)) * 10.0, 6.0) * delta
		var spd1 := v.length()
		if spd1 > max_v * 1.2:
			v *= (max_v * 1.2) / spd1
	velocity.y = v.y
	return Vector3(v.x, 0.0, v.z)


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _physics_process(delta: float) -> void:
	var was_floor := is_on_floor()
	var on_floor := was_floor
	var wish := _wish()
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var jp := jump_queued or (input_enabled and Input.is_action_just_pressed("jump"))
	jump_queued = false
	if jp and hook_on:
		unhook(-1)
	var cp := input_enabled and Input.is_action_just_pressed("crouch")
	var ch := input_enabled and Input.is_action_pressed("crouch")
	var jumped_now := false

	jump_buf = JUMP_BUFFER if jp else jump_buf - delta
	hurt_t += delta
	if hurt_t > REGEN_DELAY and not dead:
		hp = minf(HP_MAX, hp + REGEN * delta)
	pad_cd -= delta
	step_hold_t = maxf(step_hold_t - delta, 0.0)
	slide_t += delta
	slide_cd -= delta
	if dash_t <= 0.0:
		stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * delta)

	if on_floor:
		coyote = COYOTE
		air_jumps = MAX_AIR_JUMPS
		ground_t += delta
		air_t = 0.0
		floor_n = get_floor_normal()
		last_wall_n = Vector3.ZERO
		if wallrunning:
			_end_wallrun()
	else:
		coyote -= delta
		ground_t = 0.0
		air_t += delta

	if cp and on_floor and (hv.length() > 3.0 or wish != Vector3.ZERO):
		hv = _start_slide(hv, wish)
	if cp and wallrunning:
		_end_wallrun()
	if not ch:
		sliding = false
	crouched = ch and on_floor and not sliding

	if input_enabled and Input.is_action_just_pressed("dash") and stamina >= 1.0:
		stamina -= 1.0
		dash_dir = wish if wish != Vector3.ZERO else _flat_forward()
		dash_entry = hv.length()
		dash_t = DASH_TIME
		sliding = false
		if wallrunning:
			_end_wallrun()
		unhook(-1)
		fov_kick = maxf(fov_kick, 12.0)
		dashed.emit()

	if not on_floor and not wallrunning and dash_t <= 0.0 and not gorilla_grip and air_t > WALLRUN_AIRTIME:
		_try_wallrun(hv, wish)

	if jump_buf > 0.0:
		var kind := ""
		var wall := {}
		if on_floor or coyote > 0.0:
			kind = "ground"
		elif wallrunning:
			kind = "wallrun"
		else:
			wall = _nearest_wall()
			if not wall.is_empty() and air_jumps > 0:
				kind = "wall"
			elif air_jumps > 0:
				kind = "air"
		if kind != "":
			jump_buf = 0.0
			jumped_now = true
			var from_dash := dash_t > 0.0
			if from_dash:
				hv = dash_dir * maxf(dash_entry, DASH_JUMP_SPEED)
				dash_t = 0.0
			match kind:
				"ground":
					hv = _ground_jump(hv, from_dash)
				"wallrun":
					hv = _wallrun_jump(hv, wish)
				"wall":
					hv = _wall_jump(hv, wall)
				"air":
					hv = _air_jump(hv, wish)
			on_floor = false

	if jumped_now:
		gorilla_grip = false
		step_hold_t = 0.0
	if impulse != Vector3.ZERO:
		gorilla_grip = false
		if impulse.y > 0.0:
			step_hold_t = 0.0
		hv += Vector3(impulse.x, 0.0, impulse.z)
		if impulse.y > 0.0:
			velocity.y = maxf(velocity.y, 0.0) + impulse.y
			if on_floor:
				on_floor = false
				coyote = 0.0
				jumped_now = true
			if wallrunning:
				_end_wallrun()
		else:
			velocity.y += impulse.y
		impulse = Vector3.ZERO

	if dash_t > 0.0:
		dash_t -= delta
		hv = dash_dir * maxf(DASH_SPEED, dash_entry)
		velocity.y = 0.0
		if dash_t <= 0.0:
			hv = dash_dir * maxf(dash_entry, DASH_EXIT)
	elif gorilla_grip:
		pass
	elif hook_on:
		hv = _air_move(hv, wish, delta)
	elif wallrunning:
		hv = _wallrun_move(hv, wish, delta)
	elif on_floor:
		hv = _ground_move(hv, wish, delta)
		velocity.y = _plane_vy(hv) - FLOOR_PRESS
	else:
		hv = _air_move(hv, wish, delta)

	if dash_t > 0.0 or gorilla_grip:
		pass
	elif hook_on or (not wallrunning and not on_floor):
		var g_rate := 16.0 if (vr and gorilla_mode) else GRAVITY
		velocity.y -= g_rate * grav * delta
	if hook_on and dash_t <= 0.0:
		hv = _hook_pull(hv, delta)

	var spd := hv.length()
	if spd > MAX_SPEED:
		hv *= MAX_SPEED / spd
	velocity.x = hv.x
	velocity.z = hv.z
	if gorilla_grip:
		velocity = Vector3.ZERO
		_update_shape()
		return
	floor_snap_length = 0.0 if (vr and velocity.y > 0.2) else 0.5
	var pre_pos := global_position
	var pre_hv := Vector3(velocity.x, 0.0, velocity.z)
	var pre := velocity
	move_and_slide()
	if step_hold_t > 0.0 and not jumped_now and velocity.y > 0.0:
		velocity.y = 0.0
	var stepped := false
	if (was_floor or is_on_floor()) and not jumped_now and not wallrunning and pre_hv.length() > 0.35:
		stepped = _try_step(pre_pos, pre_hv, delta)
	if not stepped and (was_floor or is_on_floor()) and not jumped_now:
		var dy_move := global_position.y - pre_pos.y
		var max_ramp := absf(_plane_vy(pre_hv)) * delta + 0.025
		if absf(dy_move) > max_ramp and absf(dy_move) < STEP_H + 0.15:
			step_smooth = clampf(step_smooth - dy_move, -STEP_H, STEP_H)
	_shove(pre)
	if _pads(pre):
		pass
	elif is_on_floor() and not was_floor:
		_land(pre)
	elif was_floor and not is_on_floor() and not jumped_now and step_hold_t <= 0.0 and velocity.y > 7.0:
		fov_kick = maxf(fov_kick, 6.0)
		trick.emit("launch", 0.0)
	_update_shape()


func _try_step(pre_pos: Vector3, pre_hv: Vector3, delta: float) -> bool:
	var hit_wall := false
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if absf(c.get_normal().y) < 0.4:
			hit_wall = true
			break
	if not hit_wall:
		return false
	var dir := pre_hv.normalized()
	var space := get_world_3d().direct_space_state
	var probe := pre_pos + dir * (capsule.radius + 0.06)
	var q := PhysicsRayQueryParameters3D.create(probe + Vector3.UP * (STEP_H + 0.05), probe + Vector3.DOWN * 0.1, collision_mask, [get_rid()])
	var r := space.intersect_ray(q)
	if r.is_empty() or (r.normal as Vector3).y < 0.7:
		return false
	var dy: float = (r.position as Vector3).y - pre_pos.y
	if dy <= 0.03 or dy > STEP_H:
		return false
	var lift := dy + 0.02
	if test_move(Transform3D(global_basis, pre_pos), Vector3.UP * lift):
		return false
	var step_fwd := dir * maxf(pre_hv.length() * delta, 0.12)
	if test_move(Transform3D(global_basis, pre_pos + Vector3.UP * lift), step_fwd):
		return false
	global_position = pre_pos + step_fwd + Vector3.UP * dy
	apply_floor_snap()
	velocity.x = pre_hv.x
	velocity.z = pre_hv.z
	velocity.y = 0.0
	step_hold_t = 0.08
	step_smooth = clampf(step_smooth - (global_position.y - pre_pos.y), -STEP_H, STEP_H)
	return true


func _shove(pre: Vector3) -> void:
	var seen := {}
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var rb := c.get_collider() as RigidBody3D
		if rb == null or seen.has(rb):
			continue
		seen[rb] = true
		var n := c.get_normal()
		var into := -pre.dot(n)
		if n.y > 0.6 or into < 0.5:
			continue
		var push := -n * into
		push.y = maxf(push.y, 0.0) + into * 0.3
		rb.apply_impulse(push * rb.mass * 1.4, c.get_position() - rb.global_position)
		if into > 12.0 and rb.mass < 12.0:
			velocity.x = pre.x * 0.92
			velocity.z = pre.z * 0.92
			shake = maxf(shake, 0.12)
			if into > 20.0 and rb.has_method("poke"):
				rb.poke(Vector3.ZERO, c.get_position(), 1.0)


func _pads(pre: Vector3) -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var o := c.get_collider()
		if o == null or not o.has_meta("pad") or c.get_normal().y < 0.6:
			continue
		if o == last_pad and pad_cd > 0.0:
			return false
		last_pad = o
		pad_cd = 0.35
		var kind: String = o.get_meta("pad")
		var power: float = o.get_meta("power")
		var dir: Vector3 = o.get_meta("dir")
		var hv := Vector3(velocity.x, 0.0, velocity.z)
		match kind:
			"jump":
				velocity.y = 0.0
				impulse.y += power
				var push: float = o.get_meta("push")
				if push > 0.0:
					impulse += dir * push - hv
				fov_kick = maxf(fov_kick, 10.0)
			"bounce":
				var up := maxf(-pre.y * 0.95, 17.0)
				velocity.y = 0.0
				impulse.y += up
				fov_kick = maxf(fov_kick, 6.0)
			"lava":
				velocity.y = 0.0
				impulse.y += 15.0
				hurt(power, Vector3.ZERO)
				fov_kick = maxf(fov_kick, 6.0)
			"boost":
				var along := maxf(hv.dot(dir), RUN_SPEED)
				impulse += dir * (along + power) - hv
				fov_kick = maxf(fov_kick, 9.0)
		air_jumps = MAX_AIR_JUMPS
		stamina = minf(STAMINA_MAX, stamina + 0.5)
		padded.emit(kind)
		return kind != "boost"
	return false


func _wish() -> Vector3:
	if not input_enabled:
		return Vector3.ZERO
	var iv := Input.get_vector("left", "right", "forward", "back")
	var b := cam.global_basis if vr else global_basis
	var f := -b.z
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else -global_basis.z
	var r := f.cross(Vector3.UP).normalized()
	var w := r * iv.x - f * iv.y
	return w.normalized() if w.length() > 0.05 else Vector3.ZERO


func _flat_forward() -> Vector3:
	var f := -(cam.global_basis.z if vr else global_basis.z)
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3.FORWARD


func _plane_vy(hv: Vector3) -> float:
	if floor_n.y < 0.2:
		return 0.0
	return -(floor_n.x * hv.x + floor_n.z * hv.z) / floor_n.y


func _bonus(base: float, spd: float) -> float:
	return base * 30.0 / (30.0 + spd)


func _accelerate(hv: Vector3, dir: Vector3, wish_speed: float, accel: float, delta: float) -> Vector3:
	if dir == Vector3.ZERO:
		return hv
	var add := wish_speed - hv.dot(dir)
	if add <= 0.0:
		return hv
	return hv + dir * minf(accel * wish_speed * delta, add)


func _ground_move(hv: Vector3, wish: Vector3, delta: float) -> Vector3:
	if sliding:
		var g := Vector3.DOWN * GRAVITY * grav
		var along := g - floor_n * g.dot(floor_n)
		hv += Vector3(along.x, 0.0, along.z) * delta
		var s := hv.length()
		if s > 0.0:
			hv *= maxf(s - (SLIDE_FRICTION + s * SLIDE_DRAG) * delta, 0.0) / s
		if wish != Vector3.ZERO and hv.length() > 0.5 and hv.dot(wish) > -0.3:
			var a := hv.signed_angle_to(wish, Vector3.UP)
			hv = hv.rotated(Vector3.UP, clampf(a, -SLIDE_STEER * delta, SLIDE_STEER * delta))
		if hv.length() < SLIDE_MIN:
			sliding = false
		return hv
	if vr and gorilla_mode:
		return hv.move_toward(Vector3.ZERO, STOP_DECEL * delta)
	var top := CROUCH_SPEED if crouched else RUN_SPEED
	var spd := hv.length()
	if spd > top + 0.5:
		if ground_t <= BHOP_GRACE:
			return hv
		if wish == Vector3.ZERO:
			return hv.move_toward(Vector3.ZERO, (OVERSPEED_STOP + spd * 0.5) * delta)
		var ang := hv.signed_angle_to(wish, Vector3.UP)
		if absf(ang) > 2.0:
			return hv.move_toward(Vector3.ZERO, BRAKE_DECEL * delta)
		hv = hv.rotated(Vector3.UP, clampf(ang, -GROUND_TURN * delta, GROUND_TURN * delta))
		return hv * (maxf(spd - (OVERSPEED_DECAY + spd * OVERSPEED_DRAG) * delta, top) / spd)
	if wish == Vector3.ZERO:
		return hv.move_toward(Vector3.ZERO, STOP_DECEL * delta)
	return hv.move_toward(wish * top, GROUND_ACCEL * delta)


func _air_move(hv: Vector3, wish: Vector3, delta: float) -> Vector3:
	hv = _accelerate(hv, wish, RUN_SPEED, AIR_CONTROL, delta)
	if wish != Vector3.ZERO:
		var add := AIR_CAP - hv.dot(wish)
		if add > 0.0:
			hv += wish * minf(AIR_ACCEL * delta, add)
	var spd := hv.length()
	if spd > AIR_DRAG_FROM:
		hv *= (spd - (spd - AIR_DRAG_FROM) * AIR_DRAG * delta) / spd
	return hv


func _start_slide(hv: Vector3, wish: Vector3) -> Vector3:
	var spd := hv.length()
	var dir := hv / spd if spd > 1.0 else (wish if wish != Vector3.ZERO else _flat_forward())
	var target := spd
	if slide_cd <= 0.0:
		target = maxf(spd, SLIDE_START)
	sliding = true
	slide_t = 0.0
	slide_cd = SLIDE_RESTART
	slide_started.emit()
	return dir * target


func _ground_jump(hv: Vector3, from_dash: bool) -> Vector3:
	var vy := JUMP_V
	var kind := "jump"
	var spd := hv.length()
	if from_dash:
		vy = DASH_JUMP_V
		kind = "dash"
		fov_kick = maxf(fov_kick, 10.0)
		trick.emit("long jump", 0.0)
	elif sliding:
		kind = "slide"
		vy *= SLIDE_HOP_JUMP
		if slide_t <= SLIDE_HOP_WINDOW and spd > 2.0:
			var perfect := slide_t <= SLIDE_HOP_PERFECT
			var gain := _bonus(SLIDE_HOP_BONUS, spd) * (1.0 if perfect else 0.5)
			hv = hv / spd * (spd + gain)
			fov_kick = maxf(fov_kick, 6.0 if perfect else 3.0)
			trick.emit("perfect slide hop" if perfect else "slide hop", gain)
	elif ground_t <= BHOP_GRACE and spd > RUN_SPEED + 2.0:
		kind = "bhop"
	vy += maxf(_plane_vy(hv), 0.0) * RAMP_JUMP
	sliding = false
	coyote = 0.0
	velocity.y = vy
	jumped.emit(kind)
	return hv


func _air_jump(hv: Vector3, wish: Vector3) -> Vector3:
	air_jumps -= 1
	var spd := hv.length()
	if wish != Vector3.ZERO:
		var dir := wish
		if spd > 0.5:
			dir = hv.normalized().lerp(wish, 0.65)
			dir = dir.normalized() if dir.length() > 0.1 else wish
		hv = dir * maxf(spd, RUN_SPEED * 0.8)
	velocity.y = AIR_JUMP_V
	fov_kick = maxf(fov_kick, 4.0)
	avatar.on_air_jump()
	jumped.emit("air")
	return hv


func _wall_jump(hv: Vector3, wall: Dictionary) -> Vector3:
	var n: Vector3 = wall.normal
	n.y = 0.0
	n = n.normalized()
	var spd := maxf(hv.length(), RUN_SPEED)
	var into := hv.dot(n)
	if into < 0.0:
		hv -= n * into
	var dir := (hv + n * WALL_JUMP_OUT).normalized()
	var gain := _bonus(WALL_JUMP_BONUS, spd)
	hv = dir * (spd + gain)
	air_jumps -= 1
	velocity.y = WALL_JUMP_V
	var target := atan2(-dir.x, -dir.z)
	turn_left = wrapf(target - rotation.y, -PI, PI) * 0.3
	roll_kick = signf(n.dot(global_basis.x)) * deg_to_rad(7.0)
	fov_kick = maxf(fov_kick, 7.0)
	shake = maxf(shake, 0.1)
	avatar.on_wall(-signf(n.dot(global_basis.x)))
	jumped.emit("wall")
	return hv


func _try_wallrun(hv: Vector3, wish: Vector3) -> void:
	var spd := hv.length()
	if spd < WALLRUN_MIN or wish == Vector3.ZERO:
		return
	var d := hv / spd
	var right := d.cross(Vector3.UP)
	for side: float in [1.0, -1.0]:
		var r := _ray_wall(right * side, capsule.radius + WALLRUN_RAY, [1.0])
		if r.is_empty():
			continue
		var n: Vector3 = r.normal
		n.y = 0.0
		n = n.normalized()
		if last_wall_n != Vector3.ZERO and n.dot(last_wall_n) > 0.9:
			continue
		if absf(d.dot(n)) > 0.8 or wish.dot(n) > 0.3:
			continue
		wallrunning = true
		wall_n = n
		wall_t = 0.0
		air_jumps = MAX_AIR_JUMPS
		velocity.y = clampf(velocity.y, 2.5, 12.0)
		wallrun_started.emit()
		return


func _wallrun_move(hv: Vector3, wish: Vector3, delta: float) -> Vector3:
	wall_t += delta
	var r := _ray_wall(-wall_n, capsule.radius + WALLRUN_RAY + 0.3, [1.0])
	if r.is_empty():
		_end_wallrun()
		return hv
	var n: Vector3 = r.normal
	n.y = 0.0
	wall_n = n.normalized()
	var along := hv - wall_n * hv.dot(wall_n)
	var spd := along.length()
	if spd < 0.5:
		_end_wallrun()
		return hv
	if spd < WALLRUN_SPEED and wish.dot(along) > 0.0:
		spd = minf(spd + WALLRUN_ACCEL * delta, WALLRUN_SPEED)
	if wish.dot(along) < -0.5 * along.length():
		spd = maxf(spd - BRAKE_DECEL * 0.5 * delta, 0.0)
	hv = along.normalized() * spd
	if (wish.dot(wall_n) > 0.5 and wall_t > 0.2) or wall_t > WALLRUN_TIME or spd < WALLRUN_MIN * 0.6:
		_end_wallrun()
		return hv
	var sink := -WALLRUN_SINK * (wall_t / WALLRUN_TIME)
	velocity.y = move_toward(velocity.y, sink, WALLRUN_VACCEL * delta)
	return hv - wall_n * 2.0


func _end_wallrun() -> void:
	wallrunning = false
	last_wall_n = wall_n


func _wallrun_jump(hv: Vector3, wish: Vector3) -> Vector3:
	var n := wall_n
	var along := hv - n * hv.dot(n)
	var spd := maxf(along.length(), WALLRUN_MIN)
	var dir := (along.normalized() * spd + n * WALLRUN_JUMP_OUT).normalized()
	if wish != Vector3.ZERO:
		dir = dir.lerp(wish, 0.25).normalized()
		if dir.dot(n) < 0.15:
			dir = (dir + n * (0.15 - dir.dot(n))).normalized()
	var gain := _bonus(WALLRUN_JUMP_BONUS, spd)
	hv = dir * (spd + gain)
	_end_wallrun()
	velocity.y = WALLRUN_JUMP_V
	roll_kick = -signf(n.dot(global_basis.x)) * deg_to_rad(4.0)
	fov_kick = maxf(fov_kick, 6.0)
	jumped.emit("wallrun")
	return hv


func _ray_wall(dir: Vector3, length: float, heights: Array = [0.6, 1.3]) -> Dictionary:
	var space := get_world_3d().direct_space_state
	for h: float in heights:
		var from := global_position + Vector3.UP * h
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * length, 1, [get_rid()])
		var r := space.intersect_ray(q)
		if not r.is_empty():
			var n: Vector3 = r.normal
			if absf(n.y) < 0.35:
				return r
	return {}


func _nearest_wall() -> Dictionary:
	var best := {}
	var best_d := INF
	for i in 8:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0)
		var r := _ray_wall(d, WALL_RAY)
		if r.is_empty():
			continue
		var p: Vector3 = r.position
		var dist := Vector2(p.x - global_position.x, p.z - global_position.z).length()
		if dist < best_d:
			best_d = dist
			best = r
	return best


func _land(pre: Vector3) -> void:
	var impact := -pre.y
	landed.emit(impact)
	avatar.on_land(impact)
	land_dip = clampf(impact * 0.01, 0.0, 0.35)
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var n := get_floor_normal()
	floor_n = n
	if n.y < 0.985:
		var along := pre - n * pre.dot(n)
		var ah := Vector3(along.x, 0.0, along.z)
		var before := maxf(hv.length(), Vector2(pre.x, pre.z).length())
		if along.y < -0.5 and ah.length() > before + 0.3:
			var gain := ah.length() - before
			hv = ah
			fov_kick = maxf(fov_kick, clampf(gain, 2.0, 10.0))
			if gain > 1.5:
				trick.emit("slope boost", gain)
	shake = maxf(shake, clampf((impact - 18.0) * 0.01, 0.0, 0.2))
	if input_enabled and Input.is_action_pressed("crouch") and hv.length() > SLIDE_MIN:
		hv = _start_slide(hv, Vector3.ZERO)
	velocity.x = hv.x
	velocity.z = hv.z


func _update_shape() -> void:
	var low := sliding or crouched
	if vr:
		var h := 0.62 if low else 0.9
		if capsule.height != h:
			capsule.radius = 0.34
			capsule.height = h
			shape.position.y = h * 0.5
		return
	if not low and capsule.height < STAND_H and _ceiling_blocked():
		low = true
	var h := CROUCH_H if low else STAND_H
	if capsule.height != h:
		capsule.height = h
		shape.position.y = h * 0.5
	eye_target = EYE_CROUCH if low else EYE_STAND


func _ceiling_blocked() -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.5
	var q := PhysicsRayQueryParameters3D.create(from, global_position + Vector3.UP * (STAND_H + 0.05), 1, [get_rid()])
	return not space.intersect_ray(q).is_empty()


func _update_camera(delta: float) -> void:
	if vr:
		avatar.visible = false
		return
	cam_dist = lerpf(cam_dist, cam_target, 1.0 - exp(-10.0 * delta))
	if cam_dist < 0.02:
		cam_dist = 0.0
	var tp := third_person()
	avatar.visible = tp
	if cam_dist <= 0.0:
		cam.position = Vector3.ZERO
		return
	var k := clampf(cam_dist / 1.0, 0.0, 1.0)
	var pivot := head.global_position.lerp(global_position + Vector3.UP * (1.55 + step_smooth), k)
	var off := CAM_OFFSET * clampf(cam_dist / 1.5, 0.0, 1.0) + Vector3(0, 0, cam_dist)
	var to := pivot + head.global_basis * off
	var q := PhysicsRayQueryParameters3D.create(pivot, to + (to - pivot).normalized() * 0.25, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var d: float = maxf(pivot.distance_to(hit.position) - 0.3, 0.0)
		to = pivot + (to - pivot).normalized() * minf(d, pivot.distance_to(to))
	cam.global_position = to


func _animate_avatar(delta: float) -> void:
	if not avatar.visible:
		return
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var want := 0.0
	if avatar.aim < 0.5 and hv.length() > 1.5:
		want = wrapf(atan2(-hv.x, -hv.z) - rotation.y, -PI, PI)
		if absf(want) > 2.4 and not wallrunning and not sliding:
			want = 0.0
	face_yaw = lerp_angle(face_yaw, want, 1.0 - exp(-12.0 * delta))
	avatar.position.y = step_smooth
	avatar.rotation.y = face_yaw
	avatar.look = head.rotation.x
	var side := 0.0
	if wallrunning:
		side = -signf(wall_n.dot(avatar.global_basis.x))
	avatar.animate(delta, {
		"speed": hv.length(), "vy": velocity.y, "vel": velocity, "floor_n": floor_n,
		"on_floor": is_on_floor(), "sliding": sliding, "crouched": crouched, "dashing": dash_t > 0.0,
		"slamming": false, "dead": dead, "wallrun": side, "exclude": [get_rid()], "look_yaw": -face_yaw,
	})


func _process(delta: float) -> void:
	step_smooth = lerpf(step_smooth, 0.0, 1.0 - exp(-8.5 * delta))
	if vr:
		_update_camera(delta)
		_animate_avatar(delta)
		turn_left = 0.0
		fov_kick = 0.0
		shake = maxf(shake - delta, 0.0)
		return
	if input_enabled:
		var lv := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if lv != Vector2.ZERO:
			_turn(lv * lv.length() * PAD_LOOK * pad_sens * delta)
	if absf(turn_left) > 0.0005:
		var step := turn_left * (1.0 - exp(-26.0 * delta))
		rotate_y(step)
		turn_left -= step
	var spd := horizontal_speed()
	fov_kick = lerpf(fov_kick, 0.0, 1.0 - exp(-6.0 * delta))
	var fov_t := base_fov + clampf((spd - RUN_SPEED) * 0.45, 0.0, 32.0) + fov_kick
	cam.fov = lerpf(cam.fov, minf(fov_t, 150.0), 1.0 - exp(-8.0 * delta))
	roll_kick = lerpf(roll_kick, 0.0, 1.0 - exp(-6.0 * delta))
	var roll := roll_kick
	if wallrunning:
		roll -= signf(wall_n.dot(global_basis.x)) * deg_to_rad(11.0)
	if sliding:
		roll += deg_to_rad(-3.0)
	if input_enabled:
		roll -= Input.get_axis("left", "right") * deg_to_rad(1.2)
	if dead:
		roll += 0.6
	cam.rotation.z = lerpf(cam.rotation.z, roll, 1.0 - exp(-10.0 * delta))
	var bob_target := 0.0
	if is_on_floor() and not sliding and spd > 1.0:
		bob_t += delta * minf(spd, 20.0) * 0.85
		bob_target = sin(bob_t) * 0.035 * clampf(spd / RUN_SPEED, 0.0, 1.0)
	bob = lerpf(bob, bob_target, 1.0 - exp(-14.0 * delta))
	eye = lerpf(eye, eye_target if not dead else 0.35, 1.0 - exp(-(14.0 if not dead else 4.0) * delta))
	land_dip = lerpf(land_dip, 0.0, 1.0 - exp(-9.0 * delta))
	head.position.y = eye - land_dip + bob + step_smooth
	_update_camera(delta)
	_animate_avatar(delta)
	shake = maxf(shake - delta, 0.0)
	cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.15
	cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.15
