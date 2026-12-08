extends Node3D

const Look := preload("res://look.gd")
const Prop := preload("res://prop.gd")
const CRATE := Color(0.95, 0.66, 0.36)
const BARREL := Color(1.0, 0.25, 0.2)
const BALLS := [Color(1.0, 0.45, 0.45), Color(0.45, 0.7, 1.0), Color(1.0, 0.9, 0.35), Color(0.5, 1.0, 0.55), Color(0.85, 0.55, 1.0)]
const DOMINO := [Color(1.0, 1.0, 1.0), Color(0.25, 0.25, 0.3)]

var horde: Node3D
var bodies: Array[Prop] = []
var barrels: Array[Prop] = []
var thrown: Array[Prop] = []
var extra: Array[Prop] = []


func spawn(spots: Array) -> void:
	var k := 0
	for sp in spots:
		var p: Vector3 = sp.pos
		match String(sp.kind):
			"crate":
				_crate(p)
			"barrel":
				_barrel(p - Vector3.UP * 0.65)
			"ball":
				_ball(p, 1.2, 1.5, BALLS[k % BALLS.size()], 0.8)
			"bigball":
				_ball(p, 1.4, 30.0, Color(0.2, 0.2, 0.26), 0.1)
			"pin":
				_pin(p - Vector3.UP * 1.2)
			"domino":
				_domino(p - Vector3.UP * 1.7, DOMINO[k % 2], float(sp.yaw))
		k += 1


func extra_prop(kind: String, pos: Vector3, yaw := 0.0) -> void:
	var before := bodies.size()
	spawn([{"kind": kind, "pos": pos, "yaw": yaw}])
	for i in range(before, bodies.size()):
		bodies[i].sleeping = false
		extra.append(bodies[i])


func build() -> void:
	_pyramid(Vector3(-40.0, 0.0, 20.0), 6)
	for p: Vector3 in [Vector3(25, 0, 25), Vector3(-25, 0, 25), Vector3(25, 0, -25), Vector3(-25, 0, -25)]:
		for i in 5:
			_crate(p + Vector3(0.0, 0.8 + i * 1.62, 0.0))
	for i in 28:
		var a := deg_to_rad(195.0 + i * 2.3)
		var t := Vector3(cos(a), 0.0, -sin(a))
		_domino(Vector3(sin(a), 0.0, cos(a)) * 44.0, DOMINO[i % 2], atan2(-t.z, t.x))
	_ball(Vector3(0.0, 1.3, 23.0), 1.3, 30.0, Color(0.2, 0.2, 0.26), 0.1)
	for row in 4:
		for j in row + 1:
			_pin(Vector3((j - row * 0.5) * 1.5, 0.0, 36.0 + row * 1.6))
	for p: Vector3 in [
		Vector3(-30, 0, -40), Vector3(40, 0, -35), Vector3(-52, 0, -5), Vector3(25, 0, 40), Vector3(52, 0, 25), Vector3(-35, 0, 45),
	]:
		for k in 3:
			var a := TAU * k / 3.0
			_barrel(p + Vector3(cos(a), 0.0, sin(a)) * 0.75)
	var bi := 0
	for p: Vector3 in [Vector3(12, 0, 12), Vector3(-12, 0, 14), Vector3(18, 0, -10), Vector3(-16, 0, -14), Vector3(35, 0, 10), Vector3(-35, 0, -10)]:
		_ball(p + Vector3.UP * 1.3, 1.2, 1.5, BALLS[bi % BALLS.size()], 0.8)
		bi += 1


func _body(kind: String, mesh: Mesh, shape: Shape3D, pos: Vector3, c: Color, mass: float, bounce: float, mat: Material, glow := 0.0) -> Prop:
	var b := Prop.new()
	b.kind = kind
	b.props = self
	b.mass = mass
	b.collision_layer = 16
	b.collision_mask = 1 | 2 | 4 | 16
	var pm := PhysicsMaterial.new()
	pm.bounce = bounce
	pm.friction = 0.7
	b.physics_material_override = pm
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	b.add_child(mi)
	Look.paint(mi, c, glow)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.position = pos
	b.size = mesh.get_aabb().size.length() * 0.5
	add_child(b)
	b.home = b.global_transform
	b.sleeping = true
	bodies.append(b)
	return b


func _crate(pos: Vector3) -> void:
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 1.6
	var s := BoxShape3D.new()
	s.size = m.size
	_body("crate", m, s, pos, CRATE, 4.0, 0.1, Look.world())


func _pyramid(origin: Vector3, base: int) -> void:
	for row in base:
		for i in base - row:
			_crate(origin + Vector3(0.0, 0.8 + row * 1.62, (i - (base - row - 1) * 0.5) * 1.65))


func _domino(pos: Vector3, c: Color, yaw: float) -> void:
	var m := BoxMesh.new()
	m.size = Vector3(0.5, 3.4, 2.0)
	var s := BoxShape3D.new()
	s.size = m.size
	var b := _body("domino", m, s, pos + Vector3.UP * 1.7, c, 3.0, 0.05, Look.flat())
	b.rotation.y = yaw
	b.home = b.global_transform


func _pin(pos: Vector3) -> void:
	var m := CylinderMesh.new()
	m.top_radius = 0.25
	m.bottom_radius = 0.38
	m.height = 2.0
	m.radial_segments = 8
	m.rings = 1
	var s := CylinderShape3D.new()
	s.radius = 0.36
	s.height = 2.0
	_body("pin", m, s, pos + Vector3.UP * 1.0, Color(1, 1, 1), 1.5, 0.3, Look.flat())


func _barrel(pos: Vector3) -> void:
	var m := CylinderMesh.new()
	m.top_radius = 0.55
	m.bottom_radius = 0.55
	m.height = 1.3
	m.radial_segments = 10
	m.rings = 1
	var s := CylinderShape3D.new()
	s.radius = 0.55
	s.height = 1.3
	barrels.append(_body("barrel", m, s, pos + Vector3.UP * 0.65, BARREL, 5.0, 0.1, Look.flat(), 0.35))


func _ball(pos: Vector3, r: float, mass: float, c: Color, bounce: float) -> void:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 12
	m.rings = 6
	var s := SphereShape3D.new()
	s.radius = r
	var b := _body("ball", m, s, pos, c, mass, bounce, Look.world())
	b.angular_damp = 0.3


func explode(b: Prop) -> void:
	if b.gone:
		return
	b.gone = true
	horde.note_barrel()
	b.visible = false
	b.freeze = true
	b.collision_layer = 0
	b.collision_mask = 0
	var at := b.global_position
	horde.explode(at, 8.0, 1.0)
	for o in barrels:
		if not o.gone and o.global_position.distance_to(at) < 7.5:
			get_tree().create_timer(randf_range(0.08, 0.18), false).timeout.connect(explode.bind(o))


func throw(from: Vector3, aim: Vector3) -> void:
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 2.4
	var s := BoxShape3D.new()
	s.size = m.size
	var b := _body("crate", m, s, from, Color(1.0, 0.45, 0.3), 12.0, 0.1, Look.world())
	b.sleeping = false
	b.gravity_scale = 3.0
	b.thrown = true
	var d := aim - from
	var t := clampf(d.length() / 30.0, 0.6, 1.6)
	var g := 9.8 * 3.0
	b.linear_velocity = Vector3(d.x / t, d.y / t + 0.5 * g * t, d.z / t)
	b.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	bodies.erase(b)
	bodies.append(b)
	thrown.append(b)
	while thrown.size() > 6:
		var old: Prop = thrown.pop_front()
		bodies.erase(old)
		old.queue_free()


func blast(pos: Vector3, r: float, power: float) -> void:
	for p in bodies:
		if p.gone:
			continue
		var to := p.global_position - pos
		var d := to.length()
		if d >= r:
			continue
		var f := 1.0 - d / r
		var dir := to / maxf(d, 0.01)
		p.apply_central_impulse((dir * 20.0 + Vector3.UP * 12.0) * f * power * p.mass)
		p.angular_velocity += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 8.0 * f


func clear_extra() -> void:
	for p in thrown + extra:
		bodies.erase(p)
		barrels.erase(p)
		if is_instance_valid(p):
			p.queue_free()
	thrown.clear()
	extra.clear()


func reset() -> void:
	clear_extra()
	for p in bodies:
		p.gone = false
		p.visible = true
		p.freeze = false
		p.collision_layer = 16
		p.collision_mask = 1 | 2 | 4 | 16
		p.linear_velocity = Vector3.ZERO
		p.angular_velocity = Vector3.ZERO
		p.global_transform = p.home
		p.sleeping = true
