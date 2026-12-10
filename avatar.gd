extends Node3D

const Look := preload("res://look.gd")
const S := 0.36
const SMOOTH := 22.0

var skin_color := Color(0.035, 0.032, 0.035)
var shirt_color := Color(0.035, 0.032, 0.035)
var pants_color := Color(0.035, 0.032, 0.035)
var eye_color := Color(0.9, 0.88, 0.8)
var eye_glow := 0.5
var angry := false
var ik_enabled := false
var look := 0.0
var aim := 0.0
var punch := 0.0
var kick := 0.0
var windup := 0.0
var wind_cur := 0.0
var style := ""
var head_scale := 1.0
var meshes: Array[MeshInstance3D] = []

var body: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D

var cur := {}
var phase := 0.0
var t := 0.0
var air_t := 9.0
var wall_t := 9.0
var wall_side := 0.0
var land := 0.0
var _flash := 0.0

var prev_vel := Vector3.ZERO
var prev_yaw := 0.0
var phys_ready := false
var lean_p := Vector2.ZERO
var lean_v := Vector2.ZERO
var head_p := Vector2.ZERO
var head_v := Vector2.ZERO
var land_p := 0.0
var land_v := 0.0
var pelvis_ik := 0.0
var ik_w := 0.0
var foot_y_l := 0.0
var foot_y_r := 0.0
var foot_init := false

static var _mesh_cache := {}


func _ready() -> void:
	phase = randf() * TAU
	body = _pivot(self, Vector3(0, 2.0 * S, 0))
	leg_l = _pivot(body, Vector3(-0.5 * S, 0, 0))
	_part(leg_l, Vector3(0, -S, 0), Vector3(S, 2.0 * S, S), pants_color)
	leg_r = _pivot(body, Vector3(0.5 * S, 0, 0))
	_part(leg_r, Vector3(0, -S, 0), Vector3(S, 2.0 * S, S), pants_color)
	torso = _pivot(body, Vector3.ZERO)
	_part(torso, Vector3(0, S, 0), Vector3(2.0 * S, 2.0 * S, S), shirt_color)
	head = _pivot(torso, Vector3(0, 2.0 * S, 0))
	head.scale = Vector3.ONE * head_scale
	_part(head, Vector3(0, 0.6 * S, 0), Vector3(1.2 * S, 1.2 * S, 1.2 * S), skin_color, 0.4 * S)
	arm_l = _pivot(torso, Vector3(-1.5 * S, 1.75 * S, 0))
	_part(arm_l, Vector3(0, -0.75 * S, 0), Vector3(S, 2.0 * S, S), skin_color)
	arm_r = _pivot(torso, Vector3(1.5 * S, 1.75 * S, 0))
	_part(arm_r, Vector3(0, -0.75 * S, 0), Vector3(S, 2.0 * S, S), skin_color)
	var z := -0.6 * S - 0.004
	for sx: float in [-0.2, 0.2]:
		var eye := _part(head, Vector3(sx * S, 0.7 * S, z), Vector3(0.1 * S, 0.16 * S, 0.01), eye_color)
		Look.param(eye, "glow", eye_glow)
		if angry:
			eye.rotation.z = signf(sx) * 0.5
			var brow := _part(head, Vector3(sx * S, 0.9 * S, z), Vector3(0.3 * S, 0.07 * S, 0.01), Color(0.05, 0.03, 0.03))
			brow.rotation.z = signf(sx) * 0.45
	if angry:
		_part(head, Vector3(0, 0.3 * S, z), Vector3(0.4 * S, 0.07 * S, 0.01), Color(0.05, 0.03, 0.03))


func attach_gun(model: Node3D) -> void:
	model.position = Vector3(0, -1.75 * S, -0.04)
	model.rotation = Vector3(-PI * 0.5, 0, 0)
	arm_r.add_child(model)


func reset_phys() -> void:
	phys_ready = false
	foot_init = false
	lean_p = Vector2.ZERO
	lean_v = Vector2.ZERO
	head_p = Vector2.ZERO
	head_v = Vector2.ZERO
	land_p = 0.0
	land_v = 0.0
	pelvis_ik = 0.0
	ik_w = 0.0
	if leg_l:
		leg_l.position = Vector3(-0.5 * S, 0.0, 0.0)
	if leg_r:
		leg_r.position = Vector3(0.5 * S, 0.0, 0.0)


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _part(parent: Node3D, center: Vector3, size: Vector3, color: Color, radius := 0.22 * S) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if size.z < 0.02:
		var bm := BoxMesh.new()
		bm.size = size
		mi.mesh = bm
	else:
		mi.mesh = rounded_box(size, radius)
	mi.material_override = Look.flat()
	mi.layers = 4
	mi.position = center
	parent.add_child(mi)
	Look.paint(mi, color)
	if size.z >= 0.02 and minf(size.x, minf(size.y, size.z)) > 0.25 * S:
		Look.param(mi, "lowpoly", 0.06)
	mi.set_meta("tint", color)
	meshes.append(mi)
	return mi


static func rounded_box(size: Vector3, radius: float) -> ArrayMesh:
	var key := "%s|%s" % [size, radius]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var bm := BoxMesh.new()
	bm.size = size
	bm.subdivide_width = 3
	bm.subdivide_height = 3
	bm.subdivide_depth = 3
	var arr := bm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var inner := (size * 0.5 - Vector3.ONE * radius).max(Vector3.ZERO)
	for i in verts.size():
		var v := verts[i]
		var c := v.clamp(-inner, inner)
		var d := v - c
		if d.length() > 0.00001:
			var n := d.normalized()
			verts[i] = c + n * radius
			norms[i] = n
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mesh_cache[key] = m
	return m


func set_hero(v: float) -> void:
	for m in meshes:
		Look.param(m, "hero", v)


func set_flash(v: float) -> void:
	if absf(v - _flash) < 0.02 and v > 0.0:
		return
	_flash = v
	for m in meshes:
		Look.param(m, "flash", v)


func pieces() -> Array:
	var out := []
	for m in meshes:
		if (m.mesh is BoxMesh) and (m.mesh as BoxMesh).size.z < 0.02:
			continue
		out.append({"mesh": m.mesh, "xf": m.global_transform, "tint": m.get_meta("tint")})
	return out


func on_air_jump() -> void:
	air_t = 0.0
	if ik_enabled:
		land_v += 3.2


func on_wall(side: float) -> void:
	wall_t = 0.0
	wall_side = side


func on_land(impact: float) -> void:
	land = maxf(land, clampf(impact * 0.008, 0.0, 0.25))
	if ik_enabled:
		land_v -= clampf(impact * 0.16, 0.5, 4.5)


func animate(delta: float, st: Dictionary) -> void:
	var dt := clampf(delta, 0.0005, 0.05)
	t += dt
	air_t += dt
	wall_t += dt
	land = lerpf(land, 0.0, 1.0 - exp(-10.0 * dt))
	punch = maxf(punch - dt * 3.0, 0.0)
	kick = maxf(kick - dt * 4.0, 0.0)
	var tg := {
		"pos": Vector3.ZERO, "body": Vector3.ZERO, "torso": Vector3.ZERO, "head": Vector3.ZERO,
		"arm_l": Vector3.ZERO, "arm_r": Vector3.ZERO, "leg_l": Vector3.ZERO, "leg_r": Vector3.ZERO,
	}
	_auto(tg, dt, st)
	if ik_enabled:
		_physics_motion(tg, dt, st)
	if aim > 0.01:
		tg.arm_r = (tg.arm_r as Vector3).lerp(Vector3(1.57 + clampf(look, -1.2, 1.2), 0.0, 0.08), aim)
		tg.torso = (tg.torso as Vector3).lerp(Vector3(0.0, 0.25, 0.0), aim * 0.6)
	if punch > 0.0:
		var p := sin(punch * PI)
		tg.arm_r = (tg.arm_r as Vector3).lerp(Vector3(1.7, 0.0, 0.1), p)
		tg.arm_l = (tg.arm_l as Vector3).lerp(Vector3(1.4, 0.0, -0.1), p * 0.6)
		tg.torso += Vector3(-0.2 * p, -0.35 * p, 0.0)
	wind_cur = lerpf(wind_cur, windup, 1.0 - exp(-14.0 * dt))
	if wind_cur > 0.01:
		tg.arm_r = (tg.arm_r as Vector3).lerp(Vector3(-0.9, 0.0, 0.7), wind_cur)
		tg.arm_l = (tg.arm_l as Vector3).lerp(Vector3(0.9, 0.0, -0.3), wind_cur)
		tg.torso += Vector3(0.1, 0.55, 0.0) * wind_cur
		tg.body += Vector3(-0.12, 0.0, 0.0) * wind_cur
	if kick > 0.0:
		var p := sin(kick * PI)
		tg.leg_r = (tg.leg_r as Vector3).lerp(Vector3(1.9, 0.0, 0.0), p)
		tg.leg_l = (tg.leg_l as Vector3).lerp(Vector3(-0.3, 0.0, 0.0), p)
		tg.torso += Vector3(0.35 * p, 0.0, 0.0)
		tg.arm_l = (tg.arm_l as Vector3).lerp(Vector3(-0.6, 0.0, -0.9), p)
	var k := 1.0 - exp(-SMOOTH * dt)
	for key: String in tg:
		cur[key] = (cur.get(key, tg[key]) as Vector3).lerp(tg[key], k)
	body.position = Vector3(0, 2.0 * S, 0) + (cur.pos as Vector3)
	body.rotation = cur.body
	torso.rotation = cur.torso
	head.rotation = cur.head
	arm_l.rotation = cur.arm_l
	arm_r.rotation = cur.arm_r
	leg_l.position = Vector3(-0.5 * S, 0.0, 0.0)
	leg_r.position = Vector3(0.5 * S, 0.0, 0.0)
	leg_l.rotation = cur.leg_l
	leg_r.rotation = cur.leg_r
	if ik_enabled:
		_solve_r6_ik(dt, st)


func _physics_motion(tg: Dictionary, dt: float, st: Dictionary) -> void:
	var vel: Vector3 = st.get("vel", Vector3.ZERO)
	var yaw := global_rotation.y
	if not phys_ready:
		prev_vel = vel
		prev_yaw = yaw
		phys_ready = true
	var acc := (vel - prev_vel) / dt
	var dyaw := wrapf(yaw - prev_yaw, -PI, PI) / dt
	prev_vel = vel
	prev_yaw = yaw
	var loc_acc := global_basis.inverse() * acc
	var loc_vel := global_basis.inverse() * vel
	var fwd_spd := -loc_vel.z
	var bank_t := clampf(-dyaw * clampf(fwd_spd / 12.0, 0.0, 1.4) * 0.16 - loc_acc.x * 0.012, -0.45, 0.45)
	var pitch_t := clampf(loc_acc.z * 0.013 - clampf(fwd_spd, 0.0, 35.0) * 0.008, -0.4, 0.34)
	var fn: Vector3 = st.get("floor_n", Vector3.UP)
	if st.on_floor and fn.y > 0.5 and not st.sliding:
		var lfn := global_basis.inverse() * fn
		pitch_t += clampf(lfn.z * 0.45, -0.25, 0.25)
		bank_t += clampf(-lfn.x * 0.35, -0.22, 0.22)
	if st.get("dead", false):
		bank_t = 0.0
		pitch_t = 0.0
	var lean_target := Vector2(pitch_t, bank_t)
	lean_v += (lean_target - lean_p) * 110.0 * dt
	lean_v *= exp(-12.0 * dt)
	lean_p += lean_v * dt
	var head_target := Vector2(clampf(-loc_acc.z * 0.015 + clampf(vel.y, -18.0, 18.0) * 0.015, -0.35, 0.35), clampf(dyaw * 0.08 + loc_acc.x * 0.014, -0.42, 0.42))
	head_v += (head_target - head_p) * 140.0 * dt
	head_v *= exp(-10.5 * dt)
	head_p += head_v * dt
	land_v += (-land_p) * 150.0 * dt
	land_v *= exp(-11.5 * dt)
	land_p = clampf(land_p + land_v * dt, -0.28, 0.16)
	var look_yaw: float = clampf(float(st.get("look_yaw", 0.0)), -0.95, 0.95)
	if not st.get("dead", false):
		tg.pos = (tg.pos as Vector3) + Vector3(0.0, land_p, 0.0)
		tg.body = (tg.body as Vector3) + Vector3(lean_p.x * 0.45, 0.0, lean_p.y * 0.78)
		tg.torso = (tg.torso as Vector3) + Vector3(lean_p.x * 0.55 - maxf(-land_p, 0.0) * 0.9, clampf(look_yaw * 0.35, -0.35, 0.35), lean_p.y * 0.35)
		tg.head = (tg.head as Vector3) + Vector3(head_p.x, look_yaw * 0.65 + head_p.y * 0.4, head_p.y * 0.5)
		var arm_drag := clampf(-vel.y * 0.045, -0.4, 0.95) if not st.on_floor else 0.0
		var bal := maxf(-land_p, 0.0) * 2.4
		tg.arm_l = (tg.arm_l as Vector3) + Vector3(arm_drag * 0.55, 0.0, -bal - lean_p.y * 0.5)
		tg.arm_r = (tg.arm_r as Vector3) + Vector3(arm_drag * 0.55, 0.0, bal - lean_p.y * 0.5)


func _solve_r6_ik(dt: float, st: Dictionary) -> void:
	var active: bool = st.on_floor and not st.sliding and not st.dashing and not st.get("dead", false) and st.get("wallrun", 0.0) == 0.0 and kick <= 0.01
	ik_w = lerpf(ik_w, 1.0 if active else 0.0, 1.0 - exp(-16.0 * dt))
	if ik_w < 0.01:
		pelvis_ik = lerpf(pelvis_ik, 0.0, 1.0 - exp(-14.0 * dt))
		foot_init = false
		return
	var space := get_world_3d().direct_space_state
	var ex: Array = st.get("exclude", [])
	var spd: float = st.speed
	var run_k := clampf(spd / 13.0, 0.0, 1.15)
	var stride := 0.34 * run_k if run_k > 0.08 else 0.0
	var sl := sin(phase)
	var sr := -sl
	var z_l := -sl * stride
	var z_r := -sr * stride
	var base_y := global_position.y
	var ref_y := base_y - position.y
	var hl := _foot_ray(space, -0.5 * S, z_l, ref_y, ex)
	var hr := _foot_ray(space, 0.5 * S, z_r, ref_y, ex)
	if not foot_init:
		foot_y_l = hl
		foot_y_r = hr
		foot_init = true
	else:
		var fk := 1.0 - exp(-24.0 * dt)
		foot_y_l = lerpf(foot_y_l, hl, fk)
		foot_y_r = lerpf(foot_y_r, hr, fk)
	var hi := maxf(foot_y_l, foot_y_r)
	var lo := maxf(minf(foot_y_l, foot_y_r), hi - 0.55)
	var want_pelvis := clampf(lo - ref_y, -0.55, 0.0)
	pelvis_ik = lerpf(pelvis_ik, want_pelvis, 1.0 - exp(-16.0 * dt))
	body.position.y += pelvis_ik * ik_w
	var cur_base := base_y + pelvis_ik * ik_w
	var off_l := clampf(foot_y_l - cur_base, 0.0, 0.58)
	var off_r := clampf(foot_y_r - cur_base, 0.0, 0.58)
	leg_l.position.y = off_l * ik_w
	leg_r.position.y = off_r * ik_w
	var diff := foot_y_l - foot_y_r
	if absf(diff) > 0.04 and run_k < 0.2:
		if diff > 0.0:
			leg_l.rotation.x += clampf(diff * 0.45, 0.0, 0.28) * ik_w
			leg_l.position.z -= clampf(diff * 0.18, 0.0, 0.1) * ik_w
		else:
			leg_r.rotation.x += clampf(-diff * 0.45, 0.0, 0.28) * ik_w
			leg_r.position.z -= clampf(-diff * 0.18, 0.0, 0.1) * ik_w
		torso.rotation.z += clampf(-diff * 0.22, -0.14, 0.14) * ik_w


func _foot_ray(space: PhysicsDirectSpaceState3D, lx: float, lz: float, ref_y: float, ex: Array) -> float:
	var best := ref_y - 99.0
	var sx := signf(lx) * 0.19
	for off: Vector2 in [Vector2(0.0, 0.0), Vector2(sx, 0.0), Vector2(sx, -0.17), Vector2(sx, 0.17), Vector2(0.0, -0.17)]:
		var at := global_transform * Vector3(lx + off.x, 0.0, lz + off.y)
		var from := Vector3(at.x, ref_y + 0.95, at.z)
		var to := Vector3(at.x, ref_y - 0.65, at.z)
		var q := PhysicsRayQueryParameters3D.create(from, to, 1 | 16, ex)
		var r := space.intersect_ray(q)
		if not r.is_empty() and (r.normal as Vector3).y > 0.45:
			var hy: float = (r.position as Vector3).y
			if hy <= ref_y + 0.68:
				best = maxf(best, maxf(hy, ref_y - 0.55))
	return best if best > ref_y - 50.0 else ref_y


func _auto(tg: Dictionary, delta: float, st: Dictionary) -> void:
	var spd: float = st.speed
	var k := clampf(spd / 13.0, 0.0, 1.5)
	if st.get("dead", false):
		tg.pos = Vector3(0, -0.55, 0.3)
		tg.body = Vector3(1.35, 0, 0.1)
		tg.head = Vector3(-0.3, 0.4, 0)
		tg.arm_l = Vector3(0.2, 0, -1.2)
		tg.arm_r = Vector3(-0.3, 0, 1.0)
		return
	if st.get("flying", false):
		var w := sin(t * 26.0)
		tg.arm_l = Vector3(2.8 + w * 0.6, 0, -0.7 - w * 0.3)
		tg.arm_r = Vector3(2.8 - w * 0.6, 0, 0.7 + w * 0.3)
		tg.leg_l = Vector3(0.6 + sin(t * 21.0) * 0.7, 0, -0.25)
		tg.leg_r = Vector3(0.6 - sin(t * 21.0) * 0.7, 0, 0.25)
		tg.head = Vector3(-0.4, sin(t * 17.0) * 0.4, 0)
		return
	if st.get("down", false):
		tg.arm_l = Vector3(0.3, 0, -1.3)
		tg.arm_r = Vector3(0.3, 0, 1.3)
		tg.leg_l = Vector3(0.1, 0, -0.3)
		tg.leg_r = Vector3(-0.1, 0, 0.3)
		tg.head = Vector3(0, sin(t * 9.0) * 0.5, 0)
		return
	if st.get("dance", false):
		var b := sin(t * 9.0)
		tg.pos = Vector3(0, absf(b) * 0.25, 0)
		tg.body = Vector3(0, sin(t * 4.5) * 0.6, b * 0.15)
		tg.arm_l = Vector3(3.0, 0, -0.4 + b * 0.6)
		tg.arm_r = Vector3(3.0, 0, 0.4 + b * 0.6)
		tg.leg_l = Vector3(maxf(b, 0.0) * 1.0, 0, -0.15)
		tg.leg_r = Vector3(maxf(-b, 0.0) * 1.0, 0, 0.15)
		tg.head = Vector3(0, 0, -b * 0.3)
		return
	if st.get("wallrun", 0.0) != 0.0:
		var side: float = st.wallrun
		phase += delta * (4.0 + spd * 0.55)
		var s := sin(phase)
		tg.body = Vector3(0, 0, -side * 0.45)
		tg.leg_l = Vector3(s * 0.9, 0, 0)
		tg.leg_r = Vector3(-s * 0.9, 0, 0)
		if side > 0.0:
			tg.arm_r = Vector3(0.6, 0, 1.3)
			tg.arm_l = Vector3(0.4 - s * 0.6, 0, -0.4)
		else:
			tg.arm_l = Vector3(0.6, 0, -1.3)
			tg.arm_r = Vector3(0.4 + s * 0.6, 0, 0.4)
		tg.torso = Vector3(-0.2, 0, 0)
		return
	if st.slamming:
		tg.arm_l = Vector3(3.0, 0, 0.15)
		tg.arm_r = Vector3(3.0, 0, -0.15)
		tg.torso = Vector3(-0.15, 0, 0)
		tg.leg_l = Vector3(0.1, 0, 0.05)
		tg.leg_r = Vector3(-0.1, 0, -0.05)
	elif st.dashing:
		tg.torso = Vector3(-0.55, 0, 0)
		tg.arm_l = Vector3(-1.1, 0, -0.35)
		tg.arm_r = Vector3(-1.1, 0, 0.35)
		tg.leg_l = Vector3(0.7, 0, 0)
		tg.leg_r = Vector3(-0.6, 0, 0)
	elif st.sliding:
		tg.pos = Vector3(0, -0.45, 0)
		tg.torso = Vector3(0.85, 0, sin(t * 30.0) * 0.02 * k)
		tg.leg_l = Vector3(1.45, 0, 0.05)
		tg.leg_r = Vector3(1.15, 0, -0.1)
		tg.arm_l = Vector3(-0.4, 0, -0.6)
		tg.arm_r = Vector3(1.5, 0, -0.25)
	elif not st.on_floor:
		_air(tg, st)
	elif st.crouched:
		phase += delta * spd * 1.2
		var s := sin(phase)
		tg.pos = Vector3(0, -0.32, 0)
		tg.torso = Vector3(-0.35, 0, 0)
		tg.leg_l = Vector3(0.98 + s * 0.12, 0, 0)
		tg.leg_r = Vector3(-0.95 - s * 0.12, 0, 0)
		tg.arm_l = Vector3(0.6, 0, 0.1)
		tg.arm_r = Vector3(0.6, 0, -0.1)
	elif k > 0.08:
		phase += delta * (4.0 + spd * 0.55)
		var s := sin(phase)
		var kk := minf(k, 1.15)
		tg.leg_l = Vector3(s * 0.9 * kk, 0, 0)
		tg.leg_r = Vector3(-s * 0.9 * kk, 0, 0)
		tg.arm_l = Vector3(clampf(0.5 * k - s * 0.85 * k, -0.6, 1.75), 0, 0.22 * k)
		tg.arm_r = Vector3(clampf(0.5 * k + s * 0.85 * k, -0.6, 1.75), 0, -0.22 * k)
		tg.torso = Vector3(-0.14 * k, s * 0.12 * kk, 0)
		tg.pos = Vector3(0, (absf(cos(phase)) - 0.5) * 0.07 * kk, 0)
		_style(tg, s, kk)
	else:
		var b := sin(t * 1.6)
		tg.arm_l = Vector3(0.05 + b * 0.03, 0, -0.06)
		tg.arm_r = Vector3(0.05 - b * 0.03, 0, 0.06)
		tg.torso = Vector3(b * 0.015, 0, 0)
	tg.pos += Vector3(0, -land, 0)
	tg.head += Vector3(clampf(look, -0.9, 0.9) * 0.7, 0, 0)
	if wall_t < 0.3:
		var push := 1.0 - wall_t / 0.3
		if wall_side < 0.0:
			tg.arm_l = (tg.arm_l as Vector3).lerp(Vector3(1.0, 0, -1.4), push)
		else:
			tg.arm_r = (tg.arm_r as Vector3).lerp(Vector3(1.0, 0, 1.4), push)
		tg.torso += Vector3(0, 0, wall_side * 0.25 * push)


func _style(tg: Dictionary, s: float, kk: float) -> void:
	match style:
		"zombie":
			tg.arm_l = Vector3(1.55 + s * 0.12, 0, 0.05)
			tg.arm_r = Vector3(1.55 - s * 0.12, 0, -0.05)
			tg.body = Vector3(0, 0, s * 0.18)
			tg.head = Vector3(0, s * 0.25, s * 0.2)
		"naruto":
			tg.torso = Vector3(-0.75, 0, 0)
			tg.arm_l = Vector3(-1.35, 0, -0.25)
			tg.arm_r = Vector3(-1.35, 0, 0.25)
			tg.head = Vector3(0.55, 0, 0)
			tg.leg_l = Vector3(s * 1.3 * kk, 0, 0)
			tg.leg_r = Vector3(-s * 1.3 * kk, 0, 0)
		"stomp":
			tg.body = Vector3(0, 0, s * 0.12)
			tg.arm_l = Vector3(0.3 - s * 0.4, 0, -0.5)
			tg.arm_r = Vector3(0.3 + s * 0.4, 0, 0.5)
			tg.pos = Vector3(0, absf(s) * 0.12, 0)
		"hop":
			tg.arm_l = Vector3(0.4, 0, -1.1 - absf(s) * 0.4)
			tg.arm_r = Vector3(0.4, 0, 1.1 + absf(s) * 0.4)


func _air(tg: Dictionary, st: Dictionary) -> void:
	var vy: float = st.vy
	if air_t < 0.4:
		var a := air_t / 0.4
		tg.leg_l = Vector3(1.5, 0, 0)
		tg.leg_r = Vector3(1.2, 0, 0)
		tg.arm_l = Vector3(lerpf(-0.8, 1.6, a), 0, -0.3)
		tg.arm_r = Vector3(lerpf(-0.8, 1.6, a), 0, 0.3)
		tg.torso = Vector3(-0.4, 0, 0)
	elif vy > 1.0:
		tg.leg_l = Vector3(0.95, 0, 0)
		tg.leg_r = Vector3(-0.3, 0, 0)
		tg.arm_l = Vector3(1.9, 0, -0.3)
		tg.arm_r = Vector3(0.7, 0, 0.3)
		tg.torso = Vector3(-0.15, 0, 0)
	else:
		var f := clampf(-vy / 20.0, 0.0, 1.0)
		tg.arm_l = Vector3(1.6 + f * 0.9 + sin(t * 13.0) * 0.3 * f, 0, -0.5 - f * 0.4)
		tg.arm_r = Vector3(1.6 + f * 0.9 - sin(t * 13.0) * 0.3 * f, 0, 0.5 + f * 0.4)
		tg.leg_l = Vector3(0.35 + sin(t * 9.0) * 0.25 * f, 0, -0.1)
		tg.leg_r = Vector3(-0.2 - sin(t * 9.0) * 0.25 * f, 0, 0.1)
		tg.torso = Vector3(0.1 * f, 0, 0)
