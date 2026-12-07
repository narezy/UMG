extends Node3D

const TILE := 4.0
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
const KINDS := {
	"block": 12.0, "wall": 34.0, "ramp": 24.0, "hill": 40.0, "pipe": 28.0, "pillar": 6.0,
	"float": 12.0, "kicker": 14.0, "tube": 40.0, "stairs": 34.0, "slalom": 50.0,
}
const WEIGHTS := {
	"block": 6, "wall": 4, "ramp": 4, "hill": 3, "pipe": 3, "pillar": 2,
	"float": 3, "kicker": 2, "tube": 1, "stairs": 1, "slalom": 1,
}

var tex: ImageTexture
var mats := {}
var rng := RandomNumberGenerator.new()
var spots: Array[Vector3] = []


func build() -> void:
	tex = _checker()
	rng.seed = 6767
	box(Vector3(0.0, -1.0, 0.0), Vector3(2048.0, 2.0, 2048.0), BASE)
	box(Vector3(0.0, 0.2, 0.0), Vector3(12.0, 0.4, 12.0), STONE)
	_course()
	_scatter()


func _checker() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var a := Color(0.96, 0.96, 0.96)
	var b := Color(0.79, 0.8, 0.82)
	for y in n:
		for x in n:
			var c := a if ((x >> 7) + (y >> 7)) % 2 == 0 else b
			var lx := x & 127
			var ly := y & 127
			if lx < 2 or ly < 2 or lx > 125 or ly > 125:
				c = c.darkened(0.1)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _mat(c: Color) -> StandardMaterial3D:
	var key := c.to_html()
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = c
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 8.0
	m.uv1_scale = Vector3.ONE / TILE
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.85
	mats[key] = m
	return m


func _add(mesh: Mesh, sh: Shape3D, xf: Transform3D, c: Color, parent: Node3D) -> void:
	var b := StaticBody3D.new()
	b.transform = xf
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c)
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	b.add_child(cs)
	parent.add_child(b)


func box(center: Vector3, size: Vector3, c: Color, rot := Vector3.ZERO, parent: Node3D = null) -> void:
	var m := BoxMesh.new()
	m.size = size
	var s := BoxShape3D.new()
	s.size = size
	_add(m, s, Transform3D(Basis.from_euler(rot), center), c, parent if parent else self)


func block(x: float, z: float, size: Vector3, c: Color, yaw := 0.0, y := 0.0) -> void:
	box(Vector3(x, y + size.y * 0.5, z), size, c, Vector3(0.0, yaw, 0.0))


func _prism(x: float, z: float, length: float, height: float, width: float, yaw: float, c: Color, apex: float) -> void:
	var m := PrismMesh.new()
	m.size = Vector3(length, height, width)
	m.left_to_right = apex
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


func pipe(center: Vector3, radius: float, length: float, yaw: float, c: Color, pitch := 0.0) -> void:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = length
	m.radial_segments = 28
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = length
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5 - pitch)
	_add(m, s, Transform3D(basis, center), c, self)


func pillar(x: float, z: float, radius: float, height: float, c: Color, y := 0.0) -> void:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = 24
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = height
	_add(m, s, Transform3D(Basis.IDENTITY, Vector3(x, y + height * 0.5, z)), c, self)


func tube(x: float, z: float, radius: float, length: float, yaw: float, c: Color, segs := 16) -> void:
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, radius + 0.02, z))
	add_child(root)
	var th := 0.6
	var w := 2.0 * (radius + th) * tan(PI / segs) + 0.05
	for i in segs:
		var a := TAU * i / segs
		var p := Vector3(sin(a), -cos(a), 0.0) * (radius + th * 0.5)
		box(p, Vector3(w, th, length), c, Vector3(0.0, 0.0, a), root)


func kicker(x: float, z: float, radius: float, max_deg: float, width: float, yaw: float, c: Color) -> void:
	var root := Node3D.new()
	root.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0.0, z))
	add_child(root)
	var n := 8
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


func _course() -> void:
	ramp(0.0, -35.0, 14.0, 5.0, 10.0, 0.0, ORANGE)
	ramp(0.0, -100.0, 60.0, 22.0, 16.0, 0.0, YELLOW)
	ramp(0.0, -147.5, 35.0, 22.0, 16.0, PI, YELLOW)
	for i in 5:
		hill(0.0, 70.0 + i * 26.0, 26.0, 4.5, 14.0, 0.0, GREEN)
	block(36.0, -50.0, Vector3(1.0, 9.0, 60.0), BLUE)
	block(44.0, -50.0, Vector3(1.0, 9.0, 60.0), BLUE)
	block(-40.0, -55.0, Vector3(1.0, 8.0, 90.0), BLUE)
	for i in 6:
		block(72.0 if i % 2 == 0 else 84.0, -40.0 - i * 22.0, Vector3(1.0, 8.0, 20.0), PURPLE)
	tube(-90.0, -60.0, 5.0, 60.0, 0.0, GREEN)
	pipe(Vector3(-45.0, 1.5, 50.0), 1.5, 30.0, 0.0, RED)
	pipe(Vector3(-55.0, 3.0, 55.0), 1.2, 30.0, 0.0, RED)
	pipe(Vector3(-70.0, 4.0, 60.0), 1.0, 30.0, 0.0, RED, deg_to_rad(12.0))
	block(60.0, 50.0, Vector3(8.0, 20.0, 8.0), STONE)
	ramp(60.0, 77.0, 46.0, 20.0, 8.0, 0.0, ORANGE)
	ramp(46.0, 50.0, 20.0, 14.0, 10.0, -PI * 0.5, YELLOW)
	for i in 8:
		block(-25.0 - i * 9.0, 20.0, Vector3(4.0, 1.5 + i * 1.2, 4.0), PALETTE[i % PALETTE.size()])
	box(Vector3(-105.0, 12.0, 20.0), Vector3(14.0, 1.0, 14.0), WHITE)
	kicker(-18.0, 0.0, 10.0, 40.0, 8.0, PI * 0.5, RED)
	kicker(20.0, -15.0, 8.0, 35.0, 6.0, -PI * 0.75, RED)
	box(Vector3(20.0, 8.0, -70.0), Vector3(10.0, 1.0, 10.0), WHITE)
	box(Vector3(10.0, 12.0, -190.0), Vector3(16.0, 1.0, 16.0), WHITE)
	for p: Vector3 in [Vector3(0, 0, 0), Vector3(-90, 0, -60), Vector3(78, 0, -95), Vector3(60, 0, 65), Vector3(0, 0, -120), Vector3(0, 0, 125), Vector3(-70, 0, 40)]:
		spots.append(Vector3(p.x, p.z, 60.0))


func _free(p: Vector2, r: float) -> bool:
	for s in spots:
		if Vector2(s.x, s.y).distance_to(p) < s.z + r:
			return false
	return true


func _pick() -> String:
	var total := 0
	for k: String in WEIGHTS:
		total += WEIGHTS[k]
	var roll := rng.randi() % total
	for k: String in WEIGHTS:
		roll -= WEIGHTS[k]
		if roll < 0:
			return k
	return "block"


func _scatter() -> void:
	var placed := 0
	var tries := 0
	while placed < 360 and tries < 6000:
		tries += 1
		var p := Vector2(rng.randf_range(-960.0, 960.0), rng.randf_range(-960.0, 960.0))
		var kind := _pick()
		var r: float = KINDS[kind]
		if p.length() < 200.0 or not _free(p, r):
			continue
		spots.append(Vector3(p.x, p.y, r))
		placed += 1
		_spawn(kind, p.x, p.y)


func _spawn(kind: String, x: float, z: float) -> void:
	var yaw := rng.randf() * TAU
	var c: Color = PALETTE[rng.randi() % PALETTE.size()]
	match kind:
		"block":
			block(x, z, Vector3(rng.randf_range(3.0, 14.0), rng.randf_range(1.0, 10.0), rng.randf_range(3.0, 14.0)), c, yaw)
		"wall":
			block(x, z, Vector3(1.0, rng.randf_range(6.0, 14.0), rng.randf_range(20.0, 60.0)), BLUE if rng.randf() < 0.6 else c, yaw)
		"ramp":
			var l := rng.randf_range(10.0, 35.0)
			ramp(x, z, l, l * tan(deg_to_rad(rng.randf_range(12.0, 32.0))), rng.randf_range(6.0, 16.0), yaw, ORANGE if rng.randf() < 0.5 else c)
		"hill":
			var l := rng.randf_range(20.0, 70.0)
			hill(x, z, l, l * 0.5 * tan(deg_to_rad(rng.randf_range(14.0, 30.0))), rng.randf_range(10.0, 30.0), yaw, GREEN if rng.randf() < 0.5 else c)
		"pipe":
			var rad := rng.randf_range(0.8, 2.5)
			var l := rng.randf_range(15.0, 50.0)
			var pitch := deg_to_rad(rng.randf_range(0.0, 14.0)) if rng.randf() < 0.4 else 0.0
			var y := rad + (rng.randf_range(0.0, 5.0) if rng.randf() < 0.5 else 0.0) + sin(pitch) * l * 0.5
			pipe(Vector3(x, y, z), rad, l, yaw, RED if rng.randf() < 0.5 else c, pitch)
		"pillar":
			pillar(x, z, rng.randf_range(1.0, 3.0), rng.randf_range(5.0, 25.0), c)
		"float":
			box(Vector3(x, rng.randf_range(4.0, 20.0), z), Vector3(rng.randf_range(6.0, 15.0), 1.0, rng.randf_range(6.0, 15.0)), c, Vector3(0.0, yaw, 0.0))
		"kicker":
			kicker(x, z, rng.randf_range(7.0, 12.0), rng.randf_range(28.0, 45.0), rng.randf_range(5.0, 10.0), yaw, RED if rng.randf() < 0.5 else c)
		"tube":
			var rad := rng.randf_range(4.0, 6.0)
			tube(x, z, rad, rng.randf_range(30.0, 70.0), yaw, c)
		"stairs":
			var dir := Vector3(sin(yaw), 0.0, cos(yaw))
			for i in 8:
				var p := Vector3(x, 0.0, z) + dir * (i * 7.0 - 24.0)
				block(p.x, p.z, Vector3(4.0, 1.0 + i * 1.3, 4.0), PALETTE[(i + rng.randi()) % PALETTE.size()], yaw)
		"slalom":
			var dir := Vector3(sin(yaw), 0.0, cos(yaw))
			var side := dir.cross(Vector3.UP)
			for i in 6:
				var p := Vector3(x, 0.0, z) + dir * (i * 16.0 - 40.0) + side * (6.0 if i % 2 == 0 else -6.0)
				block(p.x, p.z, Vector3(1.0, 8.0, 14.0), BLUE, yaw)
