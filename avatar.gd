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
		eye.set_instance_shader_parameter("glow", eye_glow)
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
		m.set_instance_shader_parameter("hero", v)


func set_flash(v: float) -> void:
	if absf(v - _flash) < 0.02 and v > 0.0:
		return
	_flash = v
	for m in meshes:
		m.set_instance_shader_parameter("flash", v)


func pieces() -> Array:
	var out := []
	for m in meshes:
		if (m.mesh is BoxMesh) and (m.mesh as BoxMesh).size.z < 0.02:
			continue
		out.append({"mesh": m.mesh, "xf": m.global_transform, "tint": m.get_meta("tint")})
	return out


func on_air_jump() -> void:
	air_t = 0.0


func on_wall(side: float) -> void:
	wall_t = 0.0
	wall_side = side


func on_land(impact: float) -> void:
	land = maxf(land, clampf(impact * 0.008, 0.0, 0.25))


func animate(delta: float, st: Dictionary) -> void:
	t += delta
	air_t += delta
	wall_t += delta
	land = lerpf(land, 0.0, 1.0 - exp(-10.0 * delta))
	punch = maxf(punch - delta * 3.0, 0.0)
	kick = maxf(kick - delta * 4.0, 0.0)
	var tg := {
		"pos": Vector3.ZERO, "body": Vector3.ZERO, "torso": Vector3.ZERO, "head": Vector3.ZERO,
		"arm_l": Vector3.ZERO, "arm_r": Vector3.ZERO, "leg_l": Vector3.ZERO, "leg_r": Vector3.ZERO,
	}
	_auto(tg, delta, st)
	if aim > 0.01:
		tg.arm_r = (tg.arm_r as Vector3).lerp(Vector3(1.57 + clampf(look, -1.2, 1.2), 0.0, 0.08), aim)
		tg.torso = (tg.torso as Vector3).lerp(Vector3(0.0, 0.25, 0.0), aim * 0.6)
	if punch > 0.0:
		var p := sin(punch * PI)
		tg.arm_r = (tg.arm_r as Vector3).lerp(Vector3(1.7, 0.0, 0.1), p)
		tg.arm_l = (tg.arm_l as Vector3).lerp(Vector3(1.4, 0.0, -0.1), p * 0.6)
		tg.torso += Vector3(-0.2 * p, -0.35 * p, 0.0)
	wind_cur = lerpf(wind_cur, windup, 1.0 - exp(-14.0 * delta))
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
	var k := 1.0 - exp(-SMOOTH * delta)
	for key: String in tg:
		cur[key] = (cur.get(key, tg[key]) as Vector3).lerp(tg[key], k)
	body.position = Vector3(0, 2.0 * S, 0) + cur.pos
	body.rotation = cur.body
	torso.rotation = cur.torso
	head.rotation = cur.head
	arm_l.rotation = cur.arm_l
	arm_r.rotation = cur.arm_r
	leg_l.rotation = cur.leg_l
	leg_r.rotation = cur.leg_r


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
