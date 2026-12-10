extends Node

const Gun := preload("res://gun.gd")

const BIND := {
	"jump": ["r", "ax_button"], "dash": ["r", "by_button"], "crouch": ["l", "grip"],
	"swap": ["l", "ax_button"], "umod": ["l", "by_button"],
	"shoot": ["r", "trigger"], "alt": ["r", "grip"], "hook": ["l", "trigger"],
	"coin": ["r", "primary_click"], "pause": ["l", "menu_button"], "item": ["l", "primary_click"],
}
const PANEL := Vector2(1.6, 0.9)
const TURN := 2.6
const G_HIST := 8
const G_MIN_R := 0.065
const G_PREC := 0.995
const G_SLIDE := 0.03
const G_MAX_ARM := 1.5
const G_UNSTICK := 1.0
const G_VEL_LIMIT := 0.28
const G_JUMP_MULT := 1.8
const G_MAX_JUMP := 16.5
const GORILLA_EYE := 0.68
const GORILLA_SLIDE := 0.45
const G_MASK := 1 | 16

var main: Node
var origin: XROrigin3D
var cam: XRCamera3D
var left: XRController3D
var right: XRController3D
var hand_l: Node3D
var hand_r: Node3D
var sphere: SphereShape3D
var ui: SubViewport
var panel: MeshInstance3D
var laser: MeshInstance3D
var held := {}
var trig_was := false
var scroll_t := 0.0
var was_menu := false
var mirror: SubViewport
var mirror_cam: Camera3D
var hud_yaw := 0.0
var base_head_y := 0.0
var gorilla_on := true
var g_init := false
var g_hist: Array[Vector3] = []
var g_idx := 0
var g_avg := Vector3.ZERO
var g_last_pos := Vector3.ZERO
var last_l := Vector3.ZERO
var last_r := Vector3.ZERO
var last_head := Vector3.ZERO
var g_was_l := false
var g_was_r := false
var g_skip_t := 0.0
var rel_hist_l: Array[Vector3] = []
var rel_hist_r: Array[Vector3] = []
var rel_dt: Array[float] = []
var rel_idx := 0
var punch_ready := false
var punch_cd_l := 0.0
var punch_cd_r := 0.0
var last_usec := 0
var hz_synced := false


func setup() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100
	var p: CharacterBody3D = main.player
	p.vr = true
	origin = XROrigin3D.new()
	origin.process_mode = Node.PROCESS_MODE_ALWAYS
	p.add_child(origin)
	cam = XRCamera3D.new()
	cam.near = 0.05
	cam.far = 2500.0
	origin.add_child(cam)
	left = XRController3D.new()
	left.tracker = &"left_hand"
	left.pose = &"aim"
	origin.add_child(left)
	right = XRController3D.new()
	right.tracker = &"right_hand"
	right.pose = &"aim"
	origin.add_child(right)
	cam.current = true
	p.cam = cam
	hand_l = Gun.hand_model(4, true)
	hand_l.position = Vector3(0.0, -0.02, 0.05)
	left.add_child(hand_l)
	hand_r = Gun.hand_model(4, false)
	hand_r.position = Vector3(0.0, -0.02, 0.05)
	hand_r.visible = false
	right.add_child(hand_r)
	var gun: Node3D = main.gun
	gun.touch_mode = true
	gun.aim_node = right
	gun.hook_node = left
	gun.vr_hand_r = hand_r
	gun.vm_base = Vector3(0.0, 0.02, 0.06)
	gun.vm.reparent(right, false)
	gun.grav_vm.reparent(right, false)
	gun.grav_vm.queue_free()
	gun.grav_vm = Gun.grav_model(4, true)
	gun.grav_vm.position = gun.vm_base
	gun.grav_vm.visible = false
	right.add_child(gun.grav_vm)
	gun.grav_vm_muzzle = gun.grav_vm.get_node("muzzle")
	gun.apply_skin(main.skins.current())
	gun.leg.scale = Vector3.ZERO
	gun.leg_l.scale = Vector3.ZERO
	sphere = SphereShape3D.new()
	sphere.radius = G_MIN_R
	g_hist.resize(G_HIST)
	for i in G_HIST:
		g_hist[i] = Vector3.ZERO
	rel_hist_l.resize(4)
	rel_hist_r.resize(4)
	rel_dt.resize(4)
	for i in 4:
		rel_hist_l[i] = Vector3.ZERO
		rel_hist_r[i] = Vector3.ZERO
		rel_dt[i] = 0.014
	p.jumped.connect(func(_k: String) -> void: g_skip_t = maxf(g_skip_t, 0.16))
	p.padded.connect(func(_k: String) -> void: g_skip_t = maxf(g_skip_t, 0.2))
	gun.shot.connect(func(alt: bool) -> void: _haptic(right, 0.85 if alt else 0.4, 0.08 if alt else 0.04))
	gun.parried.connect(func(_w: String) -> void:
		_haptic(left, 1.0, 0.12)
		_haptic(right, 1.0, 0.12))
	p.hooked.connect(func() -> void: _haptic(left if bool(p.hooks[0].on) else right, 0.55, 0.06))
	p.dual_hooked.connect(func() -> void:
		_haptic(left, 0.9, 0.1)
		_haptic(right, 0.9, 0.1))
	main.view.use_xr = true
	ui = SubViewport.new()
	ui.size = Vector2i(1280, 720)
	ui.msaa_2d = Viewport.MSAA_DISABLED
	ui.transparent_bg = true
	ui.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	main.add_child(ui)
	for n: Node in [main.hud, main.menu, main.title, main.umod, main.perks.layer]:
		n.reparent(ui)
	main.hud.bubbles.visible = false
	panel = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = PANEL
	panel.mesh = q
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_texture = ui.get_texture()
	pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	pm.cull_mode = BaseMaterial3D.CULL_DISABLED
	pm.no_depth_test = true
	pm.render_priority = 10
	panel.material_override = pm
	origin.add_child(panel)
	main.hud.dot.visible = false
	laser = MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.006, 0.006, 1.0)
	laser.mesh = lb
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(0.5, 0.95, 1.0)
	lm.no_depth_test = true
	lm.render_priority = 11
	laser.material_override = lm
	laser.visible = false
	main.scene.add_child(laser)
	panel.layers = 1 << 19
	laser.layers = 1 << 19
	if main.screen != null:
		mirror = SubViewport.new()
		mirror.size = Vector2i(1280, 720)
		mirror.world_3d = main.view.find_world_3d()
		mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		mirror.process_mode = Node.PROCESS_MODE_ALWAYS
		main.add_child(mirror)
		mirror_cam = Camera3D.new()
		mirror_cam.fov = 85.0
		mirror_cam.near = 0.05
		mirror_cam.far = 2500.0
		mirror_cam.cull_mask = 0xFFFFF & ~(1 << 19)
		mirror.add_child(mirror_cam)
		mirror_cam.current = true
		main.screen.texture = mirror.get_texture()
		var overlay := TextureRect.new()
		overlay.texture = ui.get_texture()
		overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		overlay.stretch_mode = TextureRect.STRETCH_SCALE
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		main.screen.get_parent().add_child(overlay)


func _haptic(hand: XRController3D, amp: float, dur: float) -> void:
	if hand != null:
		hand.trigger_haptic_pulse("haptic", 120.0, amp, dur, 0.0)


func reset_followers() -> void:
	base_head_y = 0.0
	g_init = false
	g_avg = Vector3.ZERO
	g_was_l = false
	g_was_r = false
	g_skip_t = 0.0
	punch_ready = false
	main.player.gorilla_grip = false
	for i in G_HIST:
		g_hist[i] = Vector3.ZERO
	if hand_l:
		hand_l.position = Vector3(0.0, -0.02, 0.05)
	if hand_r:
		hand_r.position = Vector3(0.0, -0.02, 0.05)


func _menu() -> bool:
	return main.mode == "title" or main.menu.box.visible or main.umod.opened or main.perks.open


func _btn(hand: XRController3D, input: String) -> bool:
	if input == "trigger" or input == "grip":
		return hand.get_float(input) > 0.6
	return hand.is_button_pressed(input)


func _send(action: String, on: bool) -> void:
	if bool(held.get(action, false)) == on:
		return
	held[action] = on
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = on
	Input.parse_input_event(ev)


func _axis(action: String, v: float) -> void:
	if v > 0.15:
		Input.action_press(action, v)
	else:
		Input.action_release(action)


func _hand_target(ctrl: XRController3D) -> Vector3:
	var h := cam.global_position
	var pos := ctrl.global_position
	var diff := pos - h
	if diff.length() > G_MAX_ARM:
		return h + diff.normalized() * G_MAX_ARM
	return pos


func _cast_sphere(space: PhysicsDirectSpaceState3D, start: Vector3, radius: float, motion: Vector3, prec: float) -> Dictionary:
	var dist := motion.length()
	if dist < 0.00001:
		return {"hit": false, "pos": start, "normal": Vector3.UP}
	var dir := motion / dist
	var ex := [main.player.get_rid()]
	sphere.radius = radius * prec
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = sphere
	params.transform = Transform3D(Basis.IDENTITY, start)
	params.motion = dir * (dist + radius * (1.0 - prec))
	params.collision_mask = G_MASK
	params.exclude = ex
	var cast := space.cast_motion(params)
	if cast[0] < 1.0:
		var hit_pos := start + params.motion * cast[1]
		params.transform = Transform3D(Basis.IDENTITY, hit_pos)
		params.motion = Vector3.ZERO
		var rest := space.get_rest_info(params)
		var norm: Vector3 = rest.normal if not rest.is_empty() else -dir
		var pt: Vector3 = rest.point if not rest.is_empty() else (start + params.motion * cast[0] - norm * radius)
		var final_pos := pt + norm * radius
		var step := final_pos - start
		var step_len := step.length()
		if step_len > 0.0001:
			var sdir := step / step_len
			sphere.radius = radius * prec * prec
			var p2 := PhysicsShapeQueryParameters3D.new()
			p2.shape = sphere
			p2.transform = Transform3D(Basis.IDENTITY, start)
			p2.motion = sdir * (step_len + radius * (1.0 - prec * prec))
			p2.collision_mask = G_MASK
			p2.exclude = ex
			var c2 := space.cast_motion(p2)
			if c2[0] < 1.0:
				var d2 := maxf(0.0, c2[0] * p2.motion.length() - radius * (1.0 - prec * prec))
				final_pos = start + sdir * d2
			else:
				var rq := PhysicsRayQueryParameters3D.create(start, start + sdir * (step_len + radius * prec * prec * 0.999), G_MASK, ex)
				if not space.intersect_ray(rq).is_empty():
					final_pos = start
		return {"hit": true, "pos": final_pos, "normal": norm}
	var rq2 := PhysicsRayQueryParameters3D.create(start, start + dir * (dist + radius * prec * 0.999), G_MASK, ex)
	var r2 := space.intersect_ray(rq2)
	if not r2.is_empty():
		return {"hit": true, "pos": start, "normal": r2.normal}
	return {"hit": false, "pos": Vector3.ZERO, "normal": Vector3.UP}


func _iter_cast(space: PhysicsDirectSpaceState3D, start: Vector3, radius: float, motion: Vector3, prec: float, single: bool) -> Dictionary:
	var dist := motion.length()
	if dist < 0.00001:
		return {"hit": false, "pos": start}
	var res := _cast_sphere(space, start, radius * prec, motion, prec)
	if res.hit:
		var first_pos: Vector3 = res.pos
		var norm: Vector3 = res.normal
		var slip := 0.001 if single else G_SLIDE
		var rem := start + motion - first_pos
		var proj := (rem - norm * rem.dot(norm)) * slip
		var r2 := _cast_sphere(space, first_pos, radius, proj, prec * prec)
		if r2.hit:
			return {"hit": true, "pos": r2.pos}
		var mid := first_pos + proj
		var r3 := _cast_sphere(space, mid, radius, start + motion - mid, prec * prec * prec)
		if r3.hit:
			return {"hit": true, "pos": r3.pos}
		return {"hit": true, "pos": first_pos}
	var dir := motion / dist
	var r4 := _cast_sphere(space, start, radius * prec * 0.66, dir * (dist + radius * prec * 0.34), prec * 0.66)
	if r4.hit:
		return {"hit": true, "pos": start}
	return {"hit": false, "pos": Vector3.ZERO}


func _gorilla(delta: float) -> void:
	var p: CharacterBody3D = main.player
	p.gorilla_mode = gorilla_on
	g_skip_t = maxf(g_skip_t - delta, 0.0)
	if not gorilla_on or p.dash_t > 0.0 or p.hook_on or g_skip_t > 0.0:
		p.gorilla_grip = false
		g_init = false
		g_was_l = false
		g_was_r = false
		if hand_l:
			hand_l.position = Vector3(0.0, -0.02, 0.05)
		if hand_r:
			hand_r.position = Vector3(0.0, -0.02, 0.05)
		return
	if not g_init:
		last_l = _hand_target(left)
		last_r = _hand_target(right)
		last_head = cam.global_position
		g_last_pos = p.global_position
		g_avg = Vector3.ZERO
		for i in G_HIST:
			g_hist[i] = Vector3.ZERO
		g_init = true
		return
	var space := p.get_world_3d().direct_space_state
	var col_l := false
	var col_r := false
	var first_l := Vector3.ZERO
	var first_r := Vector3.ZERO
	var grav_push := Vector3.DOWN * 2.0 * 9.8 * delta * delta
	var cur_l := _hand_target(left)
	var r_l := _iter_cast(space, last_l, G_MIN_R, cur_l - last_l + grav_push, G_PREC, true)
	if r_l.hit:
		first_l = (last_l - cur_l) if g_was_l else ((r_l.pos as Vector3) - cur_l)
		p.velocity = Vector3.ZERO
		col_l = true
	var cur_r := _hand_target(right)
	var r_r := _iter_cast(space, last_r, G_MIN_R, cur_r - last_r + grav_push, G_PREC, true)
	if r_r.hit:
		first_r = (last_r - cur_r) if g_was_r else ((r_r.pos as Vector3) - cur_r)
		p.velocity = Vector3.ZERO
		col_r = true
	var rigid_move := Vector3.ZERO
	var both := (col_l or g_was_l) and (col_r or g_was_r)
	if both:
		rigid_move = (first_l + first_r) * 0.5
	else:
		rigid_move = first_l + first_r
	rigid_move = rigid_move.limit_length(0.5)
	if rigid_move.length_squared() > 0.0000001:
		p.move_and_collide(rigid_move)
	last_head = cam.global_position
	var single := not both
	cur_l = _hand_target(left)
	var f_l := _iter_cast(space, last_l, G_MIN_R, cur_l - last_l, G_PREC, single)
	if f_l.hit:
		last_l = f_l.pos
		col_l = true
	else:
		last_l = cur_l
	cur_r = _hand_target(right)
	var f_r := _iter_cast(space, last_r, G_MIN_R, cur_r - last_r, G_PREC, single)
	if f_r.hit:
		last_r = f_r.pos
		col_r = true
	else:
		last_r = cur_r
	if col_l and not g_was_l:
		_haptic(left, 0.35, 0.04)
	if col_r and not g_was_r:
		_haptic(right, 0.35, 0.04)
	g_idx = (g_idx + 1) % G_HIST
	var cur_vel := (p.global_position - g_last_pos) / delta
	g_avg += (cur_vel - g_hist[g_idx]) / float(G_HIST)
	g_hist[g_idx] = cur_vel
	g_last_pos = p.global_position
	if col_l or col_r:
		p.gorilla_grip = true
		p.velocity = Vector3.ZERO
		p.air_jumps = p.MAX_AIR_JUMPS
	elif g_was_l or g_was_r:
		p.gorilla_grip = false
		var v := g_avg
		if cur_vel.length() > v.length() and cur_vel.length() < G_MAX_JUMP:
			v = v.lerp(cur_vel, 0.35)
		if v.length() > G_VEL_LIMIT:
			var launch := (v * G_JUMP_MULT).limit_length(G_MAX_JUMP)
			var hspd := Vector2(launch.x, launch.z).length()
			if hspd > 2.0 and launch.y < 2.2:
				launch.y = maxf(launch.y, minf(hspd * 0.2, 2.2))
			p.velocity = Vector3.ZERO
			p.impulse = launch
			g_skip_t = 0.025
	else:
		p.gorilla_grip = false
	if col_l and cur_l.distance_to(last_l) > G_UNSTICK:
		var hc := cur_l - cam.global_position
		if hc.length() > G_MIN_R:
			var u := _cast_sphere(space, cam.global_position, G_MIN_R * G_PREC, hc.normalized() * (hc.length() - G_MIN_R), G_PREC)
			if not u.hit:
				last_l = cur_l
				col_l = false
	if col_r and cur_r.distance_to(last_r) > G_UNSTICK:
		var hc := cur_r - cam.global_position
		if hc.length() > G_MIN_R:
			var u := _cast_sphere(space, cam.global_position, G_MIN_R * G_PREC, hc.normalized() * (hc.length() - G_MIN_R), G_PREC)
			if not u.hit:
				last_r = cur_r
				col_r = false
	if hand_l:
		hand_l.global_position = last_l
	if hand_r and main.gun.tool == "hand":
		hand_r.global_position = last_r
	g_was_l = col_l
	g_was_r = col_r


func _punches(delta: float) -> void:
	punch_cd_l -= delta
	punch_cd_r -= delta
	var hb := Basis(Vector3.UP, cam.rotation.y)
	var hb_inv := hb.inverse()
	var rl := hb_inv * (left.position - cam.position)
	var rr := hb_inv * (right.position - cam.position)
	if not punch_ready:
		for i in 4:
			rel_hist_l[i] = rl
			rel_hist_r[i] = rr
			rel_dt[i] = delta
		rel_idx = 0
		punch_ready = true
		return
	var oldest := rel_idx
	var disp_l := rl - rel_hist_l[oldest]
	var disp_r := rr - rel_hist_r[oldest]
	var t_sum := 0.0
	for i in 4:
		t_sum += rel_dt[i]
	rel_hist_l[rel_idx] = rl
	rel_hist_r[rel_idx] = rr
	rel_dt[rel_idx] = delta
	rel_idx = (rel_idx + 1) % 4
	if t_sum < 0.005:
		return
	var spd_l := disp_l.length() / t_sum
	var spd_r := disp_r.length() / t_sum
	var gun: Node3D = main.gun
	if punch_cd_l <= 0.0 and not g_was_l and disp_l.length() > 0.14 and spd_l > 2.8 and spd_l < 22.0:
		var wv := origin.global_basis * (hb * (disp_l / t_sum))
		if gun.punch(left.global_position, wv, 0):
			punch_cd_l = 0.3
			_haptic(left, 0.9, 0.09)
	if punch_cd_r <= 0.0 and not g_was_r and disp_r.length() > 0.14 and spd_r > 2.8 and spd_r < 22.0:
		var wv := origin.global_basis * (hb * (disp_r / t_sum))
		if gun.punch(right.global_position, wv, 1):
			punch_cd_r = 0.3
			_haptic(right, 0.9, 0.09)


func _turn(rad: float) -> void:
	var p: CharacterBody3D = main.player
	p.rotation = Vector3(0.0, wrapf(p.rotation.y + rad, -PI, PI), 0.0)
	var rot := Basis(Vector3.UP, rad)
	g_avg = rot * g_avg
	for i in G_HIST:
		g_hist[i] = rot * g_hist[i]
	last_l = _hand_target(left)
	last_r = _hand_target(right)
	last_head = cam.global_position
	g_last_pos = p.global_position


func _process(delta: float) -> void:
	if not hz_synced:
		var xri := XRServer.find_interface("OpenXR") as OpenXRInterface
		if xri != null:
			var rate := xri.display_refresh_rate
			if rate >= 60.0:
				Engine.physics_ticks_per_second = roundi(rate)
				hz_synced = true
	var now_us := Time.get_ticks_usec()
	var real_dt := clampf((now_us - last_usec) / 1000000.0, 0.004, 0.05) if last_usec > 0 else clampf(delta, 0.004, 0.05)
	last_usec = now_us
	if mirror_cam != null:
		var ct := cam.global_transform
		var k := 1.0 - exp(-14.0 * real_dt)
		mirror_cam.global_transform = Transform3D(mirror_cam.global_basis.slerp(ct.basis.orthonormalized(), k), ct.origin)
	var menu := _menu()
	var mv := Vector2.ZERO if (menu or gorilla_on) else left.get_vector2("primary")
	_axis("right", mv.x)
	_axis("left", -mv.x)
	_axis("forward", mv.y)
	_axis("back", -mv.y)
	var t := right.get_vector2("primary")
	if not menu and absf(t.x) > 0.25 and not get_tree().paused:
		_turn(-t.x * TURN * real_dt)
	_center()
	_height(real_dt)
	if get_tree().paused or menu or main.player.dead or not main.player.input_enabled:
		main.player.gorilla_grip = false
		main.player.gorilla_mode = gorilla_on
		g_init = false
		g_was_l = false
		g_was_r = false
		punch_ready = false
		if hand_l:
			hand_l.position = Vector3(0.0, -0.02, 0.05)
		if hand_r:
			hand_r.position = Vector3(0.0, -0.02, 0.05)
	else:
		_gorilla(real_dt)
		_punches(real_dt)
	for action: String in BIND:
		var b: Array = BIND[action]
		var on := _btn(left if b[0] == "l" else right, b[1])
		if menu and action != "pause":
			on = false
		_send(action, on)
	_place(real_dt, menu)
	if menu:
		_pointer(real_dt)
	else:
		laser.visible = false
		trig_was = right.get_float("trigger") > 0.6
	was_menu = menu


func _center() -> void:
	if get_tree().paused:
		return
	var p: CharacterBody3D = main.player
	var off := cam.global_position - p.global_position
	off.y = 0.0
	if off.length() < 0.02:
		return
	var before := p.global_position
	if off.length() < 1.5:
		p.move_and_collide(off)
	var moved := p.global_position - before
	var cp := cam.position
	origin.position.x = -cp.x
	origin.position.z = -cp.z
	if moved.length_squared() > 0.000001:
		g_last_pos += moved


func _height(delta: float) -> void:
	var cy := cam.position.y
	if cy > 0.2:
		if base_head_y <= 0.0:
			base_head_y = cy
			g_init = false
		elif cy > base_head_y:
			base_head_y = lerpf(base_head_y, cy, 1.0 - exp(-6.0 * delta))
	var p: CharacterBody3D = main.player
	var low: bool = p.sliding or p.crouched
	var want := 0.0
	if gorilla_on and base_head_y > 0.2:
		want = (GORILLA_SLIDE if low else GORILLA_EYE) - base_head_y
		if cy + want < 0.3:
			want = 0.3 - cy
	elif low:
		want = -0.55
	origin.position.y = want


func _place(delta: float, menu: bool) -> void:
	var f := -cam.transform.basis.z
	f.y = 0.0
	if f.length() < 0.1:
		f = Vector3.FORWARD
	var yaw := atan2(-f.x, -f.z)
	var eye := cam.transform.origin
	if menu:
		if not was_menu:
			hud_yaw = yaw
			_face(eye + Vector3(-sin(yaw), 0.0, -cos(yaw)) * 1.7, eye)
		return
	hud_yaw = lerp_angle(hud_yaw, yaw, 1.0 - exp(-10.0 * delta))
	_face(eye + Vector3(-sin(hud_yaw), 0.0, -cos(hud_yaw)) * 1.35 + Vector3.DOWN * 0.42, eye)


func _face(at: Vector3, eye: Vector3) -> void:
	var back := (eye - at)
	if back.length() < 0.01:
		return
	panel.transform = Transform3D(Basis.looking_at(-back.normalized(), Vector3.UP), at)


func _pointer(delta: float) -> void:
	var o := right.global_position
	var d := -right.global_basis.z
	var n := panel.global_basis.z
	var den := d.dot(n)
	laser.visible = true
	var length := 3.0
	var inside := false
	var px := Vector2.ZERO
	if absf(den) > 0.0001:
		var tt := (panel.global_position - o).dot(n) / den
		if tt > 0.0:
			var hit := o + d * tt
			var local := panel.global_transform.affine_inverse() * hit
			var uv := Vector2(local.x / PANEL.x + 0.5, 0.5 - local.y / PANEL.y)
			if uv.x >= 0.0 and uv.x <= 1.0 and uv.y >= 0.0 and uv.y <= 1.0:
				inside = true
				length = tt
				px = uv * Vector2(ui.size)
	var lb := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)
	laser.global_transform = Transform3D(Basis(lb.x, lb.y, lb.z * length), o + d * length * 0.5)
	var trig := right.get_float("trigger") > 0.6
	if inside:
		var mm := InputEventMouseMotion.new()
		mm.position = px
		mm.global_position = px
		ui.push_input(mm)
		if trig != trig_was:
			var mb := InputEventMouseButton.new()
			mb.position = px
			mb.global_position = px
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = trig
			ui.push_input(mb)
		scroll_t -= delta
		var sy := right.get_vector2("primary").y
		if absf(sy) > 0.5 and scroll_t <= 0.0:
			scroll_t = 0.12
			for pressed: bool in [true, false]:
				var wb := InputEventMouseButton.new()
				wb.position = px
				wb.global_position = px
				wb.button_index = MOUSE_BUTTON_WHEEL_UP if sy > 0.0 else MOUSE_BUTTON_WHEEL_DOWN
				wb.pressed = pressed
				ui.push_input(wb)
	trig_was = trig
