extends Node3D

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
const TRUNK := Color(0.55, 0.36, 0.22)
const LEAVES := Color(0.35, 0.78, 0.35)

var coin_spots: Array[Vector3] = []


func build() -> void:
	_baseplate()
	box(Vector3(0.0, 0.2, 0.0), Vector3(12.0, 0.4, 12.0), STONE)
	_hub()
	_north()
	_east()
	_south()
	_west()
	_ring()
	_landmarks()
	_rooftops()
	_islands()
	_obby()
	_trees()
	_coins()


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


func _baseplate() -> void:
	var b := StaticBody3D.new()
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2048.0, 2048.0)
	pm.subdivide_width = 204
	pm.subdivide_depth = 204
	mi.mesh = pm
	mi.material_override = Look.world()
	b.add_child(mi)
	Look.paint(mi, BASE)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2048.0, 2.0, 2048.0)
	cs.shape = bs
	cs.position.y = -1.0
	b.add_child(cs)
	add_child(b)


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


func _hub() -> void:
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		box(Vector3(sin(a) * 34.0, 24.0, cos(a) * 34.0), Vector3(3.0, 3.0, 3.0), PALETTE[(i + 2) % PALETTE.size()])
	pad(16.0, 0.0, "jump", 30.0)
	pad(-16.0, 0.0, "jump", 30.0)
	pad(0.0, 16.0, "jump", 30.0)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		pad(sin(a) * 40.0, cos(a) * 40.0, "boost", 9.0, Vector3(sin(a), 0.0, cos(a)))


func _north() -> void:
	block(0.0, -40.0, Vector3(12.0, 36.0, 12.0), STONE)
	pad(0.0, -27.0, "jump", 52.0, Vector3(0, 0, -1), 4.0)
	block(-7.5, -40.0, Vector3(3.0, 36.0, 3.0), RED)
	block(7.5, -40.0, Vector3(3.0, 36.0, 3.0), RED)
	ramp(0.0, -121.0, 150.0, 36.0, 18.0, PI, YELLOW)
	pad(0.0, -206.0, "boost", 10.0, Vector3(0, 0, -1))
	kicker(0.0, -226.0, 12.0, 38.0, 16.0, 0.0, RED)
	for x: float in [-11.0, 0.0, 11.0]:
		pad(x, -335.0, "bounce", 0.0)
	block(0.0, -360.0, Vector3(30.0, 8.0, 4.0), BLUE)
	for i in 5:
		box(Vector3(-24.0 + i * 12.0, 20.0, -280.0), Vector3(3.0, 3.0, 3.0), YELLOW)


func _east() -> void:
	pad(24.0, 0.0, "boost", 10.0, Vector3(1, 0, 0))
	for i in 7:
		block(44.0 + i * 22.0, 6.0 if i % 2 == 0 else -6.0, Vector3(28.0, 9.0, 1.0), PURPLE)
	for i in 7:
		box(Vector3(50.0 + i * 26.0, 28.0, 8.0 if i % 2 == 0 else -8.0), Vector3(3.0, 3.0, 3.0), BLUE)
	block(230.0, 0.0, Vector3(16.0, 14.0, 16.0), STONE)
	pad(212.0, 0.0, "jump", 33.0, Vector3(1, 0, 0), 9.0)
	pad(230.0, 0.0, "bounce", 0.0, Vector3.ZERO, 0.0, 14.0)
	ramp(230.0, 26.0, 36.0, 14.0, 10.0, PI, ORANGE)


func _south() -> void:
	kicker(-20.0, 100.0, 10.0, 85.0, 30.0, PI * 0.5, BLUE)
	kicker(20.0, 100.0, 10.0, 85.0, 30.0, -PI * 0.5, BLUE)
	for i in 3:
		for j in 3:
			pad(48.0 + i * 9.0, 91.0 + j * 9.0, "bounce", 0.0)
	for i in 5:
		hill(0.0, 150.0 + i * 26.0, 26.0, 4.5, 14.0, 0.0, GREEN)
	kicker(0.0, 300.0, 14.0, 70.0, 20.0, PI, RED)
	pad(0.0, 135.0, "boost", 10.0, Vector3(0, 0, 1))


func _west() -> void:
	box(Vector3(-82.0, 0.08, -30.0), Vector3(48.0, 0.16, 6.0), WHITE)
	block(-82.0, -33.4, Vector3(48.0, 1.0, 0.8), RED)
	block(-82.0, -26.6, Vector3(48.0, 1.0, 0.8), RED)
	block(-41.9, -60.0, Vector3(1.0, 30.0, 8.0), BLUE)
	block(-38.1, -60.0, Vector3(1.0, 30.0, 8.0), BLUE)
	box(Vector3(-34.5, 30.5, -60.0), Vector3(6.0, 1.0, 8.0), WHITE)
	pad(-34.5, -60.0, "jump", 18.0, Vector3.ZERO, 0.0, 31.0)
	for i in 6:
		block(-60.0 - i * 9.0, 75.0, Vector3(4.0, 1.5 + i * 1.6, 4.0), PALETTE[i % PALETTE.size()])
	pad(-105.0, 75.0, "jump", 30.0, Vector3(-1, 0, 0), 14.0, 9.5)


func _ring() -> void:
	var r := 360.0
	var n := 64
	var seg := TAU * r / n + 0.6
	for i in n:
		var a := TAU * i / n
		var p := Vector3(sin(a), 0.0, cos(a)) * r
		var tangent := Vector3(cos(a), 0.0, -sin(a))
		if i % 4 == 0:
			pad(p.x, p.z, "boost", 9.0, tangent)
		else:
			box(p + Vector3.UP * 0.05, Vector3(12.0, 0.1, seg), BLUE if (i / 4) % 2 == 0 else WHITE, Vector3(0.0, atan2(-tangent.x, -tangent.z), 0.0))


func _landmarks() -> void:
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		var h := 80.0 + (i % 3) * 40.0
		block(sin(a) * 620.0, cos(a) * 620.0, Vector3(30.0, h, 30.0), PALETTE[(i + 3) % PALETTE.size()], a)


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


func tree(x: float, z: float, s := 1.0) -> void:
	block(x, z, Vector3(1.0, 5.0, 1.0) * s, TRUNK)
	box(Vector3(x, 6.5 * s, z), Vector3(5.0, 4.0, 5.0) * s, LEAVES)


func _rooftops() -> void:
	for i in 6:
		for j in 6:
			var x := 50.0 + i * 30.0
			var z := -55.0 - j * 30.0
			var h := 8.0 + float((i + j) % 4) * 5.0 + float((i * j) % 3) * 2.0
			var c: Color = PALETTE[(i * 3 + j) % PALETTE.size()]
			block(x, z, Vector3(24.0, h, 18.0), c)
			coin_line(Vector3(x - 8.0, h + 1.2, z), Vector3(x + 8.0, h + 1.2, z), 4)
			if i < 5:
				var h2 := 8.0 + float((i + 1 + j) % 4) * 5.0 + float(((i + 1) * j) % 3) * 2.0
				coin_arc(Vector3(x + 12.0, h + 1.5, z), Vector3(x + 18.0, h2 + 1.5, z), 3.0, 3)
			if (i + j) % 3 == 0:
				pad(x + 15.0, z + 15.0, "jump", 32.0)
			if (i * 7 + j) % 5 == 1:
				pad(x, z, "boost", 10.0, Vector3(1, 0, 0), 0.0, h)
	ramp(50.0, -34.0, 22.0, 8.0, 10.0, 0.0, ORANGE)
	for j in 6:
		coin_line(Vector3(65.0, 3.0, -55.0 - j * 30.0 - 15.0), Vector3(185.0, 3.0, -55.0 - j * 30.0 - 15.0), 6)


func _islands() -> void:
	pad(-38.0, 98.0, "jump", 28.0, Vector3(-0.7, 0.0, 0.7), 13.0)
	for i in 12:
		var p := Vector3(-50.0 - i * 14.0, 10.0 + i * 3.5, 110.0 + i * 14.0)
		box(p, Vector3(10.0, 2.0, 10.0), GREEN if i % 2 == 0 else WHITE)
		box(p + Vector3(0.0, -2.5, 0.0), Vector3(6.0, 3.0, 6.0), STONE)
		coin(p + Vector3.UP * 2.2)
		if i < 11:
			var q := Vector3(-50.0 - (i + 1) * 14.0, 10.0 + (i + 1) * 3.5, 110.0 + (i + 1) * 14.0)
			coin_arc(p + Vector3.UP * 2.5, q + Vector3.UP * 2.5, 4.0, 4)
			if i % 3 == 1:
				box((p + q) * 0.5 + Vector3.UP * 16.0, Vector3(2.5, 2.5, 2.5), YELLOW)
	box(Vector3(-220.0, 49.0, 280.0), Vector3(20.0, 2.0, 20.0), STONE)
	ramp(-130.0, 280.0, 160.0, 50.0, 16.0, PI * 0.5, YELLOW)
	for i in 10:
		var x := -200.0 + i * 15.0
		coin(Vector3(x, 50.0 * (1.0 - (-210.0 - x) / -160.0) + 1.5, 280.0))


func _obby() -> void:
	var p := Vector3(95.0, 2.0, 55.0)
	for i in 16:
		var size := 6.0 - float(i % 4) * 1.2
		var c: Color = PALETTE[(i + 1) % PALETTE.size()]
		box(p, Vector3(size, 1.0, size), c)
		coin(p + Vector3.UP * 1.6)
		var nxt := p + Vector3(9.0 if i % 2 == 0 else 6.0, 1.6, 6.0 if i % 2 == 0 else 9.0)
		if i % 3 == 2:
			lava((p + nxt) * 0.5 + Vector3(0.0, -1.2, 0.0), Vector3(9.0, 0.6, 9.0))
		p = nxt
	box(p + Vector3(5.0, 0.0, 5.0), Vector3(14.0, 1.0, 14.0), YELLOW, Vector3.ZERO, null, 0.4)
	pad(p.x + 5.0, p.z + 5.0, "bounce", 0.0, Vector3.ZERO, 0.0, p.y + 0.5)
	for i in 5:
		lava(Vector3(70.0 + i * 9.0, 0.3, 130.0), Vector3(6.0, 0.6, 6.0))


func _trees() -> void:
	for i in 36:
		var a := TAU * i / 36.0 + 0.04
		tree(sin(a) * 335.0, cos(a) * 335.0, 1.0 + float(i % 3) * 0.3)
		tree(sin(a) * 385.0, cos(a) * 385.0, 1.2 + float(i % 2) * 0.4)
	for i in 5:
		for j in 4:
			tree(150.0 + i * 28.0 + float(j % 2) * 14.0, 170.0 + j * 28.0, 1.0 + float((i + j) % 3) * 0.25)
	for i in 6:
		tree(-60.0 - i * 16.0, -100.0, 1.1)
		tree(-150.0, 20.0 - i * 18.0, 1.3)


func _coins() -> void:
	for i in 14:
		var z := -50.0 - i * 10.5
		coin(Vector3(0.0, 36.0 * (1.0 - (-46.0 - z) / 150.0) + 1.3, z))
	coin_arc(Vector3(0, 4, -240), Vector3(0, 4, -290), 18.0, 7)
	coin_line(Vector3(0, 38, -36), Vector3(0, 38, -44), 3)
	for i in 7:
		var x := 44.0 + i * 22.0
		var side := 4.0 if i % 2 == 0 else -4.0
		coin_line(Vector3(x - 10.0, 5.0, side), Vector3(x + 10.0, 5.0, side), 4)
		coin(Vector3(50.0 + i * 26.0, 24.0, 8.0 if i % 2 == 0 else -8.0))
	coin_arc(Vector3(-18, 9, 100), Vector3(18, 9, 100), 0.0, 6)
	for i in 3:
		for j in 3:
			coin(Vector3(48.0 + i * 9.0, 16.0, 91.0 + j * 9.0))
	for i in 5:
		coin(Vector3(0.0, 6.0, 150.0 + i * 26.0))
	coin_line(Vector3(-40, 33, -60), Vector3(-40, 5, -60), 6)
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		coin(Vector3(sin(a) * 34.0, 27.0, cos(a) * 34.0))
	for i in 32:
		var a := TAU * i / 32.0
		coin(Vector3(sin(a) * 360.0, 1.4, cos(a) * 360.0))
	coin_line(Vector3(-62, 1.4, -30), Vector3(-95, 1.4, -30), 6)
	for k in 6:
		coin(Vector3(-60.0 - k * 9.0, 3.0 + k * 1.6, 75.0))
