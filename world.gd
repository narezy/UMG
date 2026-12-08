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
const T_SIZE := 1620.0
const T_CELL := 6.0
const HUB := 70.0
const GRASS := Color(0.62, 0.86, 0.55)
const ROCK := Color(0.72, 0.72, 0.76)
const SNOW := Color(1.0, 1.0, 1.0)

var coin_spots: Array[Vector3] = []
var rings: Array[Dictionary] = []
var player: CharacterBody3D
var noise := FastNoiseLite.new()


func build() -> void:
	noise.seed = 67
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.0032
	noise.fractal_octaves = 3
	noise.fractal_gain = 0.45
	_terrain()
	box(Vector3(0.0, 0.2, 0.0), Vector3(12.0, 0.4, 12.0), STONE)
	_hub()
	_features()


func ground(x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	var h := noise.get_noise_2d(x, z) * 38.0 + 8.0
	h *= smoothstep(HUB, HUB + 110.0, r)
	var rim := smoothstep(540.0, 780.0, r)
	return h + rim * rim * 150.0


func slope(x: float, z: float) -> Vector2:
	var e := 3.0
	return Vector2(ground(x + e, z) - ground(x - e, z), ground(x, z + e) - ground(x, z - e)) / (2.0 * e)


func _terrain() -> void:
	var n := int(T_SIZE / T_CELL) + 1
	var half := T_SIZE * 0.5
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for j in n:
		for i in n:
			hs[j * n + i] = ground(-half + i * T_CELL, -half + j * T_CELL)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(n * n)
	norms.resize(n * n)
	cols.resize(n * n)
	for j in n:
		for i in n:
			var k := j * n + i
			var x := -half + i * T_CELL
			var z := -half + j * T_CELL
			var h := hs[k]
			verts[k] = Vector3(x, h, z)
			var hl := hs[j * n + maxi(i - 1, 0)]
			var hr := hs[j * n + mini(i + 1, n - 1)]
			var hd := hs[maxi(j - 1, 0) * n + i]
			var hu := hs[mini(j + 1, n - 1) * n + i]
			var nm := Vector3(hl - hr, 2.0 * T_CELL, hd - hu).normalized()
			norms[k] = nm
			var r := Vector2(x, z).length()
			var c := GRASS.lerp(ROCK, clampf((1.0 - nm.y) * 3.0, 0.0, 0.8))
			c = c.lerp(SNOW, smoothstep(70.0, 110.0, h))
			c = BASE.lerp(c, smoothstep(HUB - 4.0, HUB + 10.0, r))
			cols[k] = c
	var idx := PackedInt32Array()
	idx.resize((n - 1) * (n - 1) * 6)
	var t := 0
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx[t] = a
			idx[t + 1] = a + 1
			idx[t + 2] = a + n
			idx[t + 3] = a + 1
			idx[t + 4] = a + n + 1
			idx[t + 5] = a + n
			t += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var b := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Look.world()
	b.add_child(mi)
	Look.paint(mi, WHITE)
	var cs := CollisionShape3D.new()
	cs.shape = m.create_trimesh_shape()
	b.add_child(cs)
	add_child(b)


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


func _prism(x: float, z: float, length: float, height: float, width: float, yaw: float, c: Color, apex: float) -> void:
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
	_add(m, s, Transform3D(basis, Vector3(x, hh, z)), c, self)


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


func kicker(x: float, z: float, radius: float, max_deg: float, width: float, yaw: float, c: Color) -> void:
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0.0, z))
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


func _hub() -> void:
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		var p := Vector3(sin(a) * 34.0, 24.0, cos(a) * 34.0)
		box(p, Vector3(3.0, 3.0, 3.0), PALETTE[(i + 2) % PALETTE.size()])
		coin(p + Vector3.UP * 2.6)
	pad(16.0, 0.0, "jump", 30.0)
	pad(-16.0, 0.0, "jump", 30.0)
	pad(0.0, 16.0, "jump", 30.0)
	for p: Vector3 in [Vector3(16, 10, 0), Vector3(-16, 10, 0), Vector3(0, 10, 16)]:
		coin(p)
	block(33.0, 5.0, Vector3(26.0, 8.0, 1.0), PURPLE)
	block(33.0, -5.0, Vector3(26.0, 8.0, 1.0), PURPLE)
	coin_line(Vector3(22, 4, 3.2), Vector3(44, 4, 3.2), 5)
	for deg: float in [0.0, 60.0, 90.0, 120.0, 180.0, 240.0, 300.0]:
		var a := deg_to_rad(deg)
		var d := Vector3(sin(a), 0.0, cos(a))
		pad(d.x * 50.0, d.z * 50.0, "boost", 12.0, d)
		kicker(d.x * 60.0, d.z * 60.0, 10.0, 34.0, 10.0, a + PI, RED if int(deg) % 120 == 0 else ORANGE)
		coin_arc(d * 66.0 + Vector3.UP * 4.0, d * 105.0 + Vector3.UP * (ground(d.x * 105.0, d.z * 105.0) + 2.0), 10.0, 6)


func _features() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6767
	var lows: Array[Vector3] = []
	var step := 34.0
	var x := -660.0
	while x <= 660.0:
		var z := -660.0
		while z <= 660.0:
			var px := x + rng.randf_range(-10.0, 10.0)
			var pz := z + rng.randf_range(-10.0, 10.0)
			var r := Vector2(px, pz).length()
			if r > 150.0 and r < 640.0:
				var g := slope(px, pz)
				var gl := g.length()
				if gl > 0.22 and gl < 0.75 and rings.size() < 52 and _far(Vector3(px, 0.0, pz), 80.0):
					_ring(px, pz, Vector3(-g.x, 0.0, -g.y).normalized())
				var h := ground(px, pz)
				if h < ground(px + 30.0, pz) and h < ground(px - 30.0, pz) and h < ground(px, pz + 30.0) and h < ground(px, pz - 30.0):
					lows.append(Vector3(px, h, pz))
			z += step
		x += step
	var used: Array[Vector3] = []
	for p in lows:
		var ok := true
		for u in used:
			if Vector2(u.x - p.x, u.z - p.z).length() < 110.0:
				ok = false
				break
		if not ok:
			continue
		used.append(p)
		var cube := p + Vector3.UP * 28.0
		box(cube, Vector3(3.5, 3.5, 3.5), PALETTE[used.size() % PALETTE.size()])
		coin(cube + Vector3.UP * 3.0)
		pad(p.x, p.z, "jump", 42.0, Vector3.ZERO, 0.0, p.y - 0.15)
		coin_line(p + Vector3.UP * 8.0, p + Vector3.UP * 20.0, 3)
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		var d := Vector3(sin(a), 0.0, cos(a))
		var r := 80.0
		while r < 560.0:
			var q := d * r
			coin(Vector3(q.x, ground(q.x, q.z) + 1.3, q.z))
			r += 18.0


func _far(p: Vector3, dist: float) -> bool:
	for rg in rings:
		var c: Vector3 = rg.pos
		if Vector2(c.x - p.x, c.z - p.z).length() < dist:
			return false
	return true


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
	for k in 5:
		var p := c - dn * (14.0 + k * 9.0)
		coin(Vector3(p.x, ground(p.x, p.z) + 1.3, p.z))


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
