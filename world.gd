extends Node3D

signal ring_passed(pos: Vector3)

const Look := preload("res://look.gd")
const WHITE := Color(1.0, 1.0, 1.0)
const STONE := Color(0.74, 0.76, 0.79)
const BASE := Color(0.56, 0.58, 0.6)
const BLUE := Color(0.5, 0.68, 1.0)
const RED := Color(1.0, 0.52, 0.47)
const YELLOW := Color(1.0, 0.87, 0.42)
const GREEN := Color(0.58, 0.9, 0.52)
const ORANGE := Color(1.0, 0.7, 0.38)
const PURPLE := Color(0.77, 0.63, 1.0)
const PALETTE := [WHITE, STONE, BLUE, RED, YELLOW, GREEN, ORANGE, PURPLE]
const PAD_JUMP := Color(0.35, 1.0, 0.45)
const PAD_BOOST := Color(1.0, 0.6, 0.15)
const PAD_BOUNCE := Color(0.3, 0.85, 1.0)
const LAVA := Color(1.0, 0.18, 0.1)
const RING := Color(1.0, 0.85, 0.3)
const HALF := 100.0
const HUB := 70.0
const GRASS := Color(0.62, 0.86, 0.55)
const ROCK := Color(0.72, 0.72, 0.76)
const SNOW := Color(1.0, 1.0, 1.0)

var coin_spots: Array[Vector3] = []
var hook_spots: Array[Vector3] = []
var rings: Array[Dictionary] = []
var player: CharacterBody3D
var plan: Array[Dictionary] = []
var prop_spots: Array[Dictionary] = []


func build() -> void:
	_plan()
	_platform()
	box(Vector3(0.0, 0.2, 0.0), Vector3(12.0, 0.4, 12.0), STONE)
	_hub()
	_features()


func ground(x: float, z: float) -> float:
	return 0.0 if absf(x) <= HALF and absf(z) <= HALF else -200.0


func _plan() -> void:
	var kinds := ["gate", "launch", "skate", "tower", "bowl", "junk", "slalom", "boom"]
	var spots := [Vector2(0, 70), Vector2(62, 62), Vector2(70, 0), Vector2(62, -62), Vector2(0, -70), Vector2(-62, -62), Vector2(-70, 0), Vector2(-62, 62)]
	for i in spots.size():
		var c: Vector2 = spots[i]
		plan.append({"pos": c, "a": atan2(c.x, c.y) + PI * 0.5, "kind": kinds[i], "r": 30.0, "y": 0.0})


func _platform() -> void:
	box(Vector3(0.0, -1.0, 0.0), Vector3(HALF * 2.0, 2.0, HALF * 2.0), BASE)
	for sgn: float in [-1.0, 1.0]:
		box(Vector3(0.0, 0.12, sgn * (HALF - 0.6)), Vector3(HALF * 2.0, 0.24, 1.2), YELLOW)
		box(Vector3(sgn * (HALF - 0.6), 0.12, 0.0), Vector3(1.2, 0.24, HALF * 2.0 - 2.4), YELLOW)
	box(Vector3(0.0, -2.6, 0.0), Vector3(HALF * 2.0 - 4.0, 1.2, HALF * 2.0 - 4.0), STONE.darkened(0.25))


func _add(mesh: Mesh, sh: Shape3D, xf: Transform3D, c: Color, parent: Node3D, glow := 0.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.transform = xf
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Look.world()
	b.add_child(mi)
	Look.paint(mi, c, glow)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)
	return b


func _sub(v: float) -> int:
	return clampi(int(v / 5.0), 0, 12)


func box(center: Vector3, size: Vector3, c: Color, rot := Vector3.ZERO, parent: Node3D = null, glow := 0.0) -> StaticBody3D:
	var m := BoxMesh.new()
	m.size = size
	m.subdivide_width = _sub(size.x)
	m.subdivide_height = _sub(size.y)
	m.subdivide_depth = _sub(size.z)
	var s := BoxShape3D.new()
	s.size = size
	return _add(m, s, Transform3D(Basis.from_euler(rot), center), c, parent if parent else self, glow)


func block(x: float, z: float, size: Vector3, c: Color, yaw := 0.0, y := 0.0) -> StaticBody3D:
	return box(Vector3(x, y + size.y * 0.5, z), size, c, Vector3(0.0, yaw, 0.0))


func _prism(x: float, z: float, length: float, height: float, width: float, yaw: float, c: Color, apex: float, y := 0.0) -> void:
	var m := PrismMesh.new()
	m.size = Vector3(length, height, width)
	m.left_to_right = apex
	m.subdivide_width = _sub(length)
	m.subdivide_height = _sub(height)
	m.subdivide_depth = _sub(width)
	var hl := length * 0.5
	var hh := height * 0.5
	var hw := width * 0.5
	var ax := -hl + length * apex
	var pts := PackedVector3Array()
	for w: float in [-hw, hw]:
		pts.append(Vector3(-hl, -hh, w))
		pts.append(Vector3(hl, -hh, w))
		pts.append(Vector3(ax, hh, w))
	var s := ConvexPolygonShape3D.new()
	s.points = pts
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.UP, -PI * 0.5)
	_add(m, s, Transform3D(basis, Vector3(x, hh + y, z)), c, self)


func ramp(x: float, z: float, length: float, height: float, width: float, yaw: float, c: Color) -> void:
	_prism(x, z, length, height, width, yaw, c, 0.0)


func hill(x: float, z: float, length: float, height: float, width: float, yaw: float, c: Color) -> void:
	_prism(x, z, length, height, width, yaw, c, 0.5)


func pillar(x: float, z: float, radius: float, height: float, c: Color, y := 0.0, glow := 0.0) -> StaticBody3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 12
	m.rings = _sub(height)
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	return _add(m, s, Transform3D(Basis.IDENTITY, Vector3(x, y + height * 0.5, z)), c, self, glow)


func kicker(x: float, z: float, radius: float, max_deg: float, width: float, yaw: float, c: Color, y := 0.0) -> void:
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))
	add_child(root)
	var n := 10
	var maxa := deg_to_rad(max_deg)
	var seg := radius * maxa / n * 1.12
	var th := 0.5
	for k in n:
		var t := (k + 0.5) / n * maxa
		var p := Vector3(0.0, radius - radius * cos(t), -radius * sin(t))
		var nrm := Vector3(0.0, cos(t), sin(t))
		box(p - nrm * th * 0.5, Vector3(width, th, seg), c, Vector3(t, 0.0, 0.0), root)
	var end_h := radius - radius * cos(maxa)
	var end_z := -radius * sin(maxa)
	box(Vector3(0.0, end_h * 0.5, end_z - 0.3), Vector3(width, end_h, 0.6), c, Vector3.ZERO, root)


func pad(x: float, z: float, kind: String, power: float, dir := Vector3.ZERO, push := 0.0, y := 0.0) -> void:
	var b: StaticBody3D
	match kind:
		"jump":
			b = pillar(x, z, 2.0, 0.3, PAD_JUMP, y, 1.6)
		"bounce":
			b = block(x, z, Vector3(6.0, 0.5, 6.0), PAD_BOUNCE, 0.0, y)
			Look.paint(b.get_child(0), PAD_BOUNCE, 0.9)
		"boost":
			var yaw := atan2(-dir.x, -dir.z)
			b = block(x, z, Vector3(5.0, 0.1, 7.0), PAD_BOOST, yaw, y)
			Look.paint(b.get_child(0), PAD_BOOST, 1.2)
			for i in 2:
				for s: float in [-1.0, 1.0]:
					var mi := MeshInstance3D.new()
					var m := BoxMesh.new()
					m.size = Vector3(0.35, 0.05, 2.0)
					mi.mesh = m
					mi.material_override = Look.flat()
					mi.position = Vector3(s * 0.65, 0.08, 1.2 - i * 2.4)
					mi.rotation.y = s * 0.7
					b.add_child(mi)
					Look.paint(mi, Color(1.0, 1.0, 0.8), 2.5)
	b.set_meta("pad", kind)
	b.set_meta("power", power)
	b.set_meta("dir", dir)
	b.set_meta("push", push)


func coin(p: Vector3) -> void:
	coin_spots.append(p)


func coin_line(a: Vector3, b: Vector3, n: int) -> void:
	for i in n:
		coin(a.lerp(b, float(i) / maxf(n - 1, 1)))


func coin_arc(a: Vector3, b: Vector3, h: float, n: int) -> void:
	for i in n:
		var t := float(i) / maxf(n - 1, 1)
		coin(a.lerp(b, t) + Vector3.UP * h * 4.0 * t * (1.0 - t))


func lava(center: Vector3, size: Vector3) -> void:
	var b := box(center, size, LAVA, Vector3.ZERO, null, 1.4)
	b.set_meta("pad", "lava")
	b.set_meta("power", 15.0)
	b.set_meta("dir", Vector3.ZERO)
	b.set_meta("push", 0.0)


func hook_anchor(pos: Vector3, size := Vector3(3.6, 3.6, 3.6), c := Color(0.45, 0.92, 1.0), rot := Vector3.ZERO) -> StaticBody3D:
	var b := box(pos, size, c, rot, null, 0.55)
	b.set_meta("hook", true)
	hook_spots.append(pos)
	return b


func _hub() -> void:
	hook_anchor(Vector3(0.0, 29.0, 0.0), Vector3(4.2, 4.2, 4.2), Color(0.55, 0.88, 0.78))
	coin(Vector3(0.0, 32.5, 0.0))
	for i in 6:
		var a := TAU * i / 6.0
		var p := Vector3(sin(a) * 21.0, 14.5, cos(a) * 21.0)
		hook_anchor(p, Vector3(3.4, 3.4, 3.4), Color(0.45, 0.92, 1.0))
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		var p := Vector3(sin(a) * 35.0, 23.0, cos(a) * 35.0)
		hook_anchor(p, Vector3(3.8, 3.8, 3.8), PALETTE[(i + 2) % PALETTE.size()])
		coin(p + Vector3.UP * 3.0)
	for i in 8:
		var a := TAU * i / 8.0
		var p := Vector3(sin(a) * 55.0, 30.0, cos(a) * 55.0)
		hook_anchor(p, Vector3(4.2, 4.2, 4.2), PALETTE[(i + 4) % PALETTE.size()])
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		var p := Vector3(sin(a) * 27.0, 19.5, cos(a) * 27.0)
		hook_anchor(p, Vector3(13.0, 1.8, 1.8), Color(0.55, 0.92, 0.85), Vector3(0.0, a, 0.0))
	pad(16.0, 0.0, "jump", 30.0)
	pad(-16.0, 0.0, "jump", 30.0)
	pad(0.0, 16.0, "jump", 30.0)
	for p: Vector3 in [Vector3(16, 10, 0), Vector3(-16, 10, 0), Vector3(0, 10, 16)]:
		coin(p)
	block(28.0, 5.0, Vector3(20.0, 8.0, 1.0), PURPLE)
	block(28.0, -5.0, Vector3(20.0, 8.0, 1.0), PURPLE)
	coin_line(Vector3(20, 4, 3.2), Vector3(36, 4, 3.2), 4)


func _features() -> void:
	for sp in plan:
		var c: Vector2 = sp.pos
		var f := Vector3(sin(sp.a), 0.0, cos(sp.a))
		_frame = {"o": Vector3(c.x, sp.y, c.y), "f": f, "r": f.cross(Vector3.UP), "yaw": float(sp.a) + PI}
		call("_sp_" + String(sp.kind))
	for i in 8:
		var a := TAU * i / 8.0 + TAU / 16.0
		var d := Vector3(sin(a), 0.0, cos(a))
		var t := Vector3(cos(a), 0.0, -sin(a))
		var q := d * 46.0
		_ring(q.x, q.z, t)
		hook_anchor(d * 58.0 + Vector3.UP * 24.0, Vector3(3.8, 3.8, 3.8), PALETTE[(i + 3) % PALETTE.size()])
	for i in 36:
		var a := TAU * i / 36.0
		if i % 9 == 2:
			continue
		coin(Vector3(sin(a) * 40.0, 1.3, cos(a) * 40.0))


var _frame := {}


func L(u: float, v: float, h := 0.0) -> Vector3:
	return (_frame.o as Vector3) + (_frame.r as Vector3) * u + (_frame.f as Vector3) * v + Vector3.UP * h


func _blk(u: float, v: float, size: Vector3, c: Color, h := 0.0) -> void:
	var p := L(u, v, h)
	block(p.x, p.z, size, c, _frame.yaw, p.y)


func _prop(kind: String, p: Vector3, yaw := 0.0) -> void:
	prop_spots.append({"kind": kind, "pos": p, "yaw": yaw})


func _sp_launch() -> void:
	var p := L(0, -22)
	pad(p.x, p.z, "boost", 12.0, _frame.f, 0.0, p.y)
	p = L(0, -10)
	kicker(p.x, p.z, 10.0, 38.0, 10.0, _frame.yaw, RED, p.y)
	for u: float in [-4.0, 4.0]:
		p = L(u, 20)
		pad(p.x, p.z, "bounce", 0.0, Vector3.ZERO, 0.0, p.y)
	coin_arc(L(0, -8, 4), L(0, 20, 3), 12.0, 7)
	for u: float in [-8.0, 8.0]:
		_prop("barrel", L(u, 4, 0.65))
		_prop("barrel", L(u + 1.2, 4.5, 0.65))
	hook_anchor(L(-10, 6, 18), Vector3(3.8, 3.8, 3.8))
	hook_anchor(L(10, 6, 18), Vector3(3.8, 3.8, 3.8))


func _sp_gate() -> void:
	_blk(-3.9, 0, Vector3(1.0, 9.0, 34.0), PURPLE)
	_blk(3.9, 0, Vector3(1.0, 9.0, 34.0), PURPLE)
	hook_anchor(L(0, 0, 18), Vector3(12.0, 1.8, 2.0), Color(0.55, 0.92, 0.85), Vector3(0.0, _frame.yaw, 0.0))
	var p := L(0, -21)
	pad(p.x, p.z, "boost", 12.0, _frame.f, 0.0, p.y)
	coin_line(L(-2.4, -14, 4.5), L(-2.4, 14, 4.5), 5)
	coin_line(L(2.4, -14, 4.5), L(2.4, 14, 4.5), 5)
	for u: float in [-3.0, -1.0, 1.0, 3.0]:
		_prop("crate", L(u * 1.0, 22, 0.8))
	_prop("crate", L(-0.5, 22, 2.42))
	_prop("crate", L(1.5, 22, 2.42))


func _sp_junk() -> void:
	for row in 5:
		for i in 5 - row:
			_prop("crate", L((i - (5 - row - 1) * 0.5) * 1.65, 0, 0.8 + row * 1.62))
	for k in 4:
		var a := TAU * k / 4.0
		_prop("barrel", L(10.0 + cos(a) * 0.8, 6.0 + sin(a) * 0.8, 0.65))
	_prop("ball", L(-10, 6, 1.3))
	_prop("ball", L(-12, -6, 1.3))
	coin_arc(L(-6, -10, 2), L(6, -10, 2), 9.0, 5)


func _sp_skate() -> void:
	var p := L(0, 13)
	kicker(p.x, p.z, 8.0, 78.0, 20.0, _frame.yaw, BLUE, p.y)
	p = L(0, -13)
	kicker(p.x, p.z, 8.0, 78.0, 20.0, float(_frame.yaw) + PI, BLUE, p.y)
	_blk(0, 0, Vector3(3.0, 1.0, 10.0), WHITE)
	_prop("ball", L(-5, 0, 1.3))
	_prop("ball", L(5, 0, 1.3))
	coin_line(L(-7, -10, 9), L(-7, 10, 9), 4)
	coin_line(L(7, -10, 9), L(7, 10, 9), 4)
	hook_anchor(L(-10, 0, 18), Vector3(3.8, 3.8, 3.8))
	hook_anchor(L(10, 0, 18), Vector3(3.8, 3.8, 3.8))


func _sp_tower() -> void:
	var p := L(0, 0)
	pillar(p.x, p.z, 3.0, 26.0, PALETTE[int(absf(p.x)) % PALETTE.size()], p.y)
	box(L(0, 0, 36), Vector3(3.5, 3.5, 3.5), YELLOW)
	p = L(0, -8)
	pad(p.x, p.z, "jump", 34.0, _frame.f, 3.0, p.y)
	for k in 8:
		var a := TAU * k / 8.0
		coin(L(cos(a) * 5.5, sin(a) * 5.5, 4.0 + k * 3.0))
	coin(L(0, 0, 27.5))
	for k in 3:
		_prop("barrel", L(-6.0 + k * 1.2, 7, 0.65))


func _sp_slalom() -> void:
	for k in 5:
		_blk(5.0 if k % 2 == 0 else -5.0, -20.0 + k * 10.0, Vector3(1.0, 8.0, 12.0), BLUE if k % 2 == 0 else WHITE)
		coin(L(2.5 if k % 2 == 0 else -2.5, -20.0 + k * 10.0, 4.0))
	box(L(0, -10, 22), Vector3(3.0, 3.0, 3.0), GREEN)
	box(L(0, 12, 22), Vector3(3.0, 3.0, 3.0), GREEN)
	_prop("ball", L(0, 24, 1.3))


func _sp_bounce() -> void:
	for i in 3:
		for j in 3:
			var p := L(-8.0 + i * 8.0, -8.0 + j * 8.0)
			pad(p.x, p.z, "bounce", 0.0, Vector3.ZERO, 0.0, p.y)
			coin(L(-8.0 + i * 8.0, -8.0 + j * 8.0, 14.0))
	for k in 4:
		_prop("ball", L(-12.0 + k * 8.0, 14, 1.3))
	hook_anchor(L(-14, 0, 20), Vector3(4.0, 4.0, 4.0))
	hook_anchor(L(14, 0, 20), Vector3(4.0, 4.0, 4.0))
	hook_anchor(L(0, 0, 26), Vector3(12.0, 1.8, 2.0), Color(0.55, 0.92, 0.85), Vector3(0.0, _frame.yaw, 0.0))


func _sp_domino() -> void:
	for k in 26:
		var v := -20.0 + k * 1.6
		var u := sin(v * 0.18) * 6.0
		var du := cos(v * 0.18) * 6.0 * 0.18
		var t := ((_frame.r as Vector3) * du + (_frame.f as Vector3)).normalized()
		_prop("domino", L(u, v, 1.7), atan2(-t.z, t.x))
	_prop("bigball", L(sin(-23.0 * 0.18) * 6.0, -25, 1.3))
	coin_line(L(0, -20, 5), L(0, 20, 5), 5)


func _sp_boom() -> void:
	for k in 9:
		_prop("barrel", L(-10.0 + k * 2.5, 0, 0.65))
		_prop("barrel", L(-10.0 + k * 2.5, 0, 1.97))
	for k in 6:
		_prop("crate", L(-4.0 + k * 1.62, 6, 0.8))
		_prop("crate", L(-4.0 + k * 1.62, 6, 2.42))
	coin_arc(L(-10, -6, 2), L(10, -6, 2), 6.0, 5)


func _sp_bowl() -> void:
	_blk(0, 0, Vector3(7.0, 0.2, 40.0), WHITE)
	_blk(-3.9, 0, Vector3(0.8, 1.0, 40.0), RED)
	_blk(3.9, 0, Vector3(0.8, 1.0, 40.0), RED)
	_prop("bigball", L(0, -16, 1.5))
	for row in 4:
		for j in row + 1:
			_prop("pin", L((j - row * 0.5) * 1.5, 12.0 + row * 1.6, 1.2))
	coin_line(L(0, -12, 2), L(0, 8, 2), 5)


func _ring(x: float, z: float, dn: Vector3) -> void:
	var c := Vector3(x, ground(x, z) + 4.2, z)
	var t := TorusMesh.new()
	t.inner_radius = 3.7
	t.outer_radius = 4.3
	t.rings = 20
	t.ring_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.material_override = Look.flat()
	add_child(mi)
	Look.paint(mi, RING, 1.6)
	var side := dn.cross(Vector3.UP).normalized()
	mi.global_transform = Transform3D(Basis(side, dn, side.cross(dn)), c)
	rings.append({"pos": c, "n": dn, "mi": mi, "side": 0.0, "cd": 0.0})


func _physics_process(delta: float) -> void:
	if player == null:
		return
	var p: Vector3 = player.global_position + Vector3.UP
	for rg in rings:
		var c: Vector3 = rg.pos
		rg.cd -= delta
		var to := p - c
		if to.length_squared() > 900.0:
			rg.side = 0.0
			continue
		var s := signf(to.dot(rg.n))
		if rg.side != 0.0 and s != rg.side and rg.cd <= 0.0:
			var lateral := to - (rg.n as Vector3) * to.dot(rg.n)
			if lateral.length() < 4.6:
				rg.cd = 1.0
				ring_passed.emit(c)
				var mi: MeshInstance3D = rg.mi
				var tw := mi.create_tween()
				mi.scale = Vector3.ONE * 1.35
				tw.tween_property(mi, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK)
		rg.side = s
