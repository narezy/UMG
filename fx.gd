extends Node3D

const Look := preload("res://look.gd")
const StickerArt := preload("res://sticker_art.gd")
const MAX_GIBS := 90

var max_gibs := MAX_GIBS
var low_fx := false
var gibs: Array[RigidBody3D] = []
var spark_mat: StandardMaterial3D
var blob_tex: ImageTexture
var shrink: Curve
var streaks: CPUParticles3D


func _ready() -> void:
	spark_mat = StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.vertex_color_use_as_albedo = true
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := 32
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5 + 0.5, y - n * 0.5 + 0.5).length() / (n * 0.5)
			img.set_pixel(x, y, Color(0, 0, 0, clampf(1.0 - d, 0.0, 1.0) * 0.6))
	blob_tex = ImageTexture.create_from_image(img)
	shrink = Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	_build_slots()


func blob(parent: Node3D, size: float) -> Decal:
	if low_fx:
		return null
	var d := Decal.new()
	d.texture_albedo = blob_tex
	d.size = Vector3(size, 40.0, size)
	d.position = Vector3(0, -19.7, 0)
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	d.cull_mask = 1
	parent.add_child(d)
	return d


func _glow_mesh(mesh: Mesh, c: Color, glow: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Look.glow(c, glow)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = 2
	add_child(mi)
	return mi


func _look_basis(dir: Vector3) -> Basis:
	var up := Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.RIGHT
	return Basis.looking_at(dir, up)


func tracer(a: Vector3, b: Vector3, big: bool, col := Color(-1, 0, 0), custom_w := 0.0) -> void:
	var d := b - a
	if d.length() < 0.05:
		return
	var w := custom_w if custom_w > 0.0 else (0.07 if big else 0.045)
	var c := col if col.r >= 0.0 else (Color(1.0, 0.85, 0.35) if not big else Color(1.0, 0.55, 0.25))
	var m := BoxMesh.new()
	m.size = Vector3(w, w, d.length())
	var mi := _glow_mesh(m, c, 3.0)
	mi.global_transform = Transform3D(_look_basis(d), (a + b) * 0.5)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(0.0, 0.0, 1.0), 0.09 if not big else 0.16)
	tw.tween_callback(mi.queue_free)


func dart(a: Vector3, b: Vector3, c: Color) -> void:
	var d := b - a
	var dist := d.length()
	if dist < 0.1:
		return
	var root := Node3D.new()
	add_child(root)
	var body := BoxMesh.new()
	body.size = Vector3(0.08, 0.08, 0.36)
	var mb := MeshInstance3D.new()
	mb.mesh = body
	mb.material_override = Look.glow(c, 0.8)
	mb.layers = 2
	root.add_child(mb)
	var tip := BoxMesh.new()
	tip.size = Vector3(0.095, 0.095, 0.1)
	var mt := MeshInstance3D.new()
	mt.mesh = tip
	mt.position = Vector3(0, 0, -0.21)
	mt.material_override = Look.glow(Color(0.18, 0.55, 1.0), 1.2)
	mt.layers = 2
	root.add_child(mt)
	root.global_transform = Transform3D(_look_basis(d), a)
	var dur := clampf(dist / 130.0, 0.04, 0.22)
	var tw := root.create_tween()
	tw.tween_property(root, "global_position", b, dur)
	tw.parallel().tween_property(mb, "rotation:z", TAU * 2.0, dur)
	tw.tween_callback(root.queue_free)


func flash(pos: Vector3, big: bool, col := Color(-1, 0, 0)) -> void:
	var fc := col if col.r >= 0.0 else Color(1.0, 0.85, 0.45)
	var s := SphereMesh.new()
	s.radius = 0.32 if big else 0.16
	s.height = s.radius * 2.0
	s.radial_segments = 6
	s.rings = 3
	var mi := _glow_mesh(s, fc, 4.0)
	mi.global_position = pos
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ZERO, 0.07)
	if not low_fx:
		var l := OmniLight3D.new()
		l.light_color = fc
		l.light_energy = 7.0 if big else 4.0
		l.omni_range = 12.0 if big else 7.0
		add_child(l)
		l.global_position = pos
		tw.parallel().tween_property(l, "light_energy", 0.0, 0.07)
		tw.tween_callback(l.queue_free)
	tw.tween_callback(mi.queue_free)


func burst(pos: Vector3, c: Color, amount: int, speed: float, size := 0.1, life := 0.5) -> void:
	var p := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = Vector3.ONE * size
	p.mesh = m
	p.material_override = spark_mat
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = life
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -25.0, 0)
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	p.color = c
	p.emitting = false
	p.position = pos
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(life + 0.2, false).timeout.connect(p.queue_free)


func gib(pieces: Array, push: Vector3) -> void:
	for pc: Dictionary in pieces:
		var rb := RigidBody3D.new()
		rb.collision_layer = 8
		rb.collision_mask = 1 | 16
		var mi := MeshInstance3D.new()
		mi.mesh = pc.mesh
		mi.material_override = Look.flat()
		rb.add_child(mi)
		Look.paint(mi, pc.tint)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = (pc.mesh as Mesh).get_aabb().size.max(Vector3.ONE * 0.1)
		cs.shape = bs
		rb.add_child(cs)
		add_child(rb)
		var xf: Transform3D = pc.xf
		rb.global_transform = xf.orthonormalized()
		mi.scale = xf.basis.get_scale()
		rb.linear_velocity = push * randf_range(0.5, 1.1) + Vector3(randf_range(-1, 1), randf_range(0.3, 1.2), randf_range(-1, 1)) * 7.0
		rb.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 14.0
		gibs.append(rb)
		var tw := rb.create_tween()
		tw.tween_interval(randf_range(3.5, 5.0))
		tw.tween_property(mi, "scale", Vector3.ZERO, 0.4)
		tw.tween_callback(rb.queue_free)
	while gibs.size() > max_gibs:
		var old: RigidBody3D = gibs.pop_front()
		if is_instance_valid(old):
			old.queue_free()


func shockwave(pos: Vector3, radius: float) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.8
	t.outer_radius = 1.0
	t.rings = 24
	t.ring_segments = 4
	var mi := _glow_mesh(t, Color(1.0, 0.95, 0.7), 2.5)
	mi.global_position = pos + Vector3.UP * 0.2
	mi.scale = Vector3(0.5, 1.0, 0.5)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, 0.3, radius), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3(radius * 1.1, 0.0, radius * 1.1), 0.1)
	tw.tween_callback(mi.queue_free)
	burst(pos + Vector3.UP * 0.3, Color(0.85, 0.85, 0.85), 30, 14.0, 0.18, 0.6)


func pillar(pos: Vector3, c: Color) -> void:
	var m := CylinderMesh.new()
	m.top_radius = 0.9
	m.bottom_radius = 0.9
	m.height = 30.0
	m.radial_segments = 8
	m.rings = 1
	var mi := _glow_mesh(m, c, 2.0)
	mi.global_position = pos + Vector3.UP * 15.0
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(0.0, 1.0, 0.0), 0.5).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


func brick_mesh() -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = Vector3(0.9, 0.45, 0.45)
	return _glow_mesh(m, Color(0.85, 0.25, 0.2), 0.4)


func rope() -> Node3D:
	var root := Node3D.new()
	root.visible = false
	add_child(root)
	var m := BoxMesh.new()
	m.size = Vector3(0.036, 0.036, 1.0)
	var segs: Array[MeshInstance3D] = []
	for i in 8:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = Look.glow(Color(0.82, 0.8, 0.74) if i % 2 == 0 else Color(0.66, 0.64, 0.58), 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 2
		root.add_child(mi)
		segs.append(mi)
	root.set_meta("segs", segs)
	return root


func stretch_rope(r: Node3D, a: Vector3, b: Vector3, slack := 0.0) -> void:
	var d := b - a
	var dist := d.length()
	if dist < 0.05:
		r.visible = false
		return
	r.visible = true
	var segs: Array = r.get_meta("segs")
	var n := segs.size()
	var sag := minf(slack * 0.45 + 0.12, dist * 0.22)
	var prev := a
	for i in n:
		var t := float(i + 1) / float(n)
		var pt := a.lerp(b, t)
		pt.y -= 4.0 * t * (1.0 - t) * sag
		var sd := pt - prev
		var sl := maxf(sd.length(), 0.001)
		var bs := _look_basis(sd)
		var mi: MeshInstance3D = segs[i]
		mi.global_transform = Transform3D(Basis(bs.x, bs.y, bs.z * (sl + 0.02)), (prev + pt) * 0.5)
		prev = pt


func beam(c: Color, w := 0.04) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = Vector3(w, w, 1.0)
	var mi := _glow_mesh(m, c, 3.0)
	mi.visible = false
	return mi


func stretch(mi: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	if d.length() < 0.05:
		mi.visible = false
		return
	mi.visible = true
	var bs := _look_basis(d)
	mi.global_transform = Transform3D(Basis(bs.x, bs.y, bs.z * d.length()), (a + b) * 0.5)


func explosion(pos: Vector3, radius: float) -> void:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 10
	s.rings = 5
	var ball := _glow_mesh(s, Color(1.0, 0.75, 0.3), 4.0)
	ball.global_position = pos + Vector3.UP * 0.5
	ball.scale = Vector3.ONE * 0.3
	var tw := ball.create_tween()
	tw.tween_property(ball, "scale", Vector3.ONE * radius * 0.7, 0.12).set_ease(Tween.EASE_OUT)
	if not low_fx:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.6, 0.25)
		l.light_energy = 12.0
		l.omni_range = radius * 3.0
		add_child(l)
		l.global_position = pos + Vector3.UP
		tw.parallel().tween_property(l, "light_energy", 0.0, 0.45)
		tw.tween_callback(l.queue_free)
	tw.tween_property(ball, "scale", Vector3.ZERO, 0.2)
	tw.tween_callback(ball.queue_free)
	burst(pos + Vector3.UP * 0.5, Color(1.0, 0.55, 0.15), 20 if low_fx else 40, 22.0, 0.3, 0.8)
	burst(pos + Vector3.UP * 0.5, Color(1.0, 0.9, 0.4), 12 if low_fx else 25, 30.0, 0.18, 0.5)
	burst(pos + Vector3.UP * 0.5, Color(0.25, 0.25, 0.28), 10 if low_fx else 20, 9.0, 0.5, 1.4)
	shockwave(pos, radius * 1.2)
	debris(pos, 4 if low_fx else 7, Color(0.45, 0.2, 0.15), 14.0)
	smoke(pos + Vector3.UP, 8 if low_fx else 14, 1.0)


func orb_mesh() -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 0.35
	s.height = 0.7
	s.radial_segments = 8
	s.rings = 4
	return _glow_mesh(s, Color(0.4, 1.0, 0.3), 3.0)


func _particles(mesh_size: Vector3, c: Color, amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := BoxMesh.new()
	m.size = mesh_size
	p.mesh = m
	p.material_override = spark_mat
	p.amount = amount
	p.lifetime = life
	p.color = c
	p.scale_amount_curve = shrink
	p.local_coords = false
	return p


func trail(parent: Node3D, c: Color) -> CPUParticles3D:
	var p := _particles(Vector3.ONE * 0.22, c, 40, 0.45)
	p.position = Vector3.UP
	p.gravity = Vector3.ZERO
	p.spread = 180.0
	p.initial_velocity_min = 0.0
	p.initial_velocity_max = 1.5
	parent.add_child(p)
	p.emitting = true
	return p


func smoke(pos: Vector3, amount: int, size: float) -> void:
	var p := _particles(Vector3.ONE * size, Color(0.3, 0.3, 0.33), amount, 1.8)
	p.one_shot = true
	p.explosiveness = 0.9
	p.gravity = Vector3(0, 2.5, 0)
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 5.0
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.angular_velocity_min = -90.0
	p.angular_velocity_max = 90.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size
	p.emitting = false
	p.position = pos
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(2.2, false).timeout.connect(p.queue_free)


func debris(pos: Vector3, n: int, c: Color, speed: float) -> void:
	var pieces := []
	for i in n:
		var m := BoxMesh.new()
		m.size = Vector3(randf_range(0.2, 0.6), randf_range(0.2, 0.5), randf_range(0.2, 0.6))
		pieces.append({"mesh": m, "xf": Transform3D(Basis.IDENTITY, pos + Vector3(randf_range(-0.5, 0.5), randf_range(0.2, 1.0), randf_range(-0.5, 0.5))), "tint": c.darkened(randf() * 0.4)})
	gib(pieces, Vector3.UP * speed)


func dust(pos: Vector3, radius: float) -> void:
	var t := TorusMesh.new()
	t.inner_radius = 0.85
	t.outer_radius = 1.0
	t.rings = 20
	t.ring_segments = 4
	var mi := _glow_mesh(t, Color(0.9, 0.9, 0.92), 0.6)
	mi.global_position = pos + Vector3.UP * 0.15
	mi.scale = Vector3(0.4, 1.0, 0.4)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(radius, 0.4, radius), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3(radius * 1.1, 0.0, radius * 1.1), 0.12)
	tw.tween_callback(mi.queue_free)
	var p := _particles(Vector3.ONE * 0.35, Color(0.8, 0.8, 0.82), int(8 + radius * 4.0), 0.6)
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 85.0
	p.flatness = 0.8
	p.gravity = Vector3(0, -4.0, 0)
	p.initial_velocity_min = radius * 2.0
	p.initial_velocity_max = radius * 4.0
	p.damping_min = 6.0
	p.damping_max = 9.0
	p.emitting = false
	p.position = pos + Vector3.UP * 0.2
	add_child(p)
	p.global_position = pos + Vector3.UP * 0.2
	p.emitting = true
	get_tree().create_timer(1.0, false).timeout.connect(p.queue_free)


func lightning(pos: Vector3, c: Color) -> void:
	var root := Node3D.new()
	add_child(root)
	var top := pos + Vector3(randf_range(-6, 6), 70.0, randf_range(-6, 6))
	var prev := top
	for i in 7:
		var t := float(i + 1) / 7.0
		var p := top.lerp(pos, t)
		if i < 6:
			p += Vector3(randf_range(-2.5, 2.5), 0.0, randf_range(-2.5, 2.5))
		var d := p - prev
		var m := BoxMesh.new()
		m.size = Vector3(0.35, 0.35, d.length() + 0.3)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = Look.glow(c.lightened(0.5), 6.0)
		mi.layers = 2
		root.add_child(mi)
		mi.global_transform = Transform3D(_look_basis(d), (p + prev) * 0.5)
		prev = p
	var tw := root.create_tween()
	tw.tween_callback(root.hide).set_delay(0.06)
	tw.tween_callback(root.show).set_delay(0.04)
	if not low_fx:
		var l := OmniLight3D.new()
		l.light_color = c.lightened(0.4)
		l.light_energy = 10.0
		l.omni_range = 18.0
		root.add_child(l)
		l.global_position = pos + Vector3.UP * 2.0
		tw.tween_property(l, "light_energy", 0.0, 0.25)
	else:
		tw.tween_interval(0.2)
	tw.tween_callback(root.queue_free)
	burst(pos + Vector3.UP * 0.5, c.lightened(0.3), 12 if low_fx else 24, 14.0, 0.14, 0.5)
	dust(pos, 4.0)


func speed_fx(parent: Node3D) -> void:
	streaks = _particles(Vector3(0.04, 0.04, 2.2), Color(1, 1, 1), 70, 0.35)
	streaks.particle_flag_align_y = false
	streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	streaks.emission_box_extents = Vector3(14.0, 9.0, 14.0)
	streaks.gravity = Vector3.ZERO
	streaks.spread = 0.0
	streaks.initial_velocity_min = 0.0
	streaks.initial_velocity_max = 0.0
	streaks.emitting = false
	parent.add_child(streaks)


func update_speed(vel: Vector3) -> void:
	if streaks == null:
		return
	var spd := vel.length()
	streaks.emitting = spd > 30.0
	if spd > 1.0:
		var dir := vel / spd
		streaks.global_transform = Transform3D(_look_basis(dir), (streaks.get_parent() as Node3D).global_position + dir * 16.0 + Vector3.UP)


var stickers: Array[Node3D] = []
var slots: Array[SubViewport] = []
var slot_art: Array = []
var slot_used: Array[bool] = []


func _build_slots() -> void:
	var gl := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	for i in 4:
		var vp := SubViewport.new()
		vp.size = Vector2i(320, 160) if low_fx else Vector2i(640, 320)
		if low_fx:
			vp.size_2d_override = Vector2i(640, 320)
			vp.size_2d_override_stretch = true
		vp.transparent_bg = true
		vp.msaa_2d = Viewport.MSAA_DISABLED if (low_fx or gl) else Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		var art := StickerArt.new()
		art.size = Vector2(640, 320)
		art.pivot_offset = Vector2(320, 160)
		vp.add_child(art)
		slots.append(vp)
		slot_art.append(art)
		slot_used.append(false)


func _free_sticker(o: Node3D) -> void:
	stickers.erase(o)
	if is_instance_valid(o) and o.has_meta("slot"):
		slot_used[int(o.get_meta("slot"))] = false
		o.remove_meta("slot")
	if is_instance_valid(o):
		if o.has_meta("tw"):
			var tw: Tween = o.get_meta("tw")
			if tw:
				tw.kill()
		o.queue_free()


func _sticker_pop(v: float, r: Node3D) -> void:
	if is_instance_valid(r):
		r.set_meta("pop", v)


func _sticker_fade(a: float, r: Node3D, sp: Sprite3D) -> void:
	if is_instance_valid(sp):
		sp.modulate.a = a
	if is_instance_valid(r):
		r.set_meta("pop", 0.8 + 0.2 * a)


func sticker(pos: Vector3, text: String, c: Color) -> void:
	for o in stickers.duplicate():
		if is_instance_valid(o) and o.global_position.distance_to(pos) < 3.0:
			_free_sticker(o)
	while stickers.size() >= 4:
		var old: Node3D = stickers.pop_front()
		_free_sticker(old)
	var slot := slot_used.find(false)
	if slot < 0:
		return
	slot_used[slot] = true
	var root := Node3D.new()
	add_child(root)
	root.global_position = pos + Vector3.UP * 0.3
	root.set_meta("slot", slot)
	var vp: SubViewport = slots[slot]
	var art: Control = slot_art[slot]
	art.text = text
	art.color = c
	art.shape = ["burst", "burst", "cloud", "pill"].pick_random()
	art.seed_v = randf() * TAU
	art.rotation = randf_range(-0.12, 0.12)
	art.queue_redraw()
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sp := Sprite3D.new()
	sp.texture = vp.get_texture()
	sp.pixel_size = 0.0080 if low_fx else 0.0040
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded = false
	sp.transparent = true
	sp.double_sided = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sp)
	stickers.append(root)
	root.set_meta("pop", 0.4)
	_size_sticker(root)
	var tw := root.create_tween()
	root.set_meta("tw", tw)
	tw.set_ignore_time_scale(true)
	tw.tween_property(sp, "pixel_size", 0.0082 if low_fx else 0.0041, 0.02)
	tw.parallel().tween_method(_sticker_pop.bind(root), 0.4, 1.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.42)
	tw.tween_method(_sticker_fade.bind(root, sp), 1.0, 0.0, 0.25)
	tw.tween_callback(_free_sticker.bind(root))


func _size_sticker(r: Node3D) -> void:
	var cam := get_viewport().get_camera_3d()
	var d := 10.0
	if cam:
		d = cam.global_position.distance_to(r.global_position)
	var vt := 2.0 * tan(deg_to_rad(cam.fov if cam else 95.0) * 0.5)
	var h := clampf(0.14 * d * vt, 0.7, 2.3)
	r.scale = Vector3.ONE * (h / 1.31) * float(r.get_meta("pop", 1.0))


func _process(_delta: float) -> void:
	for r in stickers:
		if is_instance_valid(r):
			_size_sticker(r)
